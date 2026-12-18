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
    /// Takt der Live-Leistung; bestimmt, wie lange Fuellung und Balken zum neuen Wert gleiten.
    var powerPace: PowerUpdatePace = .calm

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
                .symbolRenderingMode(.palette)
                .foregroundStyle(status.level.color, .pink)
                .frame(width: 64, height: 56, alignment: .leading)
                .accessibilityLabel(StatusPresentation.mood(for: status.level))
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

    /// Eigene Symbole im Asset-Katalog: sitzt still (ok), steht wachsam und spitzt die Ohren (Warnung), galoppiert (kritisch).
    /// Ohne aktive App oder bei "Bewegung reduzieren" steht der Hund still; die Haltung zeigt den Zustand weiter an.
    @ViewBuilder
    private var dog: some View {
        let pose = MascotPose.for(status.level)
        switch pose {
        case .sitting:
            Image(pose.symbolName(tick: 0))
                .opacity(status.level == .unknown ? 0.4 : 1)
        case .alert, .running:
            // Bildwechsel im Takt der Haltung: wachsam spitzt er alle 5 s fuer 1 s die Ohren, kritisch galoppiert er.
            let interval = pose.frameInterval ?? 1
            TimelineView(.animation(minimumInterval: interval, paused: !isAnimated)) { context in
                let tick = isAnimated ? Int(context.date.timeIntervalSinceReferenceDate / interval) : 0
                Image(pose.symbolName(tick: tick))
            }
        }
    }

    // MARK: - Zahlen

    private func figures(_ history: History) -> some View {
        let latest = history.points.last
        let violations = status.status?.violations ?? []
        let systemCPU = history.points.latestValue(\.systemCPUPercent)
        // Gleich hohe Kacheln: die Leistungskachel hat Zusatzzeilen, die anderen wachsen mit.
        return HStack(alignment: .top, spacing: 12) {
            FigureTile(
                title: L10n.tr("Freier Speicher"), value: latest.map { percent($0.availableMemoryPercent) }, symbol: "memorychip",
                fill: FigureFill.percent(latest?.availableMemoryPercent),
                level: latest.map {
                    FigureLevel.freeMemory(percent: $0.availableMemoryPercent, threshold: settings.memoryLowPercent, violations: violations)
                } ?? .normal
            )
            FigureTile(
                title: L10n.tr("CPU gesamt"), value: systemCPU.map(percent), symbol: "cpu", fill: FigureFill.percent(systemCPU),
                level: systemCPU.map {
                    FigureLevel.systemCPU(percent: $0, threshold: settings.systemCPUPercent, violations: violations)
                } ?? .normal
            )
            temperatureTile(history.points.last { $0.thermal != nil }?.thermal)
            powerTile(latest, rangeMaxWatts: history.points.compactMap(\.systemPowerWatts).max())
            FigureTile(
                title: L10n.tr("Alarme im Zeitraum"), value: "\(history.alerts.count)", symbol: "bell",
                level: FigureLevel.alerts(history.alerts)
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Heissester CPU-Kern, darunter GPU und die thermische Stufe von macOS; Ampel nach dieser Stufe.
    private func temperatureTile(_ thermal: ThermalSample?) -> some View {
        var details: [String] = []
        if let gpu = thermal?.gpuCelsius { details.append(L10n.tr("GPU %@", StatusPresentation.temperatureText(gpu))) }
        if let level = thermal?.level { details.append(L10n.tr("Stufe %@", level.name())) }
        return FigureTile(
            title: L10n.tr("Temperatur CPU"), value: thermal?.cpuCelsius.map(StatusPresentation.temperatureText),
            symbol: "thermometer.medium", fill: FigureFill.temperature(thermal?.cpuCelsius),
            level: thermal.map { FigureLevel.thermal($0.level) } ?? .normal, details: details
        )
        .help(L10n.tr("Heißester CPU-Kern und heißester GPU-Sensor laut SMC, dazu die thermische Stufe von macOS. Ab „erhöht“ drosselt macOS die Leistung; die Füllung reicht bis 100 °C."))
    }

    /// Mit Telemetrie die gemessene Leistung des ganzen Macs samt Aufteilung, sonst die geschaetzte Energie der Apps.
    @ViewBuilder
    private func powerTile(_ latest: TrendPoint?, rangeMaxWatts: Double?) -> some View {
        if let power = PowerTileValue.make(
            live: livePower, storedWatts: history?.points.latestValue(\.systemPowerWatts),
            storedParts: history?.points.last { $0.componentPower != nil }?.componentPower
        ) {
            FigureTile(
                title: power.isLive ? L10n.tr("Leistung Mac · live") : L10n.tr("Leistung Mac"),
                value: StatusPresentation.energyText(power.watts), symbol: "bolt",
                fill: FigureFill.power(watts: power.watts, adapterWatts: PowerSourceInfo.current()?.adapterWatts, rangeMaxWatts: rangeMaxWatts),
                level: .normal,
                details: power.breakdownLines(), bar: power.barShares, transition: powerPace.transition
            )
            .help(powerHelp(appsWatts: latest?.energyWatts ?? 0))
        } else {
            FigureTile(
                title: L10n.tr("Energie der Apps"), value: latest.map { StatusPresentation.energyText($0.energyWatts) },
                symbol: "bolt", level: .normal
            )
            .help(L10n.tr("Summe der vom System geschätzten Energie der erfassten Apps (CPU). Display, Grafik und das restliche System fehlen; der Mac braucht insgesamt deutlich mehr."))
        }
    }

    /// Tooltip: was gemessen wird, dazu Netzteil bzw. Laden; haelt die Kachel selbst kompakt.
    private func powerHelp(appsWatts: Double) -> String {
        var source = ""
        if let info = PowerSourceInfo.current() {
            if let charging = info.chargingWatts {
                source = " " + L10n.tr("Akku lädt mit %@", StatusPresentation.energyText(charging)) + "."
            } else if let adapter = info.adapterWatts {
                source = " " + L10n.tr("Netzteil %d W", adapter) + "."
            }
        }
        return L10n.tr("Gemessen am Mac selbst: Chip, RAM, SSD, interner Bildschirm und Anschlüsse. Externe Bildschirme und Geräte mit eigenem Netzteil zählen nicht mit. Im Vordergrund alle %@ s neu, gemittelt über %@ s; CPU, GPU und RAM sind Schätzwerte von macOS. Davon die Apps (geschätzt): %@", seconds(powerPace.interval), seconds(powerPace.window), StatusPresentation.energyText(appsWatts))
            + source + " " + L10n.tr("Balken: CPU violett, GPU türkis, Neural Engine blau, RAM pink, Rest grau.") + " "
            + L10n.tr("Füllung: Anteil am Netzteil, am Akku am Höchstwert im Zeitraum.")
    }

    private func seconds(_ value: TimeInterval) -> String {
        value.formatted(.number.precision(.fractionLength(0)).locale(L10n.locale))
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
    /// Fuellstand 0...1 von links, in der Zustandsfarbe; nil ohne Fuellung.
    var fill: Double? = nil
    let level: FigureLevel
    /// Kurze Zeilen links neben dem Wert, z. B. die Aufteilung der Leistung.
    var details: [String] = []
    /// Optionaler Mini-Balken unter dem Titel.
    var bar: [(part: PowerTileValue.Part, fraction: Double)] = []
    /// Dauer, mit der Fuellung und Balken zum neuen Wert gleiten.
    var transition: TimeInterval = 1.2

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
            if !bar.isEmpty { ShareBar(shares: bar, transition: transition) }
            Spacer(minLength: 4)
            // Wert rechts unten, gross und nach Zustand gefaerbt; Orange und Rot tragen zusaetzlich ein Symbol,
            // damit die Farbe nicht die einzige Information ist (HIG). Details stehen links neben dem Wert; ist das
            // Fenster dafuer zu schmal, ruecken sie ueber den Wert, statt abgeschnitten zu werden.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    detailLines
                    Spacer(minLength: 0)
                    valueLabel
                }
                VStack(alignment: .leading, spacing: 4) {
                    detailLines
                    HStack {
                        Spacer(minLength: 0)
                        valueLabel
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .leading) {
            if let fill {
                // Dezent, damit Wert und Details auf der Fuellung lesbar bleiben.
                GeometryReader { proxy in
                    Rectangle().fill(level.fillColor).frame(width: proxy.size.width * fill)
                }
                .animation(.smooth(duration: transition), value: fill)
            }
        }
        .background(.quaternary.opacity(0.4))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
        .accessibilityValue(level.accessibilityText)
    }

    @ViewBuilder
    private var detailLines: some View {
        if !details.isEmpty {
            VStack(alignment: .leading, spacing: 1) {
                ForEach(details, id: \.self) { line in
                    Text(line).font(.caption2).foregroundStyle(.secondary).monospacedDigit().fixedSize()
                }
            }
        }
    }

    private var valueLabel: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let alertSymbol = level.symbolName {
                Image(systemName: alertSymbol).font(.title3).foregroundStyle(level.color)
            }
            Text(value ?? "–")
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(level.color)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

/// Duenner Balken mit den Anteilen von CPU, GPU, Neural Engine, RAM und Rest.
private struct ShareBar: View {
    let shares: [(part: PowerTileValue.Part, fraction: Double)]
    let transition: TimeInterval

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(Array(shares.enumerated()), id: \.offset) { _, share in
                    Rectangle().fill(color(share.part)).frame(width: proxy.size.width * share.fraction)
                }
            }
        }
        .frame(height: 6)
        .clipShape(Capsule())
        // Live-Werte kommen im Sekundentakt; gleitend statt springend.
        .animation(.smooth(duration: transition), value: shares.map(\.fraction))
        .accessibilityHidden(true)
    }

    private func color(_ part: PowerTileValue.Part) -> Color {
        switch part {
        case .cpu: .purple
        case .gpu: .teal
        case .neuralEngine: .blue
        case .memory: .pink
        case .rest: .gray.opacity(0.35)
        }
    }
}

private extension FigureLevel {
    var fillColor: Color {
        switch self {
        case .normal: .gray.opacity(0.15)
        case .warning: .orange.opacity(0.18)
        case .critical: .red.opacity(0.18)
        }
    }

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
