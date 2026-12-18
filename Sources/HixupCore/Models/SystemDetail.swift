import Foundation

public enum MemoryPressureLevel: String, Codable, Sendable {
    case normal
    case warning
    case critical

    /// Numerische Stufe fuer Regeln: 0 normal, 1 Warnung, 2 kritisch.
    public var numeric: Double {
        switch self {
        case .normal: 0
        case .warning: 1
        case .critical: 2
        }
    }

    public init(numeric: Double) {
        switch numeric {
        case 2...: self = .critical
        case 1...: self = .warning
        default: self = .normal
        }
    }

    /// Werte von `kern.memorystatus_vm_pressure_level`: 1 normal, 2 Warnung, 4 kritisch.
    init(kernelLevel: Int32) {
        switch kernelLevel {
        case 2: self = .warning
        case 4: self = .critical
        default: self = .normal
        }
    }
}

public enum ThermalLevel: String, Codable, Sendable, CaseIterable, Comparable {
    case nominal
    case fair
    case serious
    case critical

    public init(_ state: ProcessInfo.ThermalState) {
        switch state {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .nominal
        }
    }

    /// Stufe als Zahl 0...3, fuer die Datenbankspalte.
    public var numeric: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }

    public init?(numeric: Int) {
        guard Self.allCases.indices.contains(numeric) else { return nil }
        self = Self.allCases[numeric]
    }

    /// Ab "erhoeht" drosselt macOS bereits die Leistung.
    public var isElevated: Bool { self != .nominal }

    public static func < (lhs: ThermalLevel, rhs: ThermalLevel) -> Bool { lhs.numeric < rhs.numeric }
}

public enum NetworkKind: String, Codable, Sendable {
    case wifi
    case ethernet
    case vpn
    case other
    case none

    /// Schliesst aus dem Schnittstellennamen auf die Art; `wifiInterface` ist der Name der WLAN-Schnittstelle.
    static func classify(interface: String?, wifiInterface: String?) -> NetworkKind {
        guard let interface else { return .none }
        if ["utun", "ipsec", "ppp", "tun", "tap"].contains(where: interface.hasPrefix) { return .vpn }
        if interface == wifiInterface { return .wifi }
        return interface.hasPrefix("en") ? .ethernet : .other
    }
}

/// Ergebnis einer kurzen Ping-Messung.
public struct LatencyProbe: Codable, Equatable, Sendable {
    public let host: String
    /// `nil`, wenn alle Pakete verloren gingen.
    public let averageMs: Double?
    public let maxMs: Double?
    public let packetLossPercent: Double

    public init(host: String, averageMs: Double?, maxMs: Double?, packetLossPercent: Double) {
        self.host = host
        self.averageMs = averageMs
        self.maxMs = maxMs
        self.packetLossPercent = packetLossPercent
    }

    /// Liest die Zusammenfassung der `ping`-Ausgabe; unlesbare Ausgabe zaehlt als Totalverlust.
    static func parse(pingOutput: String, host: String) -> LatencyProbe {
        let loss = pingOutput.firstMatch(of: /([0-9.]+)% packet loss/).flatMap { Double($0.1) } ?? 100
        let times = pingOutput.firstMatch(of: /= ([0-9.]+)\/([0-9.]+)\/([0-9.]+)\/([0-9.]+) ms/)
        return LatencyProbe(
            host: host,
            averageMs: times.flatMap { Double($0.2) },
            maxMs: times.flatMap { Double($0.3) },
            packetLossPercent: loss
        )
    }
}

/// WLAN-Band aus der Kanalnummer.
public enum WiFiBand: String, Codable, Sendable {
    case ghz2_4 = "2.4"
    case ghz5 = "5"
    case ghz6 = "6"

    /// Kanaele 1–14 liegen im 2,4-GHz-Band, hoehere im 5-GHz-Band; 6 GHz liefert CoreWLAN als eigenes Band.
    public init(channel: Int) {
        self = channel <= 14 ? .ghz2_4 : .ghz5
    }
}

/// Funkwerte der WLAN-Verbindung, ohne SSID und BSSID.
public struct WiFiDetail: Codable, Equatable, Sendable {
    public let band: WiFiBand
    public let channel: Int
    public let rssi: Int
    public let noise: Int
    public let transmitRateMbps: Double

    public init(band: WiFiBand, channel: Int, rssi: Int, noise: Int, transmitRateMbps: Double) {
        self.band = band
        self.channel = channel
        self.rssi = rssi
        self.noise = noise
        self.transmitRateMbps = transmitRateMbps
    }
}

