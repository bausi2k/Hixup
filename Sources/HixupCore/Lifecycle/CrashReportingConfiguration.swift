import Foundation

/// Entscheidet, ob Absturzberichte gesendet werden: nur mit Einwilligung und mit einer im Build hinterlegten DSN.
public enum CrashReportingConfiguration {
    /// Schluessel in der Info.plist von App und Agent; der Wert kommt aus der Build-Einstellung `SENTRY_DSN`.
    public static let infoKey = "HixupSentryDSN"

    public static func dsn(infoValue: String?, settings: AgentSettings) -> String? {
        guard settings.sendCrashReports,
              let value = infoValue?.trimmingCharacters(in: .whitespaces),
              !value.isEmpty, !value.hasPrefix("$(")
        else { return nil }
        return value
    }
}
