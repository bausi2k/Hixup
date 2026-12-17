import Foundation

/// Ampel einer Kennzahl-Kachel im Dashboard: grau bei normal, orange ueber der Schwelle, rot bei
/// anhaltendem Alarm. Gleiche Bedeutung wie beim Hund und bei den Alarmen.
public enum FigureLevel: Sendable, Equatable {
    case normal
    case warning
    case critical

    /// Unter der Schwelle orange; rot erst, wenn ein Speicher-Alarm anhaelt (knapp oder Druck kritisch).
    public static func freeMemory(percent: Double, threshold: Double, violations: [ActiveViolation]) -> FigureLevel {
        if violations.contains(where: { $0.isSustained && ["memory-low", "memory-pressure-critical"].contains($0.ruleID) }) {
            return .critical
        }
        if percent < threshold || violations.contains(where: { $0.ruleID.hasPrefix("memory-") }) { return .warning }
        return .normal
    }

    /// Ueber der Schwelle orange; rot, wenn die Last die Mindestdauer ueberschritten hat (Alarm aktiv).
    public static func systemCPU(percent: Double, threshold: Double, violations: [ActiveViolation]) -> FigureLevel {
        if violations.contains(where: { $0.isSustained && $0.ruleID == "cpu-system-high" }) { return .critical }
        return percent > threshold ? .warning : .normal
    }

    /// Nach dem schwersten Alarm im Zeitraum.
    public static func alerts(_ alerts: [Alert]) -> FigureLevel {
        if alerts.contains(where: { $0.severity == .critical }) { return .critical }
        return alerts.isEmpty ? .normal : .warning
    }
}
