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

    /// Wachsam: im Takt von 0,5 s; 8 Takte (4 s) Ohren unten, dann 2 Takte (1 s) gespitzt.
    public static let alertFrameInterval = 0.5
    static let alertCycleTicks = 10
    static let alertEarsUpTicks = 2

    /// Takt der Bildwechsel; nil fuer die Haltung, die still bleibt.
    public var frameInterval: Double? {
        switch self {
        case .sitting: nil
        case .alert: Self.alertFrameInterval
        case .running: Self.gallopFrameInterval
        }
    }

    public static func `for`(_ level: HealthLevel) -> MascotPose {
        switch level {
        case .warning: .alert
        case .critical: .running
        case .ok, .unknown: .sitting
        }
    }

    /// Symbolname für den Takt `tick`: der Galopp wechselt die Phase, der wachsame Hund spitzt periodisch die Ohren.
    public func symbolName(tick: Int) -> String {
        switch self {
        case .sitting:
            return "hixup.dog.sit"
        case .alert:
            let step = ((tick % Self.alertCycleTicks) + Self.alertCycleTicks) % Self.alertCycleTicks
            return step >= Self.alertCycleTicks - Self.alertEarsUpTicks ? "hixup.dog.alert.ears" : "hixup.dog.alert"
        case .running:
            let phase = ((tick % Self.gallopPhaseCount) + Self.gallopPhaseCount) % Self.gallopPhaseCount
            return "hixup.dog.run.\(phase + 1)"
        }
    }
}
