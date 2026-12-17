import Foundation

/// Gemeinsamer Text der Leistungsaufteilung fuer Dashboard und Bericht.
public enum ComponentPowerText {
    /// Unter dieser Leistung wird die Neural Engine weggelassen; sie ist meist aus.
    static let neuralEngineThreshold = 0.05

    public static func watts(_ value: Double, language: AppLanguage? = nil) -> String {
        number(value, language: language) + " W"
    }

    private static func number(_ value: Double, language: AppLanguage?) -> String {
        let locale = language.map { Locale(identifier: L10n.resolved($0) == .de ? "de_AT" : "en_GB") } ?? L10n.locale
        return value.formatted(.number.precision(.fractionLength(1)).grouping(.never).locale(locale))
    }

    /// "CPU 6,2 · GPU 1,1 · RAM 0,7 · Rest 4,5 W" (Einheit nur am Ende, passt in eine Zeile der Kachel);
    /// die Neural Engine nur, wenn sie arbeitet.
    public static func parts(_ power: ComponentPower, systemWatts: Double, language: AppLanguage? = nil) -> String {
        var items = [("CPU", power.cpuWatts), ("GPU", power.gpuWatts)]
        if power.neuralEngineWatts >= neuralEngineThreshold { items.append(("Neural Engine", power.neuralEngineWatts)) }
        items.append(("RAM", power.memoryWatts))
        items.append((L10n.translate("Rest", language: language), power.remainderWatts(systemWatts: systemWatts)))
        return items.map { "\($0.0) \(number($0.1, language: language))" }.joined(separator: " · ") + " W"
    }
}
