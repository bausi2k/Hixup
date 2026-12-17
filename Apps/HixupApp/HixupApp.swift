import HixupCore
import SwiftUI

@main
struct HixupApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var service = AgentServiceController()
    @State private var model = StatusModel()
    @State private var dashboard = DashboardModel()
    @State private var language = LanguageModel()
    @State private var visibility = VisibilityModel()

    init() {
        AutomaticTerminationGuard.keepAlive()
        CrashReporter.start()
    }

    var body: some Scene {
        MenuBarExtra(isInserted: Binding(get: { visibility.value.showMenuBarItem }, set: { visibility.setMenuBar($0) })) {
            StatusPopover(model: model, service: service).environment(language)
        } label: {
            Image(systemName: StatusPresentation.symbolName(for: model.level))
        }
        .menuBarExtraStyle(.window)

        Window("Hixup", id: "dashboard") {
            DashboardView(status: model, model: dashboard).environment(language)
        }
        .defaultLaunchBehavior(visibility.value.showInDock ? .presented : .suppressed)
        .commands { HixupCommands(model: model) }

        Settings {
            // Das Fenster folgt der Inhaltsgroesse und waechst nach unten, im selben Takt wie die Klapp-Animation;
            // sonst blitzen beim Aufklappen der Feineinstellung fuer ein paar Frames leere Flaechen auf.
            SettingsView().environment(language).environment(visibility)
                .windowResizeAnchor(.top)
        }
        .windowResizability(.contentSize)
    }
}
