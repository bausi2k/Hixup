/// Wann der Hund im Dashboard-Kopf sich bewegt. Die Effekte laufen endlos und erzwingen bei jedem Bild ein
/// neues Layout der ganzen Seite; im Hintergrund kostete das 10–17 % CPU.
public enum MascotAnimation {
    /// Nur bei aktiver App und ohne "Bewegung reduzieren" (Bedienungshilfen).
    public static func isAnimated(appActive: Bool, reduceMotion: Bool) -> Bool {
        appActive && !reduceMotion
    }
}

/// Was neben dem Hund erscheint: Hecheln bei Warnung, eine Pfotenspur bei kritischem Zustand.
public enum MascotCompanion: Sendable, Equatable {
    case none
    case panting
    case running

    /// Anzahl der Pfoten in der Spur.
    public static let pawprintCount = 3

    public static func `for`(_ level: HealthLevel) -> MascotCompanion {
        switch level {
        case .warning: .panting
        case .critical: .running
        case .ok, .unknown: .none
        }
    }

    /// Pfoten erscheinen nacheinander, dann beginnt die Spur von vorn (Takt 0 = leer).
    public static func visiblePawprints(tick: Int) -> Int {
        tick % (pawprintCount + 1)
    }
}
