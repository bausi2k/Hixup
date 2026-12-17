import Foundation

/// Einstellungen des Hintergrunddienstes. Fehlende oder ungueltige Werte fallen auf Standardwerte zurueck.
public struct AgentSettings: Codable, Equatable, Sendable {
    public static let defaults = AgentSettings()

    /// Sekunden zwischen zwei Messungen (1...300).
    public var sampleInterval: TimeInterval
    /// Aufbewahrungsdauer der Snapshots in Tagen (1...365).
    public var retentionDays: Int
    /// Prozesse, die unabhaengig von ihrer CPU-Last immer erfasst werden.
    public var watchedProcessNames: [String]
    /// Anzahl der Prozesse mit der hoechsten CPU-Last pro Snapshot (1...50).
    public var topProcessCount: Int
    /// Alarm, wenn der freie Speicher unter diesen Prozentwert faellt (1...90).
    public var memoryLowPercent: Double
    /// Alarm, wenn ein Prozess ueber diesem CPU-Wert (Prozent eines Kerns) liegt (50...1600).
    public var processCPUPercent: Double
    /// Alarm, wenn ein Prozess ueber dieser Leistungsaufnahme in Watt liegt (0,5...100).
    public var processEnergyWatts: Double
    /// Alarm, wenn die Gesamtauslastung aller Kerne ueber diesem Prozentwert liegt (30...100).
    public var systemCPUPercent: Double
    /// Sekunden, die niedriger Speicher anhalten muss (10...3600).
    public var memoryMinimumSeconds: TimeInterval
    /// Sekunden, die hohe CPU-Last oder hoher Energieverbrauch anhalten muss (10...3600).
    public var loadMinimumSeconds: TimeInterval
    /// Sprache der Oberflaeche in App und Agent.
    public var language: AppLanguage
    /// Alarme bei erhoehtem oder kritischem Speicherdruck des Systems.
    public var memoryPressureAlerts: Bool
    /// Einwilligung, Absturzberichte an Sentry zu senden. Standard aus: Hixup sendet ohne Zustimmung nichts.
    public var sendCrashReports: Bool
    /// Kurzer Ton, wenn ein Marker gesetzt wird (wie bisher Standard an).
    public var markerSound: Bool

    public init(
        sampleInterval: TimeInterval = 5,
        retentionDays: Int = 14,
        watchedProcessNames: [String] = [],
        topProcessCount: Int = 10,
        memoryLowPercent: Double = 15,
        processCPUPercent: Double = 200,
        processEnergyWatts: Double = 8,
        memoryMinimumSeconds: TimeInterval = 60,
        loadMinimumSeconds: TimeInterval = 120,
        systemCPUPercent: Double = 90,
        language: AppLanguage = .system,
        memoryPressureAlerts: Bool = true,
        sendCrashReports: Bool = false,
        markerSound: Bool = true
    ) {
        self.markerSound = markerSound
        self.sendCrashReports = sendCrashReports
        self.memoryPressureAlerts = memoryPressureAlerts
        self.language = language
        self.systemCPUPercent = systemCPUPercent
        self.memoryLowPercent = memoryLowPercent
        self.processCPUPercent = processCPUPercent
        self.processEnergyWatts = processEnergyWatts
        self.memoryMinimumSeconds = memoryMinimumSeconds
        self.loadMinimumSeconds = loadMinimumSeconds
        self.sampleInterval = sampleInterval
        self.retentionDays = retentionDays
        self.watchedProcessNames = watchedProcessNames
        self.topProcessCount = topProcessCount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = AgentSettings.defaults
        sampleInterval = try container.decodeIfPresent(TimeInterval.self, forKey: .sampleInterval) ?? fallback.sampleInterval
        retentionDays = try container.decodeIfPresent(Int.self, forKey: .retentionDays) ?? fallback.retentionDays
        watchedProcessNames = try container.decodeIfPresent([String].self, forKey: .watchedProcessNames) ?? fallback.watchedProcessNames
        topProcessCount = try container.decodeIfPresent(Int.self, forKey: .topProcessCount) ?? fallback.topProcessCount
        memoryLowPercent = try container.decodeIfPresent(Double.self, forKey: .memoryLowPercent) ?? fallback.memoryLowPercent
        processCPUPercent = try container.decodeIfPresent(Double.self, forKey: .processCPUPercent) ?? fallback.processCPUPercent
        processEnergyWatts = try container.decodeIfPresent(Double.self, forKey: .processEnergyWatts) ?? fallback.processEnergyWatts
        memoryMinimumSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .memoryMinimumSeconds) ?? fallback.memoryMinimumSeconds
        loadMinimumSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .loadMinimumSeconds) ?? fallback.loadMinimumSeconds
        systemCPUPercent = try container.decodeIfPresent(Double.self, forKey: .systemCPUPercent) ?? fallback.systemCPUPercent
        language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? fallback.language
        memoryPressureAlerts = try container.decodeIfPresent(Bool.self, forKey: .memoryPressureAlerts) ?? fallback.memoryPressureAlerts
        sendCrashReports = try container.decodeIfPresent(Bool.self, forKey: .sendCrashReports) ?? fallback.sendCrashReports
        markerSound = try container.decodeIfPresent(Bool.self, forKey: .markerSound) ?? fallback.markerSound
    }

    public func clamped() -> AgentSettings {
        AgentSettings(
            sampleInterval: min(max(sampleInterval, 1), 300),
            retentionDays: min(max(retentionDays, 1), 365),
            watchedProcessNames: watchedProcessNames,
            topProcessCount: min(max(topProcessCount, 1), 50),
            memoryLowPercent: min(max(memoryLowPercent, 1), 90),
            processCPUPercent: min(max(processCPUPercent, 50), 1_600),
            processEnergyWatts: min(max(processEnergyWatts, 0.5), 100),
            memoryMinimumSeconds: min(max(memoryMinimumSeconds, 10), 3_600),
            loadMinimumSeconds: min(max(loadMinimumSeconds, 10), 3_600),
            systemCPUPercent: min(max(systemCPUPercent, 30), 100),
            language: language,
            memoryPressureAlerts: memoryPressureAlerts,
            sendCrashReports: sendCrashReports,
            markerSound: markerSound
        )
    }

    /// Laedt und begrenzt die Einstellungen; bei fehlender oder defekter Datei gelten die Standardwerte.
    public static func load(from url: URL) -> AgentSettings {
        guard let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder().decode(AgentSettings.self, from: data)
        else { return defaults }
        return settings.clamped()
    }

    /// Speichert nur, wenn sich die (begrenzten) Werte gegenueber `previous` geaendert haben. Fuer das
    /// sofortige Uebernehmen im Einstellungsfenster, das bei jeder Aenderung aufruft.
    /// - Returns: `true`, wenn geschrieben wurde.
    @discardableResult
    public func save(to url: URL, ifChangedFrom previous: AgentSettings) throws -> Bool {
        let settings = clamped()
        guard settings != previous.clamped() else { return false }
        try settings.save(to: url)
        return true
    }

    public func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}
