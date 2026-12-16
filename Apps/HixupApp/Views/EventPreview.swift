import HixupCore
import SwiftUI

/// Vorschau des gewaehlten Ereignisses neben der Liste: Zeitpunkt, moegliche Ursachen und der Weg ins Detail.
struct EventPreview: View {
    let subject: DetailSubject?
    let model: DashboardModel
    let openDetail: (DetailSubject) -> Void
    @State private var insight: MarkerInsight?

    var body: some View {
        Group {
            if let subject {
                content(subject)
            } else {
                ContentUnavailableView(
                    L10n.tr("Nichts ausgewählt"),
                    systemImage: "pawprint",
                    description: Text(L10n.tr("Wähle links einen Alarm oder Marker. Hixup schnüffelt dann daran."))
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        // Die Einschaetzung liest die Datenbank; nur beim Wechsel des Ereignisses neu berechnen.
        .task(id: subject?.id) { insight = subject.flatMap(loadInsight) }
        .background(.background.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
    }

    private func content(_ subject: DetailSubject) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: icon(subject)).foregroundStyle(color(subject))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(subject)).font(.headline)
                    Text(time(subject).formatted(date: .abbreviated, time: .standard))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(L10n.tr("Details…")) { openDetail(subject) }
            }
            Text(L10n.tr("Mögliche Ursachen")).font(.subheadline.weight(.semibold))
            if let findings = insight?.findings, !findings.isEmpty {
                ForEach(findings.prefix(3), id: \.title) { finding in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(finding.title).font(.callout)
                        Text(finding.evidence).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } else {
                Text(L10n.tr("Keine auffälligen Werte rund um diesen Zeitpunkt."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func loadInsight(_ subject: DetailSubject) -> MarkerInsight? {
        switch subject {
        case .marker(let marker): model.insight(for: marker)
        case .alert(let alert): model.insight(forAlert: alert)
        }
    }

    private func title(_ subject: DetailSubject) -> String {
        switch subject {
        case .marker(let marker): marker.note ?? L10n.tr("Marker")
        case .alert(let alert): alert.title
        }
    }

    private func time(_ subject: DetailSubject) -> Date {
        switch subject {
        case .marker(let marker): marker.timestamp
        case .alert(let alert): alert.timestamp
        }
    }

    private func icon(_ subject: DetailSubject) -> String {
        switch subject {
        case .marker: "flag.fill"
        case .alert(let alert): alert.severity == .critical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill"
        }
    }

    private func color(_ subject: DetailSubject) -> Color {
        switch subject {
        case .marker: .blue
        case .alert(let alert): alert.severity == .critical ? .red : .orange
        }
    }
}
