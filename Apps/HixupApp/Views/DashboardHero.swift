import HixupCore
import SwiftUI

/// Kopf des Dashboards: Hixup als Hund im aktuellen Zustand, Stimmung, Zeitraum und die vier wichtigsten Zahlen.
struct DashboardHero: View {
    let status: StatusModel
    let history: History?
    @Binding var range: HistoryRange
    let settings: AgentSettings
    /// Sekundenwerte, solange das Dashboard im Vordergrund ist; sonst `nil` und es gilt der letzte Messpunkt.
    var livePower: LivePowerReading?

    @State private var waveVisible = false
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isAnimated: Bool {
        MascotAnimation.isAnimated(appActive: activeState != .inactive, reduceMotion: reduceMotion)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                mascot
                VStack(alignment: .leading, spacing: 2) {
                    Text(status.status.map(StatusPresentation.headline(for:)) ?? L10n.tr("Keine aktuellen Daten"))
                        .font(.title.weight(.semibold))
                    Text(subtitle).foregroundStyle(.secondary)
                }
                Spacer()
                Picker(L10n.tr("Zeitraum"), selection: $range) {
                    ForEach(HistoryRange.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
            }
            .accessibilityElement(children: .combine)
            if let history { figures(history) }
        }
        .onChange(of: history?.markers.count ?? 0) { old, new in
            guard new > old else { return }
            waveVisible = true
            Task {
                try? await Task.sleep(for: .seconds(2))
                waveVisible = false
            }
        }
    }

    private var subtitle: String {
        let mood = StatusPresentation.mood(for: status.level)
        guard let name = status.status.flatMap(StatusPresentation.hungriestApp(in:)) else { return mood }
        return "\(mood) " + L10n.tr("Am hungrigsten: %@", name)
    }

    // MARK: - Hund

