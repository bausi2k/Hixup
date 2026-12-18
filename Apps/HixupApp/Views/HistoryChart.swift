import Charts
import HixupCore
import SwiftUI

/// Verlaufsdiagramm mit Alerts, Markern, optionaler Schwelle und hervorgehobenem Zeitpunkt.
struct HistoryChart: View {
    let title: String
    let unit: String
    let points: [(Date, Double)]
    let tint: Color
    let alerts: [HixupCore.Alert]
    let markers: [Marker]
    var threshold: Double?
    var domain: ClosedRange<Double>?
    let focusedTime: Date?
    /// Richtung der Schwelle fuer die Kennzahlenleiste; freier Speicher warnt unterhalb, alles andere oberhalb.
    var alertsBelowThreshold = false
    /// Optionale zweite Linie (gestrichelt), z. B. die Energie der Apps neben der Leistung des ganzen Macs.
    var secondary: (label: String, points: [(Date, Double)])?
    /// Hinterlegte Zeitabschnitte, z. B. erhoehte thermische Stufe; Farbe je Abschnitt.
    var bands: [(start: Date, end: Date, color: Color)] = []
    @State private var hoveredPoint: (Date, Double)?

    private var summary: SeriesSummary? {
        SeriesSummary(
            points: points,
            threshold: threshold.map { alertsBelowThreshold ? .below($0) : .above($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                if let secondary { legend(secondary.label) }
            }
            if points.isEmpty {
                Text(L10n.tr("Keine Daten im Zeitraum")).font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                chart.frame(minHeight: 140, maxHeight: .infinity)
                if let summary { summaryBar(summary) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var chart: some View {
        Chart {
            ForEach(Array(bands.enumerated()), id: \.offset) { _, band in
                RectangleMark(xStart: .value("Von", band.start), xEnd: .value("Bis", band.end))
                    .foregroundStyle(band.color.opacity(0.12))
            }
            ForEach(points, id: \.0) { point in
                AreaMark(x: .value("Zeit", point.0), y: .value(title, point.1))
                    .foregroundStyle(tint.opacity(0.18))
                LineMark(x: .value("Zeit", point.0), y: .value(title, point.1), series: .value("Reihe", "primary"))
                    .foregroundStyle(tint)
            }
            if let secondary {
                ForEach(secondary.points, id: \.0) { point in
                    LineMark(x: .value("Zeit", point.0), y: .value(secondary.label, point.1), series: .value("Reihe", "secondary"))
                        .foregroundStyle(tint.opacity(0.55))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2]))
                }
            }
            if let threshold {
                RuleMark(y: .value("Schwelle", threshold))
                    .foregroundStyle(.red.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    // Beim freien Speicher liegt die Kurve meist ueber der Schwelle; die Beschriftung gehoert darunter.
                    .annotation(position: alertsBelowThreshold ? .bottom : .top, alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Schwelle %@", "\(Int(threshold)) \(unit)"))
                            .font(.caption2).foregroundStyle(.red.opacity(0.8))
                    }
            }
            ForEach(alerts, id: \.timestamp) { alert in
                PointMark(x: .value("Alert", alert.timestamp), y: .value(title, value(at: alert.timestamp)))
                    .foregroundStyle(alert.severity == .critical ? Color.red : Color.orange)
                    .symbolSize(70)
            }
            ForEach(markers, id: \.timestamp) { marker in
                RuleMark(x: .value("Marker", marker.timestamp))
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 2]))
            }
            if let hoveredPoint {
                RuleMark(x: .value("Zeit", hoveredPoint.0))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        VStack(spacing: 1) {
                            Text("\(hoveredPoint.1.formatted(.number.precision(.fractionLength(1)).locale(L10n.locale))) \(unit)")
                                .font(.caption.weight(.semibold))
                            Text(hoveredPoint.0.formatted(date: .abbreviated, time: .standard))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(4)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                    }
            }
            if let focusedTime {
                RuleMark(x: .value("Auswahl", focusedTime))
                    .foregroundStyle(.primary)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            guard let frame = proxy.plotFrame else { return }
                            let x = location.x - geometry[frame].origin.x
                            hoveredPoint = proxy.value(atX: x, as: Date.self).flatMap(nearestPoint(to:))
                        case .ended:
                            hoveredPoint = nil
                        }
                    }
            }
        }
        .chartYAxisLabel(unit)
        .chartYScale(domain: domain.map { $0 } ?? 0...max((points + (secondary?.points ?? [])).map(\.1).max() ?? 1, 1) * 1.1)
    }

    private func legend(_ secondaryLabel: String) -> some View {
        HStack(spacing: 10) {
            Label { Text(title) } icon: { Capsule().fill(tint).frame(width: 14, height: 2) }
            Label { Text(secondaryLabel) } icon: { Capsule().fill(tint.opacity(0.55)).frame(width: 14, height: 1) }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .labelStyle(.titleAndIcon)
    }

    private func summaryBar(_ summary: SeriesSummary) -> some View {
        HStack(spacing: 16) {
            figure(L10n.tr("Min"), summary.minimum)
            figure(L10n.tr("Ø"), summary.mean)
            figure(L10n.tr("Max"), summary.maximum)
            if let seconds = summary.secondsBeyondThreshold {
                Spacer()
                Label(
                    seconds > 0 ? L10n.tr("%@ jenseits der Schwelle", StatusPresentation.durationText(seconds))
                        : L10n.tr("Nie jenseits der Schwelle"),
                    systemImage: seconds > 0 ? "exclamationmark.triangle" : "checkmark.circle"
                )
                .foregroundStyle(seconds > 0 ? Color.orange : Color.secondary)
            }
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
    }

    private func figure(_ label: String, _ value: Double) -> some View {
        HStack(spacing: 3) {
            Text(label).foregroundStyle(.secondary)
            Text("\(value.formatted(.number.precision(.fractionLength(unit == "W" ? 1 : 0)).locale(L10n.locale))) \(unit)")
                .monospacedDigit()
        }
    }

    private func nearestPoint(to date: Date) -> (Date, Double)? {
        points.min { abs($0.0.timeIntervalSince(date)) < abs($1.0.timeIntervalSince(date)) }
    }

    private func value(at date: Date) -> Double {
        nearestPoint(to: date)?.1 ?? 0
    }
}
