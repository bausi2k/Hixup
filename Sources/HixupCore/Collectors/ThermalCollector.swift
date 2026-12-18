import Foundation

/// Rohwerte der Temperatursensoren: SMC-Schluessel → °C.
public protocol TemperatureSensorReading: Sendable {
    func readings() -> [String: Double]
}

/// Verdichtet die Sensorwerte auf den heissesten CPU-Kern und den heissesten GPU-Sensor.
/// Apple Silicon: `Tp…` Leistungs-, `Te…` Effizienzkerne, `Tg…` GPU. Ungenutzte Schluessel liefern
/// Werte wie -4, 0 oder 40 °C; nur 20...125 °C gelten als Messung.
public struct TemperatureSummary: Equatable, Sendable {
    public static let plausibleRange = 20.0...125.0
    static let cpuPrefixes = ["Tp", "Te"]
    static let gpuPrefixes = ["Tg"]

    public let cpuCelsius: Double?
    public let gpuCelsius: Double?

    public init(readings: [String: Double]) {
        cpuCelsius = Self.hottest(in: readings, prefixes: Self.cpuPrefixes)
        gpuCelsius = Self.hottest(in: readings, prefixes: Self.gpuPrefixes)
    }

    private static func hottest(in readings: [String: Double], prefixes: [String]) -> Double? {
        readings
            .filter { key, value in prefixes.contains(where: key.hasPrefix) && plausibleRange.contains(value) }
            .values.max()
    }
}

/// Misst die Temperatur fuer einen Snapshot.
public struct ThermalCollector: Sendable {
    private let sensor: TemperatureSensorReading
    private let level: @Sendable () -> ThermalLevel

    public init(
        sensor: TemperatureSensorReading = SMCTemperatureSensor(),
        level: @escaping @Sendable () -> ThermalLevel = { ThermalLevel(ProcessInfo.processInfo.thermalState) }
    ) {
        self.sensor = sensor
        self.level = level
    }

    public func collect() -> ThermalSample {
        let summary = TemperatureSummary(readings: sensor.readings())
        return ThermalSample(cpuCelsius: summary.cpuCelsius, gpuCelsius: summary.gpuCelsius, level: level())
    }
}

/// Liest die CPU- und GPU-Sensoren aus dem SMC. Die Schluessel werden beim ersten Aufruf einmal
/// aufgezaehlt (je Chip verschieden) und danach nur noch gelesen.
public final class SMCTemperatureSensor: TemperatureSensorReading, @unchecked Sendable {
    private let connection: SMCConnection
    private let lock = NSLock()
    private var keys: [String]?

    public init(connection: SMCConnection = .shared) {
        self.connection = connection
    }

    public func readings() -> [String: Double] {
        lock.lock()
        defer { lock.unlock() }
        let keys = keys ?? connection.keys(withPrefixes: TemperatureSummary.cpuPrefixes + TemperatureSummary.gpuPrefixes)
        self.keys = keys
        var result: [String: Double] = [:]
        for key in keys {
            if let value = connection.float(key) { result[key] = Double(value) }
        }
        return result
    }
}
