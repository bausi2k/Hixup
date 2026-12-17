import Foundation

public enum DiagnosisCause: String, Sendable, CaseIterable {
    case appReport, memory, cpu, energy, thermal, network, vpn, radio, hixup, none, noData
}

public enum DiagnosisConfidence: Int, Comparable, Sendable {
    case low = 0
    case medium
    case high

    public static func < (lhs: DiagnosisConfidence, rhs: DiagnosisConfidence) -> Bool { lhs.rawValue < rhs.rawValue }

    public func name(language: AppLanguage? = nil) -> String {
        switch self {
        case .low: L10n.translate("Niedrig", language: language)
        case .medium: L10n.translate("Mittel", language: language)
        case .high: L10n.translate("Hoch", language: language)
        }
    }
}

public struct DiagnosisFinding: Equatable, Sendable {
    public let cause: DiagnosisCause
    public let confidence: DiagnosisConfidence
    public let title: String
    public let evidence: String
}

/// Regelbasierte Einschaetzung, was zum Zeitpunkt eines Markers Probleme gemacht haben koennte.
/// Eine Heuristik auf den erfassten Messwerten, keine Gewissheit.
public struct MarkerDiagnosis: Sendable {
    private let language: AppLanguage?
    private let window: TimeInterval

    public init(language: AppLanguage? = nil, window: TimeInterval = 300) {
        self.language = language
        self.window = window
    }

    /// - Parameter vpnBaselineMs: uebliche Tunnel-Latenz aus frueheren Markern (`VPNBaseline`).
    public func findings(
        marker: Marker, snapshots: [Snapshot], settings: AgentSettings, vpnBaselineMs: Double? = nil
    ) -> [DiagnosisFinding] {
        let metrics = MarkerMetrics.compute(marker: marker, snapshots: snapshots)
        let offenders = StatusEvaluator(
            rules: [], offenderWindow: 2 * window + 1, staleAfter: .infinity, maxOffenders: 8
        ).evaluate(snapshots: snapshots, now: snapshots.map(\.timestamp).max() ?? marker.timestamp).offenders

        var findings = [
            memoryFinding(marker.detail, windowPressure: snapshots.compactMap(\.memoryPressure).max { $0.numeric < $1.numeric }, metrics: metrics, snapshots: snapshots),
            cpuFinding(metrics: metrics, offenders: offenders, snapshots: snapshots, settings: settings),
            energyFinding(offenders: offenders, settings: settings),
            thermalFinding(marker.detail),
            networkFinding(marker.detail),
            vpnFinding(marker.detail, baselineMs: vpnBaselineMs),
            radioFinding(marker.detail),
            appReportFinding(marker.detail),
            hixupFinding(offenders)
        ].compactMap { $0 }

        if findings.isEmpty {
            let hasData = marker.detail != nil || !snapshots.isEmpty
            findings = [DiagnosisFinding(
                cause: hasData ? .none : .noData, confidence: .low,
                title: t(hasData ? "Keine Ursache in den Messwerten sichtbar" : "Zu wenig Daten"),
                evidence: t(hasData
                    ? "Alle erfassten Werte sind unauffällig. Mögliche Ursachen außerhalb der Messung: Festplatte, GPU oder die Anwendung selbst."
                    : "Für diesen Marker liegen keine Messpunkte und keine Tiefenmessung vor.")
            )]
        }
        let order = DiagnosisCause.allCases
        return findings.sorted {
            $0.confidence != $1.confidence
                ? $0.confidence > $1.confidence
                : (order.firstIndex(of: $0.cause) ?? 0) < (order.firstIndex(of: $1.cause) ?? 0)
        }
    }

    // MARK: - Regeln

    /// Speicher ist erst ein Befund, wenn das System spuerbar auslagert: Druck "Warnung"/"kritisch" oder
    /// anhaltende Pageins bei wachsendem Swap. Wenig freier Speicher allein ist auf macOS normal (Cache).
    private func memoryFinding(
        _ detail: SystemDetail?, windowPressure: MemoryPressureLevel?, metrics: MarkerMetrics, snapshots: [Snapshot]
    ) -> DiagnosisFinding? {
        let pressure = [detail?.memoryPressure, windowPressure].compactMap { $0 }.max { $0.numeric < $1.numeric } ?? .normal
        let swapGrowing = (metrics.swapGrowthBytes ?? 0) >= Self.swapGrowthBytes

        var confidence: DiagnosisConfidence?
        switch pressure {
        case .critical: confidence = .high
        case .warning: confidence = metrics.sustainedPaging ? .high : .medium
        case .normal: confidence = metrics.sustainedPaging && swapGrowing ? .medium : nil
        }
        guard let confidence else { return nil }

        var parts = [t("Speicherdruck: %@", pressure.name(language: language))]
        if let peak = metrics.pageins.peak, peak > 0 { parts.append(t("Pageins bis %@/s", num(peak))) }
        if let growth = metrics.swapGrowthBytes, growth > 0 { parts.append(t("Swap +%@ im Fenster", bytes(UInt64(growth)))) }
        if let detail { parts.append(t("Swap %@ von %@", bytes(detail.swapUsedBytes), bytes(detail.swapTotalBytes))) }
        if let top = Self.largestConsumer(detail: detail, snapshots: snapshots) {
            parts.append(t("größter Footprint: %@ %@", top.name, bytes(top.bytes)))
            if top.isVirtualMachine { parts.append(t("Empfehlung: RAM-Einstellung der VM prüfen")) }
        }
        return DiagnosisFinding(cause: .memory, confidence: confidence, title: t("Speicherknappheit"), evidence: parts.joined(separator: "; "))
    }

