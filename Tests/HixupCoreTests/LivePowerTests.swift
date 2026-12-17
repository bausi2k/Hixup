import Foundation
import Testing
@testable import HixupCore

private struct Sensor: PowerSensorReading {
    let value: Double?
    func watts() -> Double? { value }
}

/// Liefert nacheinander die angegebenen Telemetrie-Staende; der letzte bleibt stehen.
private final class TelemetrySequence: PowerTelemetryProviding, @unchecked Sendable {
    private var values: [[String: Any]]
    init(_ values: [[String: Any]]) { self.values = values }
    func read() -> [String: Any]? {
        values.count > 1 ? values.removeFirst() : values.first
    }
}

private func telemetry(load: Int, accumulated: Int, count: Int) -> [String: Any] {
    ["SystemLoad": load, "AccumulatedSystemLoad": accumulated, "SystemLoadAccumulatorCount": count]
}

@Suite struct TotalPowerSourceTests {
    @Test func theSMCSensorIsPreferred() {
        let collector = SystemPowerCollector(sensor: Sensor(value: 11.4), provider: TelemetrySequence([telemetry(load: 5_000, accumulated: 0, count: 1)]))
        #expect(collector.collect() == 11.4)
    }

    @Test func withoutSMCTheBatteryMinuteAverageIsUsed() {
        let collector = SystemPowerCollector(sensor: Sensor(value: nil), provider: TelemetrySequence([
            telemetry(load: 5_000, accumulated: 1_000_000, count: 100),
            telemetry(load: 5_000, accumulated: 1_000_000, count: 100),
            telemetry(load: 7_000, accumulated: 1_600_000, count: 160),
            telemetry(load: 7_000, accumulated: 1_600_000, count: 160)
        ]))
        #expect(collector.collect() == 5)
        #expect(collector.collect() == 5)
        #expect(collector.collect() == 10)
        #expect(collector.collect() == 10)
    }

    @Test func aCounterResetFallsBackToTheCurrentValue() {
        let collector = SystemPowerCollector(sensor: Sensor(value: nil), provider: TelemetrySequence([
            telemetry(load: 5_000, accumulated: 1_000_000, count: 100),
            telemetry(load: 6_000, accumulated: 1_600_000, count: 160),
            telemetry(load: 4_000, accumulated: 10_000, count: 2)
        ]))
        _ = collector.collect()
        #expect(collector.collect() == 10)
        #expect(collector.collect() == 4)
    }

    @Test func smcFloatValuesAreDecoded() {
        let bytes = withUnsafeBytes(of: Float(10.5).bitPattern.littleEndian) { Array($0) }
        #expect(SMCValue.float(type: "flt ", bytes: bytes) == 10.5)
        #expect(SMCValue.float(type: "ui16", bytes: bytes) == nil)
        #expect(SMCValue.float(type: "flt ", bytes: [1, 2]) == nil)
    }
}

private struct FixedEnergy: EnergyCountersProviding {
    let box = Box()
    final class Box: @unchecked Sendable { var cpu: Int64 = 0 }
    func read() -> [EnergyCounter]? {
        defer { box.cpu += 2_000 }
        return [EnergyCounter(name: "CPU Energy", unit: "mJ", value: box.cpu)]
    }
}

@Suite struct LivePowerSamplerTests {
    @Test func totalAndPartsComeFromTheSameMoment() {
        let sampler = LivePowerSampler(
            total: SystemPowerCollector(sensor: Sensor(value: 6.5), provider: TelemetrySequence([[:]])),
            parts: ComponentPowerCollector(provider: FixedEnergy())
        )
        let first = sampler.sample(at: Date(timeIntervalSince1970: 0))
        #expect(first == LivePowerReading(watts: 6.5, parts: nil))
        let second = sampler.sample(at: Date(timeIntervalSince1970: 1))
        #expect(second?.parts?.cpuWatts == 2)
        #expect(second.map { $0.parts?.remainderWatts(systemWatts: $0.watts) } == 4.5)
    }

    @Test func withoutTotalThereIsNoReading() {
        let sampler = LivePowerSampler(
            total: SystemPowerCollector(sensor: Sensor(value: nil), provider: TelemetrySequence([[:]])),
            parts: ComponentPowerCollector(provider: FixedEnergy())
        )
        #expect(sampler.sample(at: Date()) == nil)
    }

