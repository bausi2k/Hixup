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

    /// Nach der thermischen Stufe von macOS: ab "erhoeht" drosselt das System, "kritisch" ist rot.
    public static func thermal(_ level: ThermalLevel) -> FigureLevel {
        switch level {
        case .nominal: .normal
        case .fair, .serious: .warning
        case .critical: .critical
        }
    }

    /// Nach dem schwersten Alarm im Zeitraum.
    public static func alerts(_ alerts: [Alert]) -> FigureLevel {
        if alerts.contains(where: { $0.severity == .critical }) { return .critical }
        return alerts.isEmpty ? .normal : .warning
    }
}

/// Fuellstand einer Kennzahl-Kachel (0...1); nil heisst keine Fuellung.
public enum FigureFill {
    /// Prozentwerte fuellen nach ihrem Anteil.
    public static func percent(_ value: Double?) -> Double? {
        value.map { min(max($0 / 100, 0), 1) }
    }

    /// Temperatur relativ zu 100 °C, knapp unter der Grenze, ab der Apple Silicon drosselt.
    public static func temperature(_ celsius: Double?) -> Double? {
        celsius.map { min(max($0 / 100, 0), 1) }
    }

    /// Leistung relativ zum Netzteil; am Akku relativ zum Maximum im gewaehlten Zeitraum.
    public static func power(watts: Double, adapterWatts: Int?, rangeMaxWatts: Double?) -> Double? {
        let scale = adapterWatts.map(Double.init) ?? rangeMaxWatts
        guard let scale, scale > 0 else { return nil }
        return min(max(watts / scale, 0), 1)
    }
}
