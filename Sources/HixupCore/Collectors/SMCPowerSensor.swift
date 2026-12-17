import Foundation
import IOKit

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
    /// Speicherlayout von `SMCKeyData_t` aus dem SMC-Treiber (80 Bytes).
    private struct KeyData {
        var key: UInt32 = 0
        var version: (UInt8, UInt8, UInt8, UInt8, UInt16) = (0, 0, 0, 0, 0)
        var powerLimit: (UInt16, UInt16, UInt32, UInt32, UInt32) = (0, 0, 0, 0, 0)
        var keyInfo: (size: UInt32, type: UInt32, attributes: UInt8, padding: (UInt8, UInt8, UInt8)) = (0, 0, 0, (0, 0, 0))
        var result: UInt8 = 0
        var status: UInt8 = 0
        var command: UInt8 = 0
        var data32: UInt32 = 0
        var bytes: (UInt64, UInt64, UInt64, UInt64) = (0, 0, 0, 0)
    }

    private enum Command {
        static let readKeyInfo: UInt8 = 9
        static let readBytes: UInt8 = 5
        static let structMethod: UInt32 = 2
    }

    private static let key = SMCValue.fourCharCode("PSTR")

    private let lock = NSLock()
    private var connection: io_connect_t = 0
    private var keyInfo: (size: UInt32, type: UInt32)?
    private var unavailable = false

    public init() {}

    deinit {
        if connection != 0 { IOServiceClose(connection) }
    }

    public func watts() -> Double? {
        lock.lock()
        defer { lock.unlock() }
        guard !unavailable, open(), let info = keyInfo ?? readKeyInfo() else {
            unavailable = true
            return nil
        }
        keyInfo = info
        var input = KeyData()
        input.key = Self.key
        input.keyInfo.size = info.size
        input.command = Command.readBytes
        guard let output = call(input) else { return nil }
        let bytes = withUnsafeBytes(of: output.bytes) { Array($0.prefix(Int(info.size))) }
        return SMCValue.float(type: SMCValue.string(info.type), bytes: bytes).map(Double.init)
    }

    private func open() -> Bool {
        if connection != 0 { return true }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }
        return IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS
    }

    private func readKeyInfo() -> (size: UInt32, type: UInt32)? {
        var input = KeyData()
        input.key = Self.key
        input.command = Command.readKeyInfo
        guard let output = call(input), SMCValue.string(output.keyInfo.type) == "flt " else { return nil }
        return (output.keyInfo.size, output.keyInfo.type)
    }

    private func call(_ input: KeyData) -> KeyData? {
        var input = input
        var output = KeyData()
        var size = MemoryLayout<KeyData>.stride
        let result = IOConnectCallStructMethod(connection, Command.structMethod, &input, MemoryLayout<KeyData>.stride, &output, &size)
        return result == KERN_SUCCESS && output.result == 0 ? output : nil
    }
}
