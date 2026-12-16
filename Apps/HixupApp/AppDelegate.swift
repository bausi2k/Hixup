import AppKit

/// Oeffnet das Dashboard, wenn Hixup erneut gestartet oder im Dock angeklickt wird und kein Fenster offen ist.
/// Ohne Fenster laeuft Hixup nur als Menueleisten-Helfer; SwiftUI oeffnet ein `Window` dann nicht von selbst.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// SwiftUI beendet eine App, deren einziges Hauptfenster ein `Window` ist, sobald es geschlossen wird.
    /// Hixup laeuft danach als Menueleisten-Helfer weiter.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { Self.performDashboardMenuItem() }
        return true
    }

    /// SwiftUI bietet ausserhalb von Views keine `openWindow`-Aktion; der Menuebefehl "Dashboard oeffnen" (⌘0) schon.
    private static func performDashboardMenuItem() {
        for menu in NSApplication.shared.mainMenu?.items.compactMap(\.submenu) ?? [] {
            if let index = menu.items.firstIndex(where: { $0.keyEquivalent == HixupCommands.dashboardKey && $0.keyEquivalentModifierMask == .command }) {
                menu.performActionForItem(at: index)
                return
            }
        }
    }
}
