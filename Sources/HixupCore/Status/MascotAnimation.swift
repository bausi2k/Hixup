/// Wann der Hund im Dashboard-Kopf sich bewegt. Die Effekte laufen endlos und erzwingen bei jedem Bild ein
/// neues Layout der ganzen Seite; im Hintergrund kostete das 10–17 % CPU.
public enum MascotAnimation {
    /// Nur bei aktiver App und ohne "Bewegung reduzieren" (Bedienungshilfen).
    public static func isAnimated(appActive: Bool, reduceMotion: Bool) -> Bool {
        appActive && !reduceMotion
    }
}