public struct NetworkDetail: Codable, Equatable, Sendable {
    public let interface: String?
    public let kind: NetworkKind
    /// Router der primaeren Route; bei VPN das Gateway hinter dem Tunnel.
    public let gateway: LatencyProbe?
    public let internet: LatencyProbe?
    /// Physische Schnittstelle unter einem VPN (z. B. en0); `nil` in alten Markern.
    public let physicalInterface: String?
    /// Router der physischen Schnittstelle (WLAN/Ethernet); `nil` in alten Markern.
    public let localGateway: LatencyProbe?
    /// Verbunden ueber einen iPhone-Hotspot; `nil` in alten Markern.
    public let hotspot: Bool?
    public let wifi: WiFiDetail?

    public init(
        interface: String?, kind: NetworkKind, gateway: LatencyProbe?, internet: LatencyProbe?,
        physicalInterface: String? = nil, localGateway: LatencyProbe? = nil, hotspot: Bool? = nil, wifi: WiFiDetail? = nil
    ) {
        self.interface = interface
        self.kind = kind
        self.gateway = gateway
        self.internet = internet
        self.physicalInterface = physicalInterface
        self.localGateway = localGateway
        self.hotspot = hotspot
        self.wifi = wifi
    }

    /// Gateway, das ueber das lokale Netz entscheidet: ohne VPN der Router, mit VPN der Router der physischen Schnittstelle.
    public var effectiveLocalGateway: LatencyProbe? {
        localGateway ?? (kind == .vpn ? nil : gateway)
    }

    /// Gateway hinter dem VPN-Tunnel; `nil` ohne VPN.
    public var tunnelGateway: LatencyProbe? { kind == .vpn ? gateway : nil }
}

/// Reine Regeln zur Einordnung von Netzwerkdaten.
public enum NetworkClassifier {
    /// iPhone-Hotspots vergeben Adressen aus 172.20.10.0/28.
    public static func isIPhoneHotspot(router: String?) -> Bool {
        guard let parts = router?.split(separator: ".").compactMap({ Int($0) }), parts.count == 4 else { return false }
        return parts[0] == 172 && parts[1] == 20 && parts[2] == 10 && (0..<16).contains(parts[3])
    }

    static func isPhysical(_ interface: String) -> Bool { interface.hasPrefix("en") }
}

/// Uebliche Laufzeit durch den VPN-Tunnel aus frueheren Markern.
public enum VPNBaseline {
    public static let lookback: TimeInterval = 7 * 86_400
    public static let minimumMarkers = 3

    /// Mittel der Tunnel-Latenz frueherer VPN-Marker der letzten 7 Tage; `nil` bei weniger als 3 Werten.
    public static func meanTunnelMs(markers: [Marker], before date: Date) -> Double? {
        let values = markers
            .filter { $0.timestamp < date && $0.timestamp >= date.addingTimeInterval(-lookback) }
            .compactMap { $0.detail?.network.tunnelGateway?.averageMs }
        guard values.count >= minimumMarkers else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}

/// Tiefenmessung zum Zeitpunkt eines Markers: Werte, die nicht dauernd erfasst werden.
public struct SystemDetail: Codable, Equatable, Sendable {
    public let memoryPressure: MemoryPressureLevel
    public let swapUsedBytes: UInt64
    public let swapTotalBytes: UInt64
    public let thermal: ThermalLevel
    public let lowPowerMode: Bool
    public let network: NetworkDetail
    /// Top 5 nach Speicher-Footprint ueber alle Benutzer (aus `top`); `nil` in alten Markern.
    public let topMemory: [MemoryConsumer]?
    /// Verbundene Bluetooth-Geraete nach Typ; `nil` in alten Markern.
    public let bluetooth: BluetoothDetail?
    /// Diagnoseberichte von 5 min vor dem Marker bis zum Ende der Messung; `nil` in alten Markern.
    public let diagnosticReports: [DiagnosticReport]?
    /// Dauer und CPU-Zeit der Tiefenmessung selbst; `nil` in alten Markern.
    public let measurementCost: MeasurementCost?

    public init(
        memoryPressure: MemoryPressureLevel, swapUsedBytes: UInt64, swapTotalBytes: UInt64,
        thermal: ThermalLevel, lowPowerMode: Bool, network: NetworkDetail, topMemory: [MemoryConsumer]? = nil,
        bluetooth: BluetoothDetail? = nil, diagnosticReports: [DiagnosticReport]? = nil, measurementCost: MeasurementCost? = nil
    ) {
        self.diagnosticReports = diagnosticReports
        self.measurementCost = measurementCost
        self.bluetooth = bluetooth
        self.topMemory = topMemory
        self.memoryPressure = memoryPressure
        self.swapUsedBytes = swapUsedBytes
        self.swapTotalBytes = swapTotalBytes
        self.thermal = thermal
        self.lowPowerMode = lowPowerMode
        self.network = network
    }
}
