import HixupCore
import SwiftUI

/// Eintraege im Ablage-Menue, damit Hixup wie eine normale Mac-App ueber die Menueleiste bedienbar ist.
struct HixupCommands: Commands {
    static let dashboardKey = "0"
    let model: StatusModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            HixupMenuItems(model: model)
        }
    }
}

private struct HixupMenuItems: View {
    let model: StatusModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L10n.tr("Dashboard öffnen")) { openWindow(id: "dashboard") }
            .keyboardShortcut(KeyEquivalent(Character(HixupCommands.dashboardKey)))
        Button(L10n.tr("Marker setzen")) { model.addMarker() }
            .keyboardShortcut("h", modifiers: [.control, .option, .command])
    }
}
