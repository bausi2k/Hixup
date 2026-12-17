import Foundation
import Testing
@testable import HixupCore

private struct FixedCounters: EnergyCountersProviding {
    let values: [[EnergyCounter]?]
    let index = Counter()

    final class Counter: @unchecked Sendable { var value = 0 }

    func read() -> [EnergyCounter]? {
        defer { index.value += 1 }
        return values[min(index.value, values.count - 1)]
    }
}

private func counters(cpu: Int64, gpuNanojoules: Int64, ane: Int64, dram: Int64) -> [EnergyCounter] {
    [
        EnergyCounter(name: "CPU Energy", unit: "mJ", value: cpu),
        EnergyCounter(name: "GPU Energy", unit: "nJ", value: gpuNanojoules),
        EnergyCounter(name: "ANE", unit: "mJ", value: ane),
        EnergyCounter(name: "DRAM", unit: "mJ", value: dram),
        EnergyCounter(name: "PACC1_CPU", unit: "mJ", value: 999_999)
    ]
}

@Suite struct ComponentPowerTests {
    @Test func countersAreConvertedToWattsPerComponent() {
        let collector = ComponentPowerCollector(provider: FixedCounters(values: [
            counters(cpu: 1_000, gpuNanojoules: 0, ane: 0, dram: 100),
            counters(cpu: 11_000, gpuNanojoules: 2_500_000_000, ane: 500, dram: 2_100)
        ]))
        #expect(collector.collect(at: Date(timeIntervalSince1970: 0)) == nil)
        let power = collector.collect(at: Date(timeIntervalSince1970: 5))
        #expect(power == ComponentPower(cpuWatts: 2, gpuWatts: 0.5, neuralEngineWatts: 0.1, memoryWatts: 0.4))
        #expect(power?.totalWatts == 3)
    }

    @Test func theRestIsTheSystemLoadMinusTheComponents() {
        let power = ComponentPower(cpuWatts: 1.2, gpuWatts: 0.3, neuralEngineWatts: 0, memoryWatts: 0.5)
        #expect(abs(power.remainderWatts(systemWatts: 4.3) - 2.3) < 0.0001)
        #expect(power.remainderWatts(systemWatts: 1) == 0)
    }

    @Test func withoutIOReportThereIsNoBreakdown() {
        let collector = ComponentPowerCollector(provider: FixedCounters(values: [nil]))
        #expect(collector.collect(at: Date(timeIntervalSince1970: 0)) == nil)
        #expect(collector.collect(at: Date(timeIntervalSince1970: 5)) == nil)
    }

    @Test func missingCPUChannelMeansNoBreakdown() {
        let only = [EnergyCounter(name: "DRAM", unit: "mJ", value: 10)]
        let collector = ComponentPowerCollector(provider: FixedCounters(values: [only, only]))
        _ = collector.collect(at: Date(timeIntervalSince1970: 0))
        #expect(collector.collect(at: Date(timeIntervalSince1970: 5)) == nil)
    }

    @Test func aCounterResetGivesNoNegativeWatts() {
        let collector = ComponentPowerCollector(provider: FixedCounters(values: [
            counters(cpu: 50_000, gpuNanojoules: 0, ane: 0, dram: 0),
            counters(cpu: 1_000, gpuNanojoules: 0, ane: 0, dram: 0)
        ]))
        _ = collector.collect(at: Date(timeIntervalSince1970: 0))
        #expect(collector.collect(at: Date(timeIntervalSince1970: 5)) == nil)
    }

    @Test func theBreakdownSurvivesStorage() throws {
        let store = try SQLiteSnapshotStore(path: ":memory:")
        let power = ComponentPower(cpuWatts: 1.5, gpuWatts: 0.2, neuralEngineWatts: 0, memoryWatts: 0.4)
        let snapshot = Snapshot(
            timestamp: Date(timeIntervalSince1970: 100),
            memory: MemorySample(totalBytes: 100, usedBytes: 50, compressedBytes: 0, availablePercent: 50),
            processes: [], systemPowerWatts: 4.3, componentPower: power
        )
        try store.append(snapshot)
        let point = try store.peakPoints(from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 200), maxPoints: 10).first
        #expect(point?.componentPower == power)
        #expect(try store.snapshots(from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 200)).first?.componentPower == power)
    }
}

@Suite struct PowerSourceTests {
    @Test func adapterAndChargingAreReadFromTheBatteryDriver() {
        let info = PowerSourceInfo(battery: [
            "ExternalConnected": true, "IsCharging": true,
            "AdapterDetails": ["Watts": 85],
            "PowerTelemetryData": ["BatteryPower": 12_400]
        ])
        #expect(info == PowerSourceInfo(adapterWatts: 85, chargingWatts: 12.4))
    }

    @Test func onBatteryThereIsNoAdapter() {
        let info = PowerSourceInfo(battery: ["ExternalConnected": false, "IsCharging": false, "AdapterDetails": ["Watts": 0]])
        #expect(info == PowerSourceInfo(adapterWatts: nil, chargingWatts: nil))
    }
}

@Suite struct PowerReportTests {
    private func snapshot(_ seconds: TimeInterval, watts: Double?, parts: ComponentPower?) -> Snapshot {
        Snapshot(
            timestamp: Date(timeIntervalSince1970: seconds),
            memory: MemorySample(totalBytes: 100, usedBytes: 50, compressedBytes: 0, availablePercent: 50),
            processes: [], systemPowerWatts: watts, componentPower: parts
        )
    }

    @Test func theReportShowsThePeakWithItsBreakdown() {
        let parts = ComponentPower(cpuWatts: 6.2, gpuWatts: 1.1, neuralEngineWatts: 0, memoryWatts: 0.7)
        let lines = MarkerReportBuilder(language: .de).powerSummary(snapshots: [
            snapshot(0, watts: 4.3, parts: nil),
            snapshot(5, watts: 12.5, parts: parts)
        ])
        #expect(lines == ["Leistung Mac: bis 12,5 W (CPU 6,2 W · GPU 1,1 W · RAM 0,7 W · Rest 4,5 W)"])
    }

    @Test func withoutMeasurementThereIsNoPowerLine() {
        #expect(MarkerReportBuilder(language: .de).powerSummary(snapshots: [snapshot(0, watts: nil, parts: nil)]).isEmpty)
    }
}
