import AppKit
import HixupCore
import SwiftUI

/// Liste der immer erfassten Prozesse mit +/− darunter, wie in den Systemeinstellungen.
struct WatchedProcessesEditor: View {
    @Binding var list: WatchedProcessList
    @State private var selection = Set<String>()
    @State private var showPicker = false

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                ForEach(list.names, id: \.self) { name in
                    Label { Text(name) } icon: { ProcessIcon(name: name) }
                }
            }
            .frame(height: 110)
            .overlay {
                if list.names.isEmpty {
                    Text(L10n.tr("Keine Prozesse")).foregroundStyle(.secondary)
                }
            }
            .onDeleteCommand(perform: removeSelected)
            .accessibilityLabel(L10n.tr("Beobachtete Prozesse"))

            Divider()
            HStack(spacing: 0) {
                Button { showPicker = true } label: {
                    Image(systemName: "plus").frame(width: 24, height: 20)
                }
                .help(L10n.tr("Prozess hinzufügen"))
                .popover(isPresented: $showPicker, arrowEdge: .bottom) {
                    RunningProcessPicker(list: $list) { showPicker = false }
                }
                Divider().frame(height: 16)
                Button(action: removeSelected) {
                    Image(systemName: "minus").frame(width: 24, height: 20)
                }
                .disabled(selection.isEmpty)
                .help(L10n.tr("Ausgewählte entfernen"))
                Spacer()
            }
            .buttonStyle(.borderless)
            .padding(4)
        }
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.separator))
    }

    private func removeSelected() {
        list.remove(selection)
        selection.removeAll()
    }
}

/// Auswahl aus den gerade laufenden Prozessen (dieselben Namen, die Hixup misst) plus freie Eingabe.
private struct RunningProcessPicker: View {
    @Binding var list: WatchedProcessList
    let dismiss: () -> Void
    @State private var running: [String] = []
    @State private var query = ""
    @State private var selection: String?
    @State private var customName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Laufende Prozesse")).font(.headline)
            TextField(L10n.tr("Suchen"), text: $query).textFieldStyle(.roundedBorder)
            List(list.candidates(running: running, query: query), id: \.self, selection: $selection) { name in
                Label { Text(name) } icon: { ProcessIcon(name: name) }
                    .contextMenu { Button(L10n.tr("Hinzufügen")) { add(name) } }
            }
            .frame(width: 300, height: 260)
            .contextMenu(forSelectionType: String.self) { _ in } primaryAction: { names in names.forEach(add) }
            HStack {
                TextField(L10n.tr("Anderer Name"), text: $customName)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { add(customName); customName = "" }
                Button(L10n.tr("Hinzufügen")) {
                    if let selection { add(selection) } else { add(customName); customName = "" }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(selection == nil && customName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text(L10n.tr("Doppelklick übernimmt. Andere Namen für Prozesse, die gerade nicht laufen."))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding()
        .task { running = await Self.runningNames() }
    }

    private func add(_ name: String) {
        list.add(name)
        selection = nil
    }

    private static func runningNames() async -> [String] {
        await Task.detached { (try? SystemProcessLister().list().map(\.name)) ?? [] }.value
    }
}

/// App-Symbol, wenn ein laufendes Programm mit diesem Namen eines hat; sonst ein neutrales Symbol.
private struct ProcessIcon: View {
    let name: String

    var body: some View {
        if let icon = NSWorkspace.shared.runningApplications.first(where: {
            $0.executableURL?.lastPathComponent == name || $0.localizedName == name
        })?.icon {
            Image(nsImage: icon).resizable().frame(width: 16, height: 16)
        } else {
            Image(systemName: "gearshape").foregroundStyle(.secondary)
        }
    }
}
