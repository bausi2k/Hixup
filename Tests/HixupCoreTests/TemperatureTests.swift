import Foundation
import Testing
@testable import HixupCore

private struct StubTemperatures: TemperatureSensorReading {
    let values: [String: Double]
    func readings() -> [String: Double] { values }
}

private let memory = MemorySample(totalBytes: 100, usedBytes: 50, compressedBytes: 0, availablePercent: 50)

@Suite struct TemperatureSummaryTests {
    @Test func cpuIsTheHottestPerformanceOrEfficiencyCore() {
        let summary = TemperatureSummary(readings: ["Tp1o": 88.1, "Tp2A": 68.9, "Te06": 75.6, "Tg0z": 68.3])
        #expect(summary.cpuCelsius == 88.1)
    }

    @Test func gpuIsTheHottestGPUSensor() {
        let summary = TemperatureSummary(readings: ["Tg04": 61.4, "Tg1l": 69.1, "Tp1o": 88.1])
        #expect(summary.gpuCelsius == 69.1)
    }

    @Test func implausibleValuesAreIgnored() {
        // Am M4 Pro liefern ungenutzte Schluessel -4, 0 oder 2,2 °C; die sind keine Messung.
        let summary = TemperatureSummary(readings: ["Tp00": -4, "Tp01": 2.2, "Tp02": 0, "Tg0Z": 140, "Tg04": 12])
        #expect(summary.cpuCelsius == nil)
        #expect(summary.gpuCelsius == nil)
    }

    @Test func otherSensorsDoNotCount() {
        let summary = TemperatureSummary(readings: ["TB0T": 39.2, "TVMR": 100.3, "TPD0": 61.8, "Ts00": 64.3])
        #expect(summary.cpuCelsius == nil)
        #expect(summary.gpuCelsius == nil)
    }
}

@Suite struct ThermalCollectorTests {
    @Test func combinesSensorsAndThermalLevel() {
        let collector = ThermalCollector(sensor: StubTemperatures(values: ["Tp1o": 80, "Tg04": 60]), level: { .fair })
        #expect(collector.collect() == ThermalSample(cpuCelsius: 80, gpuCelsius: 60, level: .fair))
    }

    @Test func withoutSensorsTheLevelRemains() {
        let collector = ThermalCollector(sensor: StubTemperatures(values: [:]), level: { .nominal })
        #expect(collector.collect() == ThermalSample(cpuCelsius: nil, gpuCelsius: nil, level: .nominal))
    }

    @Test func levelsAreOrdered() {
        #expect(ThermalLevel.allCases.map(\.numeric) == [0, 1, 2, 3])
        #expect(ThermalLevel(numeric: 2) == .serious)
        #expect(ThermalLevel(numeric: 9) == nil)
        #expect(!ThermalLevel.nominal.isElevated)
        #expect(ThermalLevel.fair.isElevated)
    }
}

@Suite struct ThermalStorageTests {
    @Test func trendPointCarriesTemperature() {
        let thermal = ThermalSample(cpuCelsius: 71.5, gpuCelsius: 55, level: .serious)
        let snapshot = Snapshot(timestamp: Date(timeIntervalSince1970: 1_000), memory: memory, processes: [], thermal: thermal)
        #expect(TrendPoint(snapshot: snapshot).thermal == thermal)
    }

    @Test func storeKeepsTemperatureInTrend() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        let store = try SQLiteSnapshotStore(path: path)
        let start = Date(timeIntervalSince1970: 1_000)
        let thermal = ThermalSample(cpuCelsius: 82, gpuCelsius: nil, level: .fair)
        try store.append(Snapshot(timestamp: start, memory: memory, processes: [], thermal: thermal))
        try store.append(Snapshot(timestamp: start.addingTimeInterval(5), memory: memory, processes: []))
        let points = try store.peakPoints(from: start, to: start.addingTimeInterval(10), maxPoints: 100)
        #expect(points.map(\.thermal) == [thermal, nil])
    }

    @Test func olderSnapshotPayloadsDecodeWithoutTemperature() throws {
        let data = try JSONEncoder().encode(Snapshot(timestamp: Date(timeIntervalSince1970: 1_000), memory: memory, processes: []))
        #expect(try JSONDecoder().decode(Snapshot.self, from: data).thermal == nil)
    }
}

@Suite struct ThermalPresentationTests {
    private func point(_ seconds: Double, _ level: ThermalLevel?) -> TrendPoint {
        TrendPoint(
            timestamp: Date(timeIntervalSince1970: seconds), availableMemoryPercent: 50, cpuPercent: 0, energyWatts: 0,
            systemCPUPercent: nil, thermal: level.map { ThermalSample(cpuCelsius: 60, gpuCelsius: nil, level: $0) }
        )
    }

    @Test func elevatedStretchesBecomeSpans() {
        let points = [point(0, .nominal), point(10, .fair), point(20, .serious), point(30, .nominal), point(40, .fair)]
        let spans = ThermalSpans.elevated(in: points)
        #expect(spans.map { ($0.start.timeIntervalSince1970, $0.end.timeIntervalSince1970, $0.level) }.elementsEqual(
            [(10, 30, ThermalLevel.serious), (40, 40, ThermalLevel.fair)], by: ==
        ))
    }

    @Test func pointsWithoutTemperatureEndASpan() {
        let spans = ThermalSpans.elevated(in: [point(0, .fair), point(10, nil), point(20, .nominal)])
        #expect(spans.count == 1)
        #expect(spans.first?.end == Date(timeIntervalSince1970: 10))
    }

    @Test func tileLevelFollowsTheThermalLevel() {
        #expect(FigureLevel.thermal(.nominal) == .normal)
        #expect(FigureLevel.thermal(.fair) == .warning)
        #expect(FigureLevel.thermal(.serious) == .warning)
        #expect(FigureLevel.thermal(.critical) == .critical)
    }

    @Test func temperatureIsShownInWholeDegrees() {
        #expect(StatusPresentation.temperatureText(94.14) == "94 °C")
    }

    @Test func tileFillsUpToOneHundredDegrees() {
        #expect(FigureFill.temperature(50) == 0.5)
        #expect(FigureFill.temperature(120) == 1)
        #expect(FigureFill.temperature(nil) == nil)
    }
}
