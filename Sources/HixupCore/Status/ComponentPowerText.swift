import Foundation

/// Gemeinsamer Text der Leistungsaufteilung fuer Dashboard und Bericht.
public enum ComponentPowerText {
    /// Unter dieser Leistung wird die Neural Engine weggelassen; sie ist meist aus.
    static let neuralEngineThreshold = 0.05

    public static func watts(_ value: Double, language: AppLanguage? = nil) -> String {
        let locale = language.map { Locale(identifier: L10n.resolved($0) == .de ? "de_AT" : "en_GB") } ?? L10n.locale
        return value.formatted(.number.precision(.fractionLength(1)).grouping(.never).locale(locale)) + " W"
    }

    /// "CPU 6,2 W · GPU 1,1 W · RAM 0,7 W · Rest 4,5 W"; die Neural Engine nur, wenn sie arbeitet.
    public static func parts(_ power: ComponentPower, systemWatts: Double, language: AppLanguage? = nil) -> String {
        var items = [("CPU", power.cpuWatts), ("GPU", power.gpuWatts)]
        if power.neuralEngineWatts >= neuralEngineThreshold { items.append(("Neural Engine", power.neuralEngineWatts)) }
        items.append(("RAM", power.memoryWatts))
        items.append((L10n.translate("Rest", language: language), power.remainderWatts(systemWatts: systemWatts)))
        return items.map { "\($0.0) \(watts($0.1, language: language))" }.joined(separator: " · ")
    }
}
