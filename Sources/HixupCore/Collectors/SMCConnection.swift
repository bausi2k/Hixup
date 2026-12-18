import Foundation
import IOKit

/// Verbindung zum System Management Controller (`AppleSMC`) ueber IOKit, ohne Root.
/// Liest `flt `-Schluessel und zaehlt die vorhandenen Schluessel auf. Thread-sicher.
public final class SMCConnection: @unchecked Sendable {
    /// Eine Verbindung fuer den ganzen Prozess; der Treiber erlaubt mehrere, jede kostet aber einen Kernel-Port.
    public static let shared = SMCConnection()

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
        static let readBytes: UInt8 = 5
        static let readIndex: UInt8 = 8
        static let readKeyInfo: UInt8 = 9
        static let structMethod: UInt32 = 2
    }

    private let lock = NSLock()
    private var connection: io_connect_t = 0
    private var keyInfos: [UInt32: (size: UInt32, type: UInt32)] = [:]

    public init() {}

    deinit {
        if connection != 0 { IOServiceClose(connection) }
    }

    /// Wert eines `flt `-Schluessels; `nil`, wenn es ihn nicht gibt oder er einen anderen Typ hat.
    public func float(_ key: String) -> Float? {
        lock.lock()
        defer { lock.unlock() }
        let code = SMCValue.fourCharCode(key)
        guard open(), let info = keyInfo(code), SMCValue.string(info.type) == "flt " else { return nil }
        var input = KeyData()
        input.key = code
        input.keyInfo.size = info.size
        input.command = Command.readBytes
        guard let output = call(input) else { return nil }
        let bytes = withUnsafeBytes(of: output.bytes) { Array($0.prefix(Int(info.size))) }
        return SMCValue.float(type: "flt ", bytes: bytes)
    }

    public func hasKey(_ key: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return open() && keyInfo(SMCValue.fourCharCode(key)) != nil
    }

    /// Alle Schluessel, die mit einem der Praefixe beginnen. Liest einmal die ganze Liste (~3.400 Schluessel, ~0,1 s).
    public func keys(withPrefixes prefixes: [String]) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        guard open(), let countInfo = keyInfo(SMCValue.fourCharCode("#KEY")) else { return [] }
        var input = KeyData()
        input.key = SMCValue.fourCharCode("#KEY")
        input.keyInfo.size = countInfo.size
        input.command = Command.readBytes
        guard let output = call(input) else { return [] }
        let count = withUnsafeBytes(of: output.bytes) { $0.prefix(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) } }
        var keys: [String] = []
        for index in 0..<count {
            var request = KeyData()
            request.command = Command.readIndex
            request.data32 = index
            guard let answer = call(request) else { continue }
            let key = SMCValue.string(answer.key)
            if prefixes.contains(where: key.hasPrefix) { keys.append(key) }
        }
        return keys
    }

    private func open() -> Bool {
        if connection != 0 { return true }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }
        return IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS
    }

    private func keyInfo(_ code: UInt32) -> (size: UInt32, type: UInt32)? {
        if let cached = keyInfos[code] { return cached }
        var input = KeyData()
        input.key = code
        input.command = Command.readKeyInfo
        guard let output = call(input) else { return nil }
        let info = (output.keyInfo.size, output.keyInfo.type)
        keyInfos[code] = info
        return info
    }

    private func call(_ input: KeyData) -> KeyData? {
        var input = input
        var output = KeyData()
        var size = MemoryLayout<KeyData>.stride
        let result = IOConnectCallStructMethod(connection, Command.structMethod, &input, MemoryLayout<KeyData>.stride, &output, &size)
        return result == KERN_SUCCESS && output.result == 0 ? output : nil
    }
}
