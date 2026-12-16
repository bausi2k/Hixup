import Foundation

/// Bestimmt den Anzeigenamen eines Prozesses. `proc_name` kuerzt auf rund 31 Zeichen; der Dateiname des
/// Programms im Pfad ist vollstaendig.
enum ProcessNaming {
    static func displayName(path: String?, fallback: String, pid: Int32 = 0) -> String {
        if let path, !path.isEmpty {
            let last = (path as NSString).lastPathComponent
            if !last.isEmpty { return last }
        }
        return fallback.isEmpty ? "pid \(pid)" : fallback
    }

    /// Name der aeussersten `.app` im Pfad, damit Helfer (z. B. "Google Chrome Helper (Renderer)") ihrer App
    /// zugeordnet werden; `nil` fuer Prozesse ausserhalb eines App-Bundles.
    static func appName(path: String?) -> String? {
        guard let path else { return nil }
        let bundle = path.split(separator: "/").first { $0.hasSuffix(".app") }
        return bundle.map { String($0.dropLast(4)) }
    }
}
