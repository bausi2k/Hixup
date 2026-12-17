import Foundation

/// Gemeinsamer Text der Leistungsaufteilung fuer Dashboard und Bericht.
public enum ComponentPowerText {
    /// Unter dieser Leistung wird die Neural Engine weggelassen; sie ist meist aus.
    static let neuralEngineThreshold = 0.05

    public static func watts(_ value: Double, language: AppLanguage? = nil) -> String {
        number(value, language: language) + " W"
    }

    static func number(_ value: Double, language: AppLanguage?) -> String {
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

    /// Zwei kurze Zeilen fuer den Platz links neben dem Wert, notfalls mit Platzhaltern, damit die
    /// Kachel ihre Hoehe behaelt. Die Neural Engine nur, wenn sie arbeitet.
    public func breakdownLines(language: AppLanguage? = nil) -> [String] {
        let rest = L10n.translate("Rest", language: language)
        guard let parts else { return ["CPU – · GPU –", "RAM – · \(rest) – W"] }
        func value(_ watts: Double) -> String { ComponentPowerText.number(watts, language: language) }
        var first = "CPU \(value(parts.cpuWatts)) · GPU \(value(parts.gpuWatts))"
        if parts.neuralEngineWatts >= ComponentPowerText.neuralEngineThreshold {
            first += " · NE \(value(parts.neuralEngineWatts))"
        }
        return [first, "RAM \(value(parts.memoryWatts)) · \(rest) \(value(parts.remainderWatts(systemWatts: watts))) W"]
    }

    public enum Part: Sendable, Equatable {
        case cpu, gpu, neuralEngine, memory, rest
    }

    /// Anteile fuer den Mini-Balken, zusammen immer 1; leer ohne Aufteilung.
    public var barShares: [(part: Part, fraction: Double)] {
        guard let parts else { return [] }
        let rest = parts.remainderWatts(systemWatts: watts)
        let values: [(Part, Double)] = [
            (.cpu, parts.cpuWatts), (.gpu, parts.gpuWatts), (.neuralEngine, parts.neuralEngineWatts),
            (.memory, parts.memoryWatts), (.rest, rest)
        ]
        let total = values.map(\.1).reduce(0, +)
        guard total > 0 else { return [] }
        return values.map { (part: $0.0, fraction: $0.1 / total) }
    }
}