    /// Mindestzuwachs des Swaps im Fenster, ab dem Auslagern als echt gilt.
    static let swapGrowthBytes: Int64 = 64 * 1_048_576

    /// Groesster Verbraucher: aus der Tiefenmessung (alle Benutzer), sonst aus dem letzten Messpunkt.
    static func largestConsumer(detail: SystemDetail?, snapshots: [Snapshot]) -> MemoryConsumer? {
        if let first = detail?.topMemory?.first { return first }
        let latest = snapshots.max { $0.timestamp < $1.timestamp }
        return latest?.processes.max { $0.memoryBytes < $1.memoryBytes }
            .map { MemoryConsumer(name: $0.name, bytes: $0.memoryBytes) }
    }

    private func cpuFinding(
        metrics: MarkerMetrics, offenders: [Offender], snapshots: [Snapshot], settings: AgentSettings
    ) -> DiagnosisFinding? {
        let system = metrics.cpuTotal.peak
        let top = offenders.filter { !StatusEvaluator.isOwnProcess(name: $0.name) }.max { $0.cpuPercent < $1.cpuPercent }
        let heavyProcess = top.map { $0.cpuPercent >= settings.processCPUPercent } ?? false
        let busyApp = AppLoadAnalysis.sustained(snapshots).first

        let confidence: DiagnosisConfidence
        if let system, system >= settings.systemCPUPercent { confidence = .high }
        else if heavyProcess || busyApp != nil || (system ?? 0) >= 75 { confidence = .medium }
        else { return nil }

        var parts: [String] = []
        if let system { parts.append(t("Gesamt-CPU bis %@ %%", num(system))) }
        if let top, top.cpuPercent >= 50 || heavyProcess, top.name != busyApp?.name {
            parts.append(t("Hauptverbraucher: %@ (Ø CPU %@ %%)", top.name, num(top.cpuPercent)))
        }
        if let busyApp {
            let name = busyApp.processCount > 1 ? "\(busyApp.name) ×\(busyApp.processCount)" : busyApp.name
            parts.append(t("%@ über %@ %% für mindestens %@ s (bis %@ %%)", name,
                num(AppLoadAnalysis.thresholdPercent), num(Double(AppLoadAnalysis.minimumSamples * 5)), num(busyApp.peakPercent)))
        }
        return DiagnosisFinding(cause: .cpu, confidence: confidence, title: t("Hohe CPU-Last"), evidence: parts.joined(separator: "; "))
    }

    private func energyFinding(offenders: [Offender], settings: AgentSettings) -> DiagnosisFinding? {
        guard let top = offenders.filter({ !StatusEvaluator.isOwnProcess(name: $0.name) }).max(by: { $0.energyWatts < $1.energyWatts }),
              top.energyWatts >= settings.processEnergyWatts else { return nil }
        return DiagnosisFinding(
            cause: .energy, confidence: .medium, title: t("Hoher Energieverbrauch"),
            evidence: t("%@: Ø %@ W (Schwelle %@ W)", top.name, num(top.energyWatts, 1), num(settings.processEnergyWatts, 1))
        )
    }

    private func thermalFinding(_ detail: SystemDetail?) -> DiagnosisFinding? {
        guard let thermal = detail?.thermal, thermal != .nominal else { return nil }
        let high = thermal == .serious || thermal == .critical
        return DiagnosisFinding(
            cause: .thermal, confidence: high ? .high : .low,
            title: t(high ? "Thermische Drosselung möglich" : "Thermik erhöht"),
            evidence: t("Thermischer Zustand: %@", thermal.name(language: language))
        )
    }

    /// Bewertet das lokale Netz (Router von WLAN/Ethernet) und das Internet. Die Strecke durch einen
    /// VPN-Tunnel zaehlt hier nicht; sie hat einen eigenen Befund.
    private func networkFinding(_ detail: SystemDetail?) -> DiagnosisFinding? {
        guard let network = detail?.network else { return nil }
        var parts: [String] = []
        var confidence: DiagnosisConfidence?
        func raise(_ level: DiagnosisConfidence) { confidence = max(confidence ?? .low, level) }

        if let internet = network.internet {
            if internet.packetLossPercent >= 5 { parts.append(t("Paketverlust Internet %@ %%", num(internet.packetLossPercent, 1))); raise(.high) }
            else if let average = internet.averageMs, average >= 150 { parts.append(t("Internet-Latenz %@ ms", num(average))); raise(.medium) }
        }
        if let local = network.effectiveLocalGateway {
            if local.packetLossPercent >= 5 { parts.append(t("Paketverlust lokales Gateway %@ %%", num(local.packetLossPercent, 1))); raise(.high) }
            else if local.packetLossPercent > 1 { parts.append(t("Paketverlust lokales Gateway %@ %%", num(local.packetLossPercent, 1))); raise(.medium) }
            else if let average = local.averageMs, average > 20 { parts.append(t("lokales Gateway %@ ms", num(average))); raise(.medium) }
        }
        guard let confidence else { return nil }
        if network.kind == .vpn { parts.append(t("VPN aktiv")) }
        if network.hotspot == true { parts.append(t("iPhone-Hotspot")) }
        return DiagnosisFinding(cause: .network, confidence: confidence, title: t("Netzwerkprobleme"), evidence: parts.joined(separator: "; "))
    }

