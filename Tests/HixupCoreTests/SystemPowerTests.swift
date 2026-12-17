import Foundation
import Testing
@testable import HixupCore

@Suite struct SystemPowerTests {
    private struct StubProvider: PowerTelemetryProviding {
        let telemetry: [String: Int]?
        func read() -> [String: Any]? { telemetry }
    }

    private struct NoSensor: PowerSensorReading {
        func watts() -> Double? { nil }
    }

    @Test func prefersSystemLoadInMilliwatts() {
        let telemetry: [String: Any] = ["SystemLoad": 25_692, "SystemPowerIn": 30_000]
        #expect(SystemPowerCollector.watts(from: telemetry) == 25.692)
    }

    @Test func fallsBackToSystemPowerIn() {
        #expect(SystemPowerCollector.watts(from: ["SystemPowerIn": 12_500]) == 12.5)
    }

    @Test func missingOrZeroTelemetryGivesNoValue() {
        #expect(SystemPowerCollector.watts(from: [:]) == nil)
        #expect(SystemPowerCollector.watts(from: ["SystemLoad": 0]) == nil)
        #expect(SystemPowerCollector(sensor: NoSensor(), provider: StubProvider(telemetry: nil)).collect() == nil)
    }

    @Test func collectorReadsFromProvider() {
        let collector = SystemPowerCollector(sensor: NoSensor(), provider: StubProvider(telemetry: ["SystemLoad": 8_000]))
        #expect(collector.collect() == 8)
    }

    @Test func trendPointCarriesSystemPower() {
        let snapshot = Snapshot(
            timestamp: Date(timeIntervalSince1970: 1_000), memory: MemorySample(totalBytes: 100, usedBytes: 50, compressedBytes: 0, availablePercent: 50),
            processes: [], systemPowerWatts: 21.5
        )
        #expect(TrendPoint(snapshot: snapshot).systemPowerWatts == 21.5)
    }

    @Test func storeKeepsSystemPowerInTrend() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        let store = try SQLiteSnapshotStore(path: path)
        let start = Date(timeIntervalSince1970: 1_000)
        try store.append(Snapshot(
            timestamp: start, memory: MemorySample(totalBytes: 100, usedBytes: 50, compressedBytes: 0, availablePercent: 50), processes: [], systemPowerWatts: 18
        ))
        try store.append(Snapshot(timestamp: start.addingTimeInterval(5), memory: MemorySample(totalBytes: 100, usedBytes: 50, compressedBytes: 0, availablePercent: 50), processes: []))
        let points = try store.peakPoints(from: start, to: start.addingTimeInterval(10), maxPoints: 100)
        #expect(points.map(\.systemPowerWatts) == [18, nil])
    }

    @Test func olderSnapshotPayloadsDecodeWithoutSystemPower() throws {
        let snapshot = Snapshot(timestamp: Date(timeIntervalSince1970: 1_000), memory: MemorySample(totalBytes: 100, usedBytes: 50, compressedBytes: 0, availablePercent: 50), processes: [])
        let data = try JSONEncoder().encode(snapshot)
        #expect(try JSONDecoder().decode(Snapshot.self, from: data).systemPowerWatts == nil)
    }
}
