/// Wann der Hund im Dashboard-Kopf sich bewegt. Die Effekte laufen endlos und erzwingen bei jedem Bild ein
/// neues Layout der ganzen Seite; im Hintergrund kostete das 10–17 % CPU.
public enum MascotAnimation {
    /// Nur bei aktiver App und ohne "Bewegung reduzieren" (Bedienungshilfen).
    public static func isAnimated(appActive: Bool, reduceMotion: Bool) -> Bool {
        appActive && !reduceMotion
    }
}

/// Die Haltung des Hundes je Zustand, gezeichnet als eigene SF Symbols im Asset-Katalog.
public enum MascotPose: Sendable, Equatable {
    /// Sitzt ruhig: alles gut, oder noch keine Daten.
    case sitting
    /// Steht wachsam: Warnung.
    case alert
    /// Galoppiert: kritisch.
    case running

    /// Der Galopp besteht aus vier Phasen; ein Sprung dauert 0,72 s.
    public static let gallopPhaseCount = 4
    public static let gallopFrameInterval = 0.18

    public static func `for`(_ level: HealthLevel) -> MascotPose {
        switch level {
        case .warning: .alert
        case .critical: .running
        case .ok, .unknown: .sitting
        }
    }

    /// Symbolname für den Takt `tick`; nur der Galopp wechselt mit dem Takt die Phase.
    public func symbolName(tick: Int) -> String {
        switch self {
        case .sitting:
            return "hixup.dog.sit"
        case .alert:
            return "hixup.dog.alert"
        case .running:
            let phase = ((tick % Self.gallopPhaseCount) + Self.gallopPhaseCount) % Self.gallopPhaseCount
            return "hixup.dog.run.\(phase + 1)"
        }
    }
}
