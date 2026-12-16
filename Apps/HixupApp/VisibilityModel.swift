import AppKit
import HixupCore
import Observation
import OSLog

/// Dock-Symbol und Menueleisten-Symbol der App; wird in den UserDefaults gespeichert.
/// Laeuft der Menueleisten-Helfer, steht Hixup nur im Dock, solange ein Fenster offen ist (wie Docker Desktop).
@MainActor @Observable
final class VisibilityModel {
    private static let dockKey = "showInDock"
    private static let menuBarKey = "showMenuBarItem"

    private(set) var value: AppVisibility
    private var windowOpen = false
    private let logger = Logger(subsystem: "casa.gruber.hixup", category: "visibility")
    private var observers: [NSObjectProtocol] = []

    init() {
        let defaults = UserDefaults.standard
        let stored = AppVisibility(
            showInDock: defaults.object(forKey: Self.dockKey) as? Bool ?? true,
            showMenuBarItem: defaults.object(forKey: Self.menuBarKey) as? Bool ?? true
        )
        value = stored.normalized()
        applyActivationPolicy()
        observeWindows()
        // Ob SwiftUI beim Start ein Fenster oeffnet (oder wiederherstellt), steht erst nach dem ersten Durchlauf fest.
        DispatchQueue.main.async { [weak self] in self?.refreshWindowState(closing: nil) }
    }

    func setDock(_ enabled: Bool) { update(value.settingDock(enabled)) }
    func setMenuBar(_ enabled: Bool) { update(value.settingMenuBar(enabled)) }

    private func update(_ new: AppVisibility) {
        // MenuBarExtra ruft den Setter laufend mit dem aktuellen Wert auf; ohne Aenderung darf nichts passieren.
        guard new != value else { return }
        let dockWasHidden = !value.showInDock
        value = new
        let defaults = UserDefaults.standard
        defaults.set(new.showInDock, forKey: Self.dockKey)
        defaults.set(new.showMenuBarItem, forKey: Self.menuBarKey)
        applyActivationPolicy()
        if dockWasHidden && new.showInDock { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    private func observeWindows() {
        let center = NotificationCenter.default
        let shown: [Notification.Name] = [
            NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification,
            NSWindow.didChangeOcclusionStateNotification, NSWindow.didMiniaturizeNotification
        ]
        for name in shown {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshWindowState(closing: nil) }
            })
        }
        observers.append(center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { [weak self] note in
            let closing = (note.object as AnyObject?).map(ObjectIdentifier.init)
            MainActor.assumeIsolated { self?.refreshWindowState(closing: closing) }
        })
    }

    private func refreshWindowState(closing: ObjectIdentifier?) {
        let open = NSApplication.shared.windows.contains { ObjectIdentifier($0) != closing && Self.isAppWindow($0) }
        guard open != windowOpen else { return }
        windowOpen = open
        applyActivationPolicy()
        if open { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    /// Hauptfenster, Einstellungen und Detailfenster zaehlen, auch minimiert; das Popover der Menueleiste nicht.
    private static func isAppWindow(_ window: NSWindow) -> Bool {
        (window.isVisible || window.isMiniaturized) && window.styleMask.contains(.titled) && !(window is NSPanel)
    }

    private func applyActivationPolicy() {
        let policy: NSApplication.ActivationPolicy = value.showsDockIcon(windowOpen: windowOpen) ? .regular : .accessory
        // SwiftUI kann den Initialisierer mehrfach ausfuehren; ein unveraenderter Wert darf nichts bewirken.
        guard NSApplication.shared.activationPolicy() != policy else { return }
        NSApplication.shared.setActivationPolicy(policy)
        logger.info("Dock-Symbol \(policy == .regular ? "an" : "aus", privacy: .public), Fenster offen: \(self.windowOpen, privacy: .public)")
    }
}
