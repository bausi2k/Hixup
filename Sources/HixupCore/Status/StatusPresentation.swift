import Foundation

/// Textliche und symbolische Darstellung des Status; bewusst ohne UI-Framework, damit testbar.
public enum StatusPresentation {
    public static func headline(for status: SystemStatus) -> String {
        switch status.level {
        case .unknown:
            return L10n.tr("Keine aktuellen Daten")
        case .ok:
            return L10n.tr("Alles in Ordnung")
        case .warning, .critical:
            let sustained = status.violations.filter(\.isSustained)
            guard let first = sustained.first else { return L10n.tr("Alles in Ordnung") }
            let others = sustained.count - 1
            return others > 0 ? L10n.tr("%@ und %d weitere", first.title, others) : first.title
        }
    }

    public static var hungriestAppTitle: String { L10n.tr("Ressourcenhungrigste App") }
    public static var hungriestAppRangeTitle: String { L10n.tr("Ressourcenhungrigste Apps im Zeitraum") }

    /// Stimmung des Hundes zum Gesamtstatus; die Alarmtexte selbst bleiben sachlich.
    public static func mood(for level: HealthLevel) -> String {
        switch level {
        case .unknown: L10n.tr("Hixup schläft tief – keine Daten.")
        case .ok: L10n.tr("Alles ruhig, Hixup döst.")
        case .warning: L10n.tr("Hixup spitzt die Ohren.")
        case .critical: L10n.tr("Hixup schlägt an!")
        }
    }

    /// Name der Prozessgruppe mit der hoechsten Belastung, falls vorhanden.
    public static func hungriestApp(in status: SystemStatus) -> String? {
        status.offenders.first?.name
    }

    /// SF-Symbol fuer die Menueleiste (monochrom, Zustand ueber die Form erkennbar).
    public static func symbolName(for level: HealthLevel) -> String {
        switch level {
        case .unknown: "waveform.path.ecg.rectangle"
        case .ok: "waveform.path.ecg"
        case .warning: "exclamationmark.triangle"
        case .critical: "exclamationmark.octagon"
        }
    }

    public static func valueText(_ violation: ActiveViolation) -> String {
        if violation.metric == .memoryPressure { return MemoryPressureLevel(numeric: violation.value).name() }
        return format(violation.value, metric: violation.metric)
    }

    public static func thresholdText(_ violation: ActiveViolation) -> String {
        let direction = violation.comparison == .above ? L10n.tr("über") : L10n.tr("unter")
        if violation.metric == .memoryPressure {
            return "\(direction) \(MemoryPressureLevel(numeric: violation.threshold).name())"
        }
        return "\(direction) \(format(violation.threshold, metric: violation.metric))"
    }

    public static func label(for reason: OffenderReason) -> String {
        switch reason {
        case .cpu: L10n.tr("CPU")
        case .energy: L10n.tr("Energie")
        case .memory: L10n.tr("Speicher")
        case .wakeups: L10n.tr("Wakeups")
        }
    }

    /// Text der Benachrichtigung zu einem Alert; Speicherdruck-Alerts nennen die Stufe statt Zahlen.
    public static func alertBody(for alert: Alert) -> String {
        if alert.ruleID.hasPrefix("memory-pressure") {
            return L10n.tr("Speicherdruck: %@", MemoryPressureLevel(numeric: alert.value).name())
        }
        let measured = String(format: "%.0f", alert.value)
        let threshold = String(format: "%.0f", alert.threshold)
        let cause = alert.detail.map { " (\($0))" } ?? ""
        return L10n.tr("Messwert %@, Schwelle %@%@", measured, threshold, cause)
    }

    /// Dauer in der groessten sinnvollen Einheit, z. B. "45 s", "2 Min." oder "1 Std. 5 Min.".
    public static func durationText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        if total < 60 { return L10n.tr("%d s", total) }
        let minutes = total / 60
        if minutes < 60 { return L10n.tr("%d Min.", minutes) }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? L10n.tr("%d Std.", hours) : L10n.tr("%d Std. %d Min.", hours, rest)
    }

    /// Eine Zeile je Verstoss: Wert, Schwelle und Dauer.
    public static func violationLine(_ violation: ActiveViolation) -> String {
        L10n.tr(
            "%@ (Schwelle %@), seit %@",
            valueText(violation), thresholdText(violation), durationText(violation.duration)
        )
    }

    /// Die Kennzahl, die ihrem Referenzwert am naechsten kommt, als kurzer Text fuer die Rangliste.
    public static func headlineMetric(for offender: Offender) -> String {
        let limits = OffenderThresholds.defaults
        let candidates: [(ratio: Double, text: String)] = [
            (offender.cpuPercent / limits.cpuPercent, L10n.tr("CPU %@ %%", number(offender.cpuPercent, fraction: 0))),
            (offender.energyWatts / limits.energyWatts, L10n.tr("%@ W", number(offender.energyWatts, fraction: 1))),
            (
                Double(offender.residentBytes) / Double(limits.residentBytes),
                L10n.tr("%@ GB RAM", number(Double(offender.residentBytes) / 1_073_741_824, fraction: 1))
            ),
            (
                offender.wakeupsPerSecond / limits.wakeupsPerSecond,
                L10n.tr("%@ Wakeups/s", number(offender.wakeupsPerSecond, fraction: 0))
            )
        ]
        return candidates.max { $0.ratio < $1.ratio }?.text ?? ""
    }

    public static func cpuText(_ percent: Double) -> String {
        L10n.tr("%@ %%", number(percent, fraction: 0))
    }

    public static func temperatureText(_ celsius: Double) -> String {
        "\(number(celsius, fraction: 0)) °C"
    }

    public static func energyText(_ watts: Double) -> String {
        L10n.tr("%@ W", number(watts, fraction: 1))
    }

    public static func memoryText(bytes: UInt64) -> String {
        let megabytes = Double(bytes) / 1_048_576
        if megabytes < 1_024 { return L10n.tr("%@ MB", number(megabytes, fraction: 0)) }
        return L10n.tr("%@ GB", number(megabytes / 1_024, fraction: 1))
    }

    private static func number(_ value: Double, fraction: Int) -> String {
        value.formatted(.number.precision(.fractionLength(fraction)).grouping(.never).locale(L10n.locale))
    }

    private static func format(_ value: Double, metric: Metric) -> String {
        let fraction = metric == .highestProcessEnergyWatts ? 1 : 0
        let number = value.formatted(.number.precision(.fractionLength(fraction)).grouping(.never).locale(L10n.locale))
        return "\(number) \(metric == .highestProcessEnergyWatts ? "W" : "%")"
    }
}
