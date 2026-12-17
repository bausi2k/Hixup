import Foundation

/// Ersetzt Benutzer- und Rechnernamen im Bericht, bevor er die App verlaesst (z. B. fuer eine KI-Analyse).
public struct ReportAnonymizer: Sendable {
    private let replacements: [(name: String, placeholder: String)]

    public init(userNames: [String], hostNames: [String]) {
        let pairs = userNames.map { ($0, "‹Benutzer›") } + hostNames.map { ($0, "‹Mac›") }
        // Laengere Namen zuerst, damit "Klaus Gruber" vor "Klaus" ersetzt wird; sehr kurze Namen nicht.
        replacements = pairs
            .filter { $0.0.count >= 3 }
            .sorted { $0.0.count > $1.0.count }
            .map { (name: $0.0, placeholder: $0.1) }
    }

    /// Namen dieses Macs und des angemeldeten Benutzers.
    public static var current: ReportAnonymizer {
        let host = ProcessInfo.processInfo.hostName
        let shortHost = host.components(separatedBy: ".").first ?? host
        return ReportAnonymizer(
            userNames: [NSUserName(), NSFullUserName()],
            hostNames: [host, shortHost, Host.current().localizedName ?? ""]
        )
    }

    public func anonymize(_ text: String) -> String {
        replacements.reduce(text) { $0.replacingOccurrences(of: $1.name, with: $1.placeholder) }
    }
}