    /// Tunnel-Verlust ab 5 % ist Mittel; doppelte uebliche Laufzeit ist Niedrig. Ohne Vergleichswert
    /// zaehlt die Laufzeit nicht, weil der Weg zum Firmen-Server immer laenger ist.
    private func vpnFinding(_ detail: SystemDetail?, baselineMs: Double?) -> DiagnosisFinding? {
        guard let tunnel = detail?.network.tunnelGateway else { return nil }
        if tunnel.packetLossPercent >= 5 {
            return DiagnosisFinding(
                cause: .vpn, confidence: .medium, title: t("VPN-Strecke"),
                evidence: t("Paketverlust im Tunnel %@ %%", num(tunnel.packetLossPercent, 1))
            )
        }
        guard let average = tunnel.averageMs, let baselineMs, average >= 2 * baselineMs else { return nil }
        return DiagnosisFinding(
            cause: .vpn, confidence: .low, title: t("VPN-Strecke"),
            evidence: t("Tunnel %@ ms, üblich %@ ms", num(average), num(baselineMs))
        )
    }

    /// Bluetooth-Eingabegeraete und WLAN teilen sich das 2,4-GHz-Band; ein iPhone-Hotspot nutzt zusaetzlich
    /// Bluetooth. Ab zwei Eingabegeraeten Mittel, mit Headset im Telefonie-Modus Hoch.
    private func radioFinding(_ detail: SystemDetail?) -> DiagnosisFinding? {
        guard let detail, let bluetooth = detail.bluetooth, bluetooth.inputDevices >= 2 else { return nil }
        let network = detail.network
        let twoPointFour = network.wifi?.band == .ghz2_4
        let hotspot = network.hotspot == true
        guard twoPointFour || hotspot else { return nil }

        var parts: [String] = []
        if twoPointFour { parts.append(t("WLAN im 2,4-GHz-Band")) }
        if hotspot { parts.append(t("iPhone-Hotspot")) }
        parts.append(t("%d Bluetooth-Eingabegeräte", bluetooth.inputDevices))
        if bluetooth.headsetTelephony { parts.append(t("Headset im Telefonie-Modus")) }
        parts.append(t("Empfehlung: 5-GHz-Netz, Kabel oder Hotspot per USB; Headset über eigenen Dongle"))
        return DiagnosisFinding(
            cause: .radio, confidence: bluetooth.headsetTelephony ? .high : .medium,
            title: t("Bluetooth/WLAN-Konflikt"), evidence: parts.joined(separator: "; ")
        )
    }

    /// Ein Haenger-, Stocken-, Absturz- oder Jetsam-Bericht im Fenster zeigt direkt auf eine App.
    private func appReportFinding(_ detail: SystemDetail?) -> DiagnosisFinding? {
        let reports = (detail?.diagnosticReports ?? []).filter(\.kind.isUserVisible)
        guard !reports.isEmpty else { return nil }
        let text = reports.prefix(3).map { "\($0.app) (\($0.kind.name(language: language)))" }.joined(separator: ", ")
        return DiagnosisFinding(
            cause: .appReport, confidence: .medium, title: t("Diagnosebericht von macOS"),
            evidence: t("Im Fenster: %@", text)
        )
    }

    private func hixupFinding(_ offenders: [Offender]) -> DiagnosisFinding? {
        guard let own = offenders.first(where: { StatusEvaluator.isOwnProcess(name: $0.name) && !$0.reasons.isEmpty }) else { return nil }
        return DiagnosisFinding(
            cause: .hixup, confidence: .low, title: t("Hixup selbst verbraucht viel"),
            evidence: t("%@: Ø CPU %@ %%", own.name, num(own.cpuPercent))
        )
    }

    // MARK: - Texte

    private func t(_ key: String, _ args: CVarArg...) -> String { L10n.translate(key, language: language, args: args) }

    private func num(_ value: Double, _ fraction: Int = 0) -> String {
        let rounded = value.rounded() == value && fraction == 1 ? 0 : fraction
        return value.formatted(.number.precision(.fractionLength(rounded)).grouping(.never).locale(locale))
    }

    private func bytes(_ value: UInt64) -> String {
        let megabytes = Double(value) / 1_048_576
        return megabytes < 1_024 ? num(megabytes) + " MB" : num(megabytes / 1_024, 1) + " GB"
    }

    private var locale: Locale { Locale(identifier: L10n.resolved(language) == .de ? "de_AT" : "en_GB") }
}
