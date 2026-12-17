import Foundation
import IOKit

/// Liefert die Leistungs-Telemetrie des Systems (Schluessel in Milliwatt), `nil` wenn nicht vorhanden.
public protocol PowerTelemetryProviding: Sendable {
    func read() -> [String: Any]?
}

/// Liest `PowerTelemetryData` des Akku-Treibers (AppleSmartBattery). Vorhanden auf Apple-Silicon-Notebooks,
/// auch am Netzteil und ohne Root; Desktop-Macs ohne Akku liefern nichts.
public struct SmartBatteryTelemetryProvider: PowerTelemetryProviding {
    public init() {}

    public func read() -> [String: Any]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let property = IORegistryEntryCreateCFProperty(service, "PowerTelemetryData" as CFString, kCFAllocatorDefault, 0)
        return property?.takeRetainedValue() as? [String: Any]
    }
}

/// Ein Sensor, der die Gesamtleistung direkt in Watt liefert; `nil`, wenn es ihn nicht gibt.
public protocol PowerSensorReading: Sendable {
    func watts() -> Double?
}

/// Leistungsaufnahme des ganzen Macs in Watt, inklusive Display, Grafik und restlichem System.
/// Erste Wahl ist der SMC-Sensor (jede Sekunde neu). Ohne ihn dient der Akku-Treiber, der nur etwa jede
/// Minute aktualisiert; dann wird der Mittelwert dieser Minute aus den Akkumulatoren gebildet, nicht ein
/// zufaelliger Momentwert.
public final class SystemPowerCollector: @unchecked Sendable {
    private let sensor: any PowerSensorReading
    private let provider: any PowerTelemetryProviding
    private let lock = NSLock()
    private var accumulator: (energy: Double, count: Double)?
    private var minuteAverage: Double?

    public init(
        sensor: any PowerSensorReading = SMCPowerSensor(),
        provider: any PowerTelemetryProviding = SmartBatteryTelemetryProvider()
    ) {
        self.sensor = sensor
        self.provider = provider
    }

    public func collect() -> Double? {
        if let watts = sensor.watts(), watts > 0 { return watts }
        guard let telemetry = provider.read() else { return nil }
        lock.lock()
        defer { lock.unlock() }
        updateMinuteAverage(telemetry)
        return minuteAverage ?? Self.watts(from: telemetry)
    }

    /// Bildet aus `AccumulatedSystemLoad` (Summe in mW) und `SystemLoadAccumulatorCount` den Mittelwert
    /// seit der letzten Aktualisierung des Treibers; nach einem Zuruecksetzen beginnt es neu.
    private func updateMinuteAverage(_ telemetry: [String: Any]) {
        guard let energy = (telemetry["AccumulatedSystemLoad"] as? NSNumber)?.doubleValue,
              let count = (telemetry["SystemLoadAccumulatorCount"] as? NSNumber)?.doubleValue
        else { return }
        defer { accumulator = (energy, count) }
        guard let previous = accumulator else { return }
        if count < previous.count || energy < previous.energy {
            minuteAverage = nil
        } else if count > previous.count {
            minuteAverage = (energy - previous.energy) / (count - previous.count) / 1_000
        }
    }

    /// `SystemLoad` ist die Last des Systems; `SystemPowerIn` die Eingangsleistung (Ersatz, falls die Last fehlt).
    static func watts(from telemetry: [String: Any]) -> Double? {
        for key in ["SystemLoad", "SystemPowerIn"] {
            if let milliwatts = (telemetry[key] as? NSNumber)?.doubleValue, milliwatts > 0 {
                return milliwatts / 1_000
            }
        }
        return nil
    }
}
