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

/// Leistungsaufnahme des ganzen Macs in Watt, inklusive Display, Grafik und restlichem System.
/// Im Gegensatz zur Energie der Apps ist das kein Schaetzwert je Prozess, sondern die gemessene Systemlast.
public struct SystemPowerCollector: Sendable {
    private let provider: any PowerTelemetryProviding

    public init(provider: any PowerTelemetryProviding = SmartBatteryTelemetryProvider()) {
        self.provider = provider
    }

    public func collect() -> Double? {
        provider.read().flatMap(Self.watts(from:))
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
