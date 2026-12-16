import Foundation
import Testing
@testable import HixupCore

private final class StubPagingCounters: PagingCountersProviding, @unchecked Sendable {
    var values: [RawPagingCounters]
    init(_ values: [RawPagingCounters]) { self.values = values }
    func read() throws -> RawPagingCounters { values.removeFirst() }
}

private let gib: UInt64 = 1_073_741_824
private func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

private func snap(
    _ seconds: TimeInterval, available: Double = 50, pageins: Double? = 0, swapGiB: Double? = 1,
    processes: [ProcessSample] = [ProcessSample(pid: 1, name: "node", residentBytes: 500_000_000, cpuPercent: 5)]
) -> Snapshot {
    Snapshot(
        timestamp: date(seconds),
        memory: MemorySample(totalBytes: 16 * gib, usedBytes: 8 * gib, compressedBytes: 3 * gib, availablePercent: available),
        processes: processes,
        systemCPUPercent: 20,
        memoryPressure: .normal,
        paging: pageins.map { PagingSample(pageinsPerSecond: $0, pageoutsPerSecond: 85) },
        swapUsedBytes: swapGiB.map { UInt64($0 * Double(gib)) }
    )
}

private func detail(pressure: MemoryPressureLevel = .normal, topMemory: [MemoryConsumer]? = nil) -> SystemDetail {
    SystemDetail(
        memoryPressure: pressure, swapUsedBytes: 2 * gib, swapTotalBytes: 4 * gib, thermal: .nominal, lowPowerMode: false,
        network: NetworkDetail(interface: "en0", kind: .ethernet, gateway: nil, internet: nil),
        topMemory: topMemory
    )
}

private func memoryFinding(_ detail: SystemDetail?, _ snapshots: [Snapshot]) -> DiagnosisFinding? {
    let marker = Marker(timestamp: date(1_000), note: nil, detail: detail)
    return MarkerDiagnosis(language: .de).findings(marker: marker, snapshots: snapshots, settings: .defaults)
        .first { $0.cause == .memory }
}

@Suite struct PagingCollectorTests {
    @Test func firstCollectionHasNoRate() throws {
        let collector = PagingCollector(provider: StubPagingCounters([RawPagingCounters(pageins: 100, pageouts: 10)]))
        #expect(try collector.collect(at: date(0)) == nil)
    }

    @Test func ratesArePagesPerSecondSinceTheLastCollection() throws {
        let collector = PagingCollector(provider: StubPagingCounters([
            RawPagingCounters(pageins: 1_000, pageouts: 100),
            RawPagingCounters(pageins: 11_000, pageouts: 600)
        ]))
        _ = try collector.collect(at: date(0))
        let sample = try collector.collect(at: date(5))
        #expect(sample == PagingSample(pageinsPerSecond: 2_000, pageoutsPerSecond: 100))
    }

    @Test func aCounterThatRunsBackwardsCountsAsZero() throws {
        let collector = PagingCollector(provider: StubPagingCounters([
            RawPagingCounters(pageins: 5_000, pageouts: 500),
            RawPagingCounters(pageins: 10, pageouts: 1)
        ]))
        _ = try collector.collect(at: date(0))
        #expect(try collector.collect(at: date(5)) == PagingSample(pageinsPerSecond: 0, pageoutsPerSecond: 0))
    }
}

@Suite struct TopMemoryParserTests {
    private let output = """
    Processes: 812 total, 4 running, 808 sleeping, 4105 threads
    PhysMem: 31G used (3510M wired, 4100M compressor), 433M unused.
    PID    COMMAND          MEM
    421    WindowServer     1489M
    40773  Claude Helper (R 743M+
    3001   vmware-vmx       16G
    12     tiny             700K-
    """

    @Test func parsesPidAndMemoryAndResolvesTheFullName() {
        let names: [Int32: String] = [40773: "Claude Helper (Renderer)", 3001: "vmware-vmx"]
        let consumers = TopMemoryParser.parse(output) { names[$0] }
        #expect(consumers.map(\.name) == ["vmware-vmx", "WindowServer", "Claude Helper (Renderer)", "tiny"])
        #expect(consumers.first?.bytes == 16 * gib)
        #expect(consumers[1].bytes == 1_489 * 1_048_576)
        #expect(consumers.last?.bytes == 700 * 1_024)
    }

    @Test func outputWithoutTableIsEmpty() {
        #expect(TopMemoryParser.parse("top: error") { _ in nil }.isEmpty)
    }
}

