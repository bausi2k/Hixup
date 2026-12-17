import Foundation

/// Leistung einzelner Teile des Chips in Watt, aus Apples Energiemodell (IOReport). Schaetzwerte des
/// Systems, anders als die gemessene Gesamtlast; Bildschirm, SSD und Ports stecken im Rest.
public struct ComponentPower: Codable, Equatable, Sendable {
    public let cpuWatts: Double
    public let gpuWatts: Double
    public let neuralEngineWatts: Double
    public let memoryWatts: Double

    public init(cpuWatts: Double, gpuWatts: Double, neuralEngineWatts: Double, memoryWatts: Double) {
        self.cpuWatts = cpuWatts
        self.gpuWatts = gpuWatts
        self.neuralEngineWatts = neuralEngineWatts
        self.memoryWatts = memoryWatts
    }

    public var totalWatts: Double { cpuWatts + gpuWatts + neuralEngineWatts + memoryWatts }

    /// Was die gemessene Gesamtlast ueber die Teile hinaus braucht (Bildschirm, SSD, Funk, Ports).
    public func remainderWatts(systemWatts: Double) -> Double {
        max(systemWatts - totalWatts, 0)
    }
}

/// Ein Energiezaehler aus IOReport, fortlaufend seit dem Start.
public struct EnergyCounter: Equatable, Sendable {
    public let name: String
    public let unit: String
    public let value: Int64

    public init(name: String, unit: String, value: Int64) {
        self.name = name
        self.unit = unit
        self.value = value
    }

    /// Wert in Joule; unbekannte Einheiten ergeben `nil`.
    var joules: Double? {
        switch unit {
        case "J": Double(value)
        case "mJ": Double(value) / 1e3
        case "uJ", "µJ": Double(value) / 1e6
        case "nJ": Double(value) / 1e9
        default: nil
        }
    }
}
