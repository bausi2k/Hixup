import Foundation

/// Gesamtleistung und Aufteilung aus demselben Moment, fuer die Live-Anzeige im Dashboard.
public struct LivePowerReading: Equatable, Sendable {
    public let watts: Double
    public let parts: ComponentPower?

    public init(watts: Double, parts: ComponentPower?) {
        self.watts = watts
        self.parts = parts
    }
}

/// Misst im Vordergrund selbst im Takt von `pace`. Im Hintergrund misst nur der Dienst im eingestellten
/// Intervall; die Live-Werte landen nicht in der Datenbank.
public final class LivePowerSampler: Sendable {
    public let pace: PowerUpdatePace

    private let total: SystemPowerCollector
    private let parts: ComponentPowerCollector
    private let lock = NSLock()
    nonisolated(unsafe) private var recent: [(date: Date, watts: Double)] = []

    public init(
        pace: PowerUpdatePace = .calm,
        total: SystemPowerCollector = SystemPowerCollector(),
        parts: ComponentPowerCollector? = nil
    ) {
        self.pace = pace
        self.total = total
        self.parts = parts ?? ComponentPowerCollector(span: pace.window)
    }

    public func sample(at date: Date) -> LivePowerReading? {
        let breakdown = parts.collect(at: date)
        guard let watts = total.collect() else { return nil }
        lock.lock()
        defer { lock.unlock() }
        recent.append((date, watts))
        recent.removeAll { date.timeIntervalSince($0.date) >= pace.window }
        let average = recent.map(\.watts).reduce(0, +) / Double(recent.count)
        return LivePowerReading(watts: average, parts: breakdown)
    }

    /// Live nur, solange die App aktiv ist und das Dashboard zu sehen ist.
    public static func shouldRun(appActive: Bool, dashboardVisible: Bool) -> Bool {
        appActive && dashboardVisible
    }
}
