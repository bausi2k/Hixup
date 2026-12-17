import Foundation

/// Takt der Live-Leistung im Dashboard: ruhig als Standard, schnell als Option ("Quick Power Updates").
public enum PowerUpdatePace: Equatable, Sendable {
    case calm
    case quick

    public init(quickUpdates: Bool) {
        self = quickUpdates ? .quick : .calm
    }

    /// Abstand zwischen zwei Messungen.
    public var interval: TimeInterval {
        switch self {
        case .calm: 3
        case .quick: 1
        }
    }

    /// Glaettungsfenster: Gesamtwert und Aufteilung gelten fuer dieselben letzten Sekunden.
    public var window: TimeInterval {
        switch self {
        case .calm: 15
        case .quick: 5
        }
    }

    /// Dauer, mit der Fuellung und Balken zum neuen Wert gleiten.
    public var transition: TimeInterval {
        switch self {
        case .calm: 2.5
        case .quick: 1.2
        }
    }
}