    @Test func liveMeasuringRunsOnlyWhileTheAppIsActiveAndTheDashboardVisible() {
        #expect(LivePowerSampler.shouldRun(appActive: true, dashboardVisible: true))
        #expect(!LivePowerSampler.shouldRun(appActive: false, dashboardVisible: true))
        #expect(!LivePowerSampler.shouldRun(appActive: true, dashboardVisible: false))
    }
}

/// CPU-Zaehler, der wie am Geraet nur alle 2 s in einem Schub weiterzaehlt (1 W Dauerlast).
private struct LumpyEnergy: EnergyCountersProviding {
    let clock: Clock
    final class Clock: @unchecked Sendable { var seconds: Double = 0 }
    func read() -> [EnergyCounter]? {
        let updated = (clock.seconds / 2).rounded(.down) * 2
        return [EnergyCounter(name: "CPU Energy", unit: "mJ", value: Int64(updated * 1_000))]
    }
}

@Suite struct LivePowerWindowTests {
    @Test func theLiveBreakdownIsSmoothedOverAWindow() {
        let clock = LumpyEnergy.Clock()
        let collector = ComponentPowerCollector(provider: LumpyEnergy(clock: clock), span: PowerUpdatePace.quick.window)
        var values: [Double] = []
        for second in 0...12 {
            clock.seconds = Double(second)
            if let power = collector.collect(at: Date(timeIntervalSince1970: Double(second))) { values.append(power.cpuWatts) }
        }
        #expect(!values.isEmpty)
        #expect(values.allSatisfy { $0 >= 0.6 && $0 <= 1.4 })
    }

    @Test func theLiveTotalIsAveragedOverTheSameWindow() {
        final class Values: PowerSensorReading, @unchecked Sendable {
            var list: [Double]
            init(_ list: [Double]) { self.list = list }
            func watts() -> Double? { list.isEmpty ? nil : list.removeFirst() }
        }
        let sampler = LivePowerSampler(
            pace: .quick,
            total: SystemPowerCollector(sensor: Values([4, 8, 6, 10, 2, 20]), provider: TelemetrySequence([[:]])),
            parts: ComponentPowerCollector(provider: FixedEnergy(), span: PowerUpdatePace.quick.window)
        )
        var last: LivePowerReading?
        for second in 0..<6 { last = sampler.sample(at: Date(timeIntervalSince1970: Double(second))) }
        // Fenster 5 s: die Werte von Sekunde 1 bis 5 (8, 6, 10, 2, 20) → 9,2 W
        #expect(last.map { abs($0.watts - 9.2) < 0.001 } == true)
    }
}

@Suite struct PowerUpdatePaceTests {
    @Test func calmIsTheDefaultAndQuickKeepsTheFormerPace() {
        #expect(PowerUpdatePace(quickUpdates: false) == .calm)
        #expect(PowerUpdatePace(quickUpdates: true) == .quick)
        #expect(PowerUpdatePace.quick.interval == 1)
        #expect(PowerUpdatePace.quick.window == 5)
        #expect(PowerUpdatePace.quick.transition == 1.2)
        #expect(PowerUpdatePace.calm.interval == 3)
        #expect(PowerUpdatePace.calm.window == 15)
        #expect(PowerUpdatePace.calm.transition == 2.5)
    }

    @Test func theCalmSamplerAveragesOverFifteenSeconds() {
        final class Values: PowerSensorReading, @unchecked Sendable {
            var list: [Double]
            init(_ list: [Double]) { self.list = list }
            func watts() -> Double? { list.isEmpty ? nil : list.removeFirst() }
        }
        let sampler = LivePowerSampler(
            pace: .calm,
            total: SystemPowerCollector(sensor: Values([30, 4, 8, 6, 10, 2, 20]), provider: TelemetrySequence([[:]])),
            parts: ComponentPowerCollector(provider: FixedEnergy(), span: PowerUpdatePace.calm.window)
        )
        var last: LivePowerReading?
        for step in 0..<7 { last = sampler.sample(at: Date(timeIntervalSince1970: Double(step * 3))) }
        // Alle 3 s, Fenster 15 s: nur Werte juenger als 15 s, also Sekunde 6 bis 18 (8, 6, 10, 2, 20) → 9,2 W
        #expect(last.map { abs($0.watts - 9.2) < 0.001 } == true)
    }
}
