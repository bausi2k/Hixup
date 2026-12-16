import Foundation

/// Liest die Ausgabe von `top -l 1 -o mem -n 5 -stats pid,command,mem`. `top` kuerzt Namen auf
/// 16 Zeichen; der volle Name kommt daher ueber die PID aus `resolveName`.
public enum TopMemoryParser {
    public static let arguments = ["-l", "1", "-o", "mem", "-n", "5", "-stats", "pid,command,mem"]

    public static func parse(_ output: String, resolveName: (Int32) -> String?) -> [MemoryConsumer] {
        let lines = output.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let header = lines.firstIndex(where: { $0.hasPrefix("PID") && $0.contains("MEM") }) else { return [] }
        return lines[(header + 1)...].compactMap { line in
            let fields = line.split(separator: " ", omittingEmptySubsequences: true)
            guard fields.count >= 3, let pid = Int32(fields[0]), let bytes = bytes(String(fields[fields.count - 1])) else { return nil }
            let shortName = fields[1..<(fields.count - 1)].joined(separator: " ")
            return MemoryConsumer(name: resolveName(pid) ?? shortName, bytes: bytes)
        }
        .sorted { $0.bytes > $1.bytes }
    }

    /// "1489M", "16G", "700K-", "743M+" → Bytes.
    static func bytes(_ text: String) -> UInt64? {
        let trimmed = text.trimmingCharacters(in: CharacterSet(charactersIn: "+-"))
        guard let unit = trimmed.last else { return nil }
        let factors: [Character: Double] = ["B": 1, "K": 1_024, "M": 1_048_576, "G": 1_073_741_824, "T": 1_099_511_627_776]
        if let factor = factors[unit], let value = Double(trimmed.dropLast()) { return UInt64(value * factor) }
        return UInt64(trimmed)
    }
}
