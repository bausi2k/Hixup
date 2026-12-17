import Foundation
import IOKit

/// Netzteil und Laden aus dem Akku-Treiber; fuer den Hinweis unter der Gesamtleistung.
public struct PowerSourceInfo: Equatable, Sendable {
    /// Nennleistung des angeschlossenen Netzteils; `nil` im Akkubetrieb.
    public let adapterWatts: Int?
    /// Leistung, mit der der Akku gerade laedt; `nil`, wenn er nicht laedt.
    public let chargingWatts: Double?

    public init(adapterWatts: Int?, chargingWatts: Double?) {
        self.adapterWatts = adapterWatts
        self.chargingWatts = chargingWatts
    }

    init(battery: [String: Any]) {
        let connected = battery["ExternalConnected"] as? Bool ?? false
        let charging = battery["IsCharging"] as? Bool ?? false
        let adapter = (battery["AdapterDetails"] as? [String: Any])?["Watts"] as? Int
        let batteryMilliwatts = ((battery["PowerTelemetryData"] as? [String: Any])?["BatteryPower"] as? NSNumber)?.doubleValue
        adapterWatts = connected ? adapter.flatMap { $0 > 0 ? $0 : nil } : nil
        chargingWatts = charging ? batteryMilliwatts.flatMap { $0 > 0 ? $0 / 1_000 : nil } : nil
    }

    /// Aktueller Zustand; `nil` auf Macs ohne Akku.
    public static func current() -> PowerSourceInfo? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let battery = properties?.takeRetainedValue() as? [String: Any]
        else { return nil }
        return PowerSourceInfo(battery: battery)
    }
}
