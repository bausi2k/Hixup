import Foundation

/// Ein Diagnosebericht von macOS im Fenster um einen Marker. Gespeichert werden nur App, Art und Zeit,
/// nicht der Inhalt und nicht der Rechnername aus dem Dateinamen.
public struct DiagnosticReport: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case hang, spin, crash, jetsam, cpu, wakeups, diskWrites, resource

        /// Haenger, Stocken, Absturz und Speicher-Notabschaltung betreffen den Nutzer direkt.
        public var isUserVisible: Bool { [.hang, .spin, .crash, .jetsam].contains(self) }

        public func name(language: AppLanguage? = nil) -> String {
            let key = switch self {
            case .hang: "Hänger"
            case .spin: "Stocken"
            case .crash: "Absturz"
            case .jetsam: "Speicher-Notabschaltung"
            case .cpu: "CPU-Bericht"
            case .wakeups: "Aufweck-Bericht"
            case .diskWrites: "Schreibbericht"
            case .resource: "Ressourcenbericht"
            }
            return L10n.translate(key, language: language)
        }
    }

    public let app: String
    public let kind: Kind
    public let date: Date

    public init(app: String, kind: Kind, date: Date) {
        self.app = app
        self.kind = kind
        self.date = date
    }

    /// Ordner mit Berichten des Benutzers und des Systems; Dateiname und Aenderungszeit sind ohne Root lesbar.
    public static let directories = [
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports"),
        URL(fileURLWithPath: "/Library/Logs/DiagnosticReports")
    ]

    /// Rueckblick ab dem Marker; Haenger-Berichte entstehen oft erst, wenn der Haenger vorbei ist.
    public static let lookback: TimeInterval = 300

    /// Interne Telemetrie von macOS, die nichts ueber Ruckler aussagt.
    private static let ignoredPrefixes = ["Analytics-", "proactive_event_tracker", "SFA-"]

    /// Liest App und Art aus Namen wie `App_2026-12-16-122438_Host.hang`, `App-2026-12-16-101010.ips`
    /// oder `App_2026-12-16-120000_Host.cpu_resource.diag`.
    public static func parse(fileName: String, modified: Date) -> DiagnosticReport? {
        guard !ignoredPrefixes.contains(where: fileName.hasPrefix),
              let match = fileName.firstMatch(of: /^(.+?)[_-]\d{4}-\d{2}-\d{2}-\d{6}(?:_[^.]+)?\.(.+)$/)
        else { return nil }
        let app = String(match.1)
        let suffix = String(match.2)
        let kind: Kind
        switch suffix {
        case "hang": kind = .hang
        case "spin": kind = .spin
        case "crash": kind = .crash
        case "ips": kind = app == "JetsamEvent" ? .jetsam : .crash
        case "cpu_resource.diag": kind = .cpu
        case "wakeups_resource.diag": kind = .wakeups
        case "diag": kind = app == "disk writes" ? .diskWrites : .resource
        default: return nil
        }
        return DiagnosticReport(app: app, kind: kind, date: modified)
    }

    /// Berichte von `lookback` vor dem Marker bis zum Ende der Messung, neueste zuerst.
    public static func inWindow(files: [(name: String, modified: Date)], marker: Date, collectedAt: Date) -> [DiagnosticReport] {
        let start = marker.addingTimeInterval(-lookback)
        return files
            .filter { $0.modified >= start && $0.modified <= collectedAt }
            .compactMap { parse(fileName: $0.name, modified: $0.modified) }
            .sorted { $0.date > $1.date }
    }
}

/// Was die Tiefenmessung selbst gekostet hat, damit Hixup nicht als Ursache erscheint.
public struct MeasurementCost: Codable, Equatable, Sendable {
    public let durationSeconds: Double
    /// CPU-Zeit von Hixup und seinen Hilfsprozessen (`ping`, `top`).
    public let cpuSeconds: Double

    public init(durationSeconds: Double, cpuSeconds: Double) {
        self.durationSeconds = durationSeconds
        self.cpuSeconds = cpuSeconds
    }

    /// CPU-Zeit dieses Prozesses und beendeter Kindprozesse in Sekunden.
    static func processCPUSeconds() -> Double {
        func seconds(_ who: Int32) -> Double {
            var usage = rusage()
            getrusage(who, &usage)
            func value(_ time: timeval) -> Double { Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000 }
            return value(usage.ru_utime) + value(usage.ru_stime)
        }
        return seconds(RUSAGE_SELF) + seconds(RUSAGE_CHILDREN)
    }
}