    private var mascot: some View {
        ZStack(alignment: .topTrailing) {
            dog
                .font(.system(size: 40))
                .foregroundStyle(status.level.color)
                .frame(width: 64, height: 56)
            Image(systemName: "dot.radiowaves.right")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.blue)
                .symbolEffect(.variableColor.iterative, isActive: waveVisible)
                .opacity(waveVisible ? 1 : 0)
                .offset(x: 14, y: -6)
                .animation(.easeOut(duration: 0.3), value: waveVisible)
                .accessibilityLabel(L10n.tr("Marker gesetzt"))
        }
        .help(StatusPresentation.mood(for: status.level))
    }

    /// Doesen, Ohren spitzen, anschlagen: die Animation folgt dem Gesamtstatus. Im Hintergrund und mit
    /// "Bewegung reduzieren" steht der Hund still; die Farbe zeigt den Zustand weiter an.
    @ViewBuilder
    private var dog: some View {
        switch status.level {
        case .ok: Image(systemName: "dog.fill").symbolEffect(.breathe.pulse, options: .repeating, isActive: isAnimated)
        case .warning: Image(systemName: "dog.fill").symbolEffect(.wiggle, options: .repeat(.periodic(delay: 2)), isActive: isAnimated)
        case .critical: Image(systemName: "dog.fill").symbolEffect(.bounce, options: .repeat(.periodic(delay: 0.6)), isActive: isAnimated)
        case .unknown: Image(systemName: "dog")
        }
    }

    // MARK: - Zahlen

    private func figures(_ history: History) -> some View {
        let latest = history.points.last
        let violations = status.status?.violations ?? []
        // Gleich hohe Kacheln: die Leistungskachel hat Zusatzzeilen, die anderen wachsen mit.
        return HStack(alignment: .top, spacing: 12) {
            FigureTile(
                title: L10n.tr("Freier Speicher"), value: latest.map { percent($0.availableMemoryPercent) }, symbol: "memorychip",
                level: latest.map {
                    FigureLevel.freeMemory(percent: $0.availableMemoryPercent, threshold: settings.memoryLowPercent, violations: violations)
                } ?? .normal
            )
            FigureTile(
                title: L10n.tr("CPU gesamt"), value: latest.flatMap(\.systemCPUPercent).map(percent), symbol: "cpu",
                level: latest?.systemCPUPercent.map {
                    FigureLevel.systemCPU(percent: $0, threshold: settings.systemCPUPercent, violations: violations)
                } ?? .normal
            )
            powerTile(latest)
            FigureTile(
                title: L10n.tr("Alarme im Zeitraum"), value: "\(history.alerts.count)", symbol: "bell",
                level: FigureLevel.alerts(history.alerts)
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Mit Telemetrie die gemessene Leistung des ganzen Macs samt Aufteilung, sonst die geschaetzte Energie der Apps.
    @ViewBuilder
    private func powerTile(_ latest: TrendPoint?) -> some View {
        if let power = PowerTileValue.make(live: livePower, storedWatts: latest?.systemPowerWatts, storedParts: latest?.componentPower) {
            FigureTile(
                title: power.isLive ? L10n.tr("Leistung Mac · live") : L10n.tr("Leistung Mac"),
                value: StatusPresentation.energyText(power.watts), symbol: "bolt", level: .normal,
                details: powerDetails(power)
            )
            .help(L10n.tr("Gemessen am Mac selbst: Chip, RAM, SSD, interner Bildschirm und Anschlüsse. Externe Bildschirme und Geräte mit eigenem Netzteil zählen nicht mit. Im Vordergrund jede Sekunde neu, gemittelt über 5 s; CPU, GPU und RAM sind Schätzwerte von macOS. Davon die Apps (geschätzt): %@", StatusPresentation.energyText(latest?.energyWatts ?? 0)))
        } else {
            FigureTile(
                title: L10n.tr("Energie der Apps"), value: latest.map { StatusPresentation.energyText($0.energyWatts) },
                symbol: "bolt", level: .normal
            )
            .help(L10n.tr("Summe der vom System geschätzten Energie der erfassten Apps (CPU). Display, Grafik und das restliche System fehlen; der Mac braucht insgesamt deutlich mehr."))
        }
    }

    /// Aufteilung, dann der Hinweis, was nicht gemessen wird, und Netzteil bzw. Laden.
    private func powerDetails(_ power: PowerTileValue) -> [String] {
        var lines = [power.breakdownText()]
        var note = L10n.tr("ohne externe Bildschirme")
        if let source = PowerSourceInfo.current() {
            if let charging = source.chargingWatts {
                note += " · " + L10n.tr("Akku lädt mit %@", StatusPresentation.energyText(charging))
            } else if let adapter = source.adapterWatts {
                note += " · " + L10n.tr("Netzteil %d W", adapter)
            }
        }
        lines.append(note)
        return lines
    }

    private func percent(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(0)).locale(L10n.locale))) %"
    }
}

/// Eine grosse Zahl mit Beschriftung; orange, wenn der Wert jenseits der Schwelle liegt.
private struct FigureTile: View {
    let title: String
    let value: String?
    let symbol: String
    let level: FigureLevel
    /// Kleine Zusatzzeilen unter dem Titel, z. B. die Aufteilung der Leistung.
    var details: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
            ForEach(details, id: \.self) { line in
                Text(line).font(.caption2).foregroundStyle(.secondary).monospacedDigit().fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            // Wert rechts unten, gross und nach Zustand gefaerbt; Orange und Rot tragen zusaetzlich ein Symbol,
            // damit die Farbe nicht die einzige Information ist (HIG).
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Spacer(minLength: 0)
                if let alertSymbol = level.symbolName {
                    Image(systemName: alertSymbol).font(.title3).foregroundStyle(level.color)
                }
                Text(value ?? "–")
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(level.color)
                    .contentTransition(.numericText())
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
        .accessibilityValue(level.accessibilityText)
    }
}

private extension FigureLevel {
    var color: Color {
        switch self {
        case .normal: .secondary
        case .warning: .orange
        case .critical: .red
        }
    }

    var symbolName: String? {
        switch self {
        case .normal: nil
        case .warning: "exclamationmark.triangle.fill"
        case .critical: "exclamationmark.octagon.fill"
        }
    }

    var accessibilityText: String {
        switch self {
        case .normal: L10n.tr("normal")
        case .warning: L10n.tr("über der Schwelle")
        case .critical: L10n.tr("Alarm")
        }
    }
}