@Suite struct FootprintSelectionTests {
    @Test func theLargestFootprintsAreKeptEvenWithoutCPULoad() throws {
        let idleGiant = RawProcess(pid: 9, name: "vmware-vmx", residentBytes: gib, cpuTimeNanoseconds: 0, footprintBytes: 16 * gib)
        let busy = (1...3).map { RawProcess(pid: Int32($0), name: "busy\($0)", residentBytes: 1_000, cpuTimeNanoseconds: UInt64($0) * 1_000_000_000) }
        let lister = StubProcessLister([busy + [idleGiant]])
        let result = try ProcessCollector(lister: lister).collect(at: date(0), topCount: 2)
        #expect(result.contains { $0.name == "vmware-vmx" && $0.footprintBytes == 16 * gib })
    }

    @Test func olderSamplesWithoutFootprintStillDecode() throws {
        let json = #"{"pid":1,"name":"a","residentBytes":10,"cpuPercent":1}"#
        let sample = try JSONDecoder().decode(ProcessSample.self, from: Data(json.utf8))
        #expect(sample.footprintBytes == nil)
        #expect(sample.memoryBytes == 10)
    }
}

@Suite struct MemoryHeuristicTests {
    @Test func lowFreeMemoryWithNormalPressureIsNoLongerAFinding() {
        #expect(memoryFinding(detail(), [snap(990, available: 9), snap(1_000, available: 8)]) == nil)
    }

    @Test func sustainedPageinsWithGrowingSwapAreMedium() {
        let snapshots = [snap(990, pageins: 1_500, swapGiB: 1.0), snap(995, pageins: 1_800, swapGiB: 1.2), snap(1_000, pageins: 1_600, swapGiB: 1.4)]
        let finding = memoryFinding(detail(), snapshots)
        #expect(finding?.confidence == .medium)
        #expect(finding?.evidence.contains("Pageins") == true)
    }

    @Test func pageinsWithoutSwapGrowthAreJustFileReads() {
        let snapshots = [snap(990, pageins: 1_500, swapGiB: 1), snap(995, pageins: 1_800, swapGiB: 1), snap(1_000, pageins: 1_600, swapGiB: 1)]
        #expect(memoryFinding(detail(), snapshots) == nil)
    }

    @Test func aSinglePageinSpikeIsNotSustained() {
        let snapshots = [snap(990, pageins: 50, swapGiB: 1), snap(995, pageins: 5_000, swapGiB: 1.5), snap(1_000, pageins: 50, swapGiB: 1.5)]
        #expect(memoryFinding(detail(), snapshots) == nil)
    }

    @Test func warningPressureWithHeavyPagingIsHigh() {
        let snapshots = [snap(995, pageins: 1_500, swapGiB: 1), snap(1_000, pageins: 1_500, swapGiB: 2)]
        #expect(memoryFinding(detail(pressure: .warning), snapshots)?.confidence == .high)
    }

    @Test func theTopFootprintIsNamedAndAVirtualMachineGetsItsRAMHint() {
        let top = [MemoryConsumer(name: "vmware-vmx", bytes: 16 * gib), MemoryConsumer(name: "WindowServer", bytes: 2 * gib)]
        let finding = memoryFinding(detail(pressure: .warning, topMemory: top), [snap(1_000)])
        #expect(finding?.evidence.contains("vmware-vmx") == true)
        #expect(finding?.evidence.contains("RAM-Einstellung der VM") == true)
    }
}

@Suite struct MemoryReportTests {
    private func report(_ detail: SystemDetail, _ snapshots: [Snapshot]) -> [String] {
        MarkerReportBuilder(language: .de).memorySummary(marker: Marker(timestamp: date(1_000), note: nil, detail: detail), snapshots: snapshots)
    }

    @Test func theMemoryBlockShowsPagingSwapGrowthAndTopFootprint() {
        let top = [MemoryConsumer(name: "vmware-vmx", bytes: 16 * gib)]
        let lines = report(detail(topMemory: top), [snap(990, pageins: 100, swapGiB: 1.0), snap(1_000, pageins: 1_240, swapGiB: 1.4)])
        #expect(lines.contains { $0.contains("Pageins: 1240/s") })
        #expect(lines.contains { $0.contains("+") && $0.contains("Swap") })
        #expect(lines.contains { $0.contains("Top Footprint: vmware-vmx 16") })
    }

    @Test func lowFreeMemoryStaysVisibleAsAnInfoLine() {
        let lines = report(detail(), [snap(1_000, available: 8)])
        #expect(lines.contains { $0.contains("Freier Speicher") && $0.contains("nur Info") })
    }
}
