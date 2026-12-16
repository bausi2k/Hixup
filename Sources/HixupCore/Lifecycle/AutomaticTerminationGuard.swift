import Foundation

/// Abstraktion ueber `ProcessInfo`, damit das Abschalten der Automatic Termination testbar ist.
public protocol AutomaticTerminationControlling: AnyObject {
    func disableAutomaticTermination(_ reason: String)
}

extension ProcessInfo: AutomaticTerminationControlling {}

/// macOS beendet Apps ohne offenes Fenster still ("Automatic Termination"), ohne Absturzbericht.
/// Hixup misst und zeigt den Status dauerhaft und muss deshalb laufen bleiben.
public enum AutomaticTerminationGuard {
    public static let reason = "Hixup überwacht das System dauerhaft"

    public static func keepAlive(using controller: AutomaticTerminationControlling = ProcessInfo.processInfo) {
        controller.disableAutomaticTermination(reason)
    }
}
