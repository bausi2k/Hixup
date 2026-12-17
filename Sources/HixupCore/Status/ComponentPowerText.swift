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

/// Was die Leistungskachel zeigt. Startet die Live-Messung neu, braucht ihre Aufteilung einige Sekunden;
/// so lange fuellt die Aufteilung des Dienstes die Zeile, damit die Kachel nicht springt.
public struct PowerTileValue: Equatable, Sendable {
    public let watts: Double
    public let parts: ComponentPower?
    public let isLive: Bool

    public init(watts: Double, parts: ComponentPower?, isLive: Bool) {
        self.watts = watts
        self.parts = parts
        self.isLive = isLive
    }

    public static func make(live: LivePowerReading?, storedWatts: Double?, storedParts: ComponentPower?) -> PowerTileValue? {
        if let live { return PowerTileValue(watts: live.watts, parts: live.parts ?? storedParts, isLive: true) }
        return storedWatts.map { PowerTileValue(watts: $0, parts: storedParts, isLive: false) }
    }

    /// Immer eine Zeile, notfalls mit Platzhaltern, damit die Hoehe der Kachel gleich bleibt.
    public func breakdownText(language: AppLanguage? = nil) -> String {
        if let parts { return ComponentPowerText.parts(parts, systemWatts: watts, language: language) }
        let rest = L10n.translate("Rest", language: language)
        return "CPU – · GPU – · RAM – · \(rest) – W"
    }
}
