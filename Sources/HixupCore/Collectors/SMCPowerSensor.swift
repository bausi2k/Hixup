import Foundation

/// Werte des System Management Controllers dekodieren.
enum SMCValue {
    /// Ein `flt `-Wert ist ein 32-Bit-Float in Little Endian.
    static func float(type: String, bytes: [UInt8]) -> Float? {
        guard type == "flt ", bytes.count >= 4 else { return nil }
        let raw = bytes.prefix(4).enumerated().reduce(UInt32(0)) { $0 | UInt32($1.element) << (8 * UInt32($1.offset)) }
        return Float(bitPattern: raw)
    }

    static func fourCharCode(_ text: String) -> UInt32 {
        text.utf8.reduce(0) { $0 << 8 | UInt32($1) }
    }

    static func string(_ code: UInt32) -> String {
        String(bytes: (0..<4).map { UInt8(truncatingIfNeeded: code >> (8 * (3 - $0))) }, encoding: .ascii) ?? ""
    }
}

/// Liest `PSTR` (Gesamtleistung des Systems in Watt) aus dem SMC. Laeuft ohne Root ueber die
/// IOKit-Schnittstelle von `AppleSMC`; auf Macs ohne diesen Schluessel liefert es `nil`.
public final class SMCPowerSensor: PowerSensorReading, @unchecked Sendable {
    private let connection: SMCConnection
    private let lock = NSLock()
    private var unavailable = false

    public init(connection: SMCConnection = .shared) {
        self.connection = connection
    }

    public func watts() -> Double? {
        lock.lock()
        defer { lock.unlock() }
        guard !unavailable else { return nil }
        guard let value = connection.float("PSTR") else {
            unavailable = !connection.hasKey("PSTR")
            return nil
        }
        return Double(value)
    }
}
