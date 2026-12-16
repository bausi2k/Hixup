/// Aufbereitete Speichermesswerte eines Zeitpunkts.
public struct MemorySample: Codable, Equatable, Sendable {
    public let totalBytes: UInt64
    public let usedBytes: UInt64
    public let compressedBytes: UInt64
    /// Anteil des Speichers, der ohne Verdraengung sofort verfuegbar ist (0...100).
    public let availablePercent: Double

    public init(totalBytes: UInt64, usedBytes: UInt64, compressedBytes: UInt64, availablePercent: Double) {
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.compressedBytes = compressedBytes
        self.availablePercent = availablePercent
    }
}

/// Ein- und Auslagerung von Speicherseiten pro Sekunde.
public struct PagingSample: Codable, Equatable, Sendable {
    public let pageinsPerSecond: Double
    public let pageoutsPerSecond: Double

    public init(pageinsPerSecond: Double, pageoutsPerSecond: Double) {
        self.pageinsPerSecond = pageinsPerSecond
        self.pageoutsPerSecond = pageoutsPerSecond
    }
}

/// Ein Prozess mit seinem Speicher-Footprint, etwa aus der Top-Liste von `top`.
public struct MemoryConsumer: Codable, Equatable, Sendable {
    public let name: String
    public let bytes: UInt64

    public init(name: String, bytes: UInt64) {
        self.name = name
        self.bytes = bytes
    }

    /// Prozesse virtueller Maschinen (VMware, Apple Virtualization, Parallels, QEMU/UTM).
    public var isVirtualMachine: Bool {
        let lowered = name.lowercased()
        return ["vmware-vmx", "virtualmachine", "prl_vm_app", "qemu"].contains { lowered.contains($0) }
    }
}

/// Aufbereitete Prozesswerte eines Zeitpunkts.
public struct ProcessSample: Codable, Equatable, Sendable {
    public let pid: Int32
    public let name: String
    public let residentBytes: UInt64
    /// Prozent eines Kerns; Mehrkernlast kann ueber 100 liegen.
    public let cpuPercent: Double
    /// Vom System geschaetzte Leistungsaufnahme in Watt ("Energie-Einfluss"), kein Messgeraet.
    public let energyWatts: Double
    /// Aufweck-Ereignisse pro Sekunde (Idle-Wakeups + Interrupts).
    public let wakeupsPerSecond: Double
    /// Speicher-Footprint inkl. komprimierter Seiten; `nil` ohne Zugriff (fremde Prozesse) und in alten Snapshots.
    public let footprintBytes: UInt64?

    /// App, zu der der Prozess gehoert (aeusserste `.app` im Pfad); `nil` ausserhalb eines Bundles und in alten Snapshots.
    public let appName: String?

    /// Schluessel zum Zusammenfassen von Helfern: App-Name, sonst Prozessname.
    public var appKey: String { appName ?? name }

    /// Footprint, ersatzweise der residente Speicher.
    public var memoryBytes: UInt64 { footprintBytes ?? residentBytes }

    public init(
        pid: Int32, name: String, residentBytes: UInt64, cpuPercent: Double,
        energyWatts: Double = 0, wakeupsPerSecond: Double = 0, footprintBytes: UInt64? = nil, appName: String? = nil
    ) {
        self.appName = appName
        self.footprintBytes = footprintBytes
        self.pid = pid
        self.name = name
        self.residentBytes = residentBytes
        self.cpuPercent = cpuPercent
        self.energyWatts = energyWatts
        self.wakeupsPerSecond = wakeupsPerSecond
    }

    /// Aeltere gespeicherte Snapshots kennen Energie und Wakeups nicht; sie gelten als 0.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pid = try container.decode(Int32.self, forKey: .pid)
        name = try container.decode(String.self, forKey: .name)
        residentBytes = try container.decode(UInt64.self, forKey: .residentBytes)
        cpuPercent = try container.decode(Double.self, forKey: .cpuPercent)
        energyWatts = try container.decodeIfPresent(Double.self, forKey: .energyWatts) ?? 0
        wakeupsPerSecond = try container.decodeIfPresent(Double.self, forKey: .wakeupsPerSecond) ?? 0
        footprintBytes = try container.decodeIfPresent(UInt64.self, forKey: .footprintBytes)
        appName = try container.decodeIfPresent(String.self, forKey: .appName)
    }
}
