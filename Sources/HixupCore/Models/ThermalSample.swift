import Foundation

/// Temperatur zu einem Messzeitpunkt: heissester CPU- und GPU-Sensor plus die thermische Stufe von macOS.
public struct ThermalSample: Codable, Equatable, Sendable {
    /// Heissester CPU-Kern in °C; `nil` ohne lesbare Sensoren.
    public let cpuCelsius: Double?
    /// Heissester GPU-Sensor in °C; `nil` ohne lesbare Sensoren.
    public let gpuCelsius: Double?
    public let level: ThermalLevel

    public init(cpuCelsius: Double?, gpuCelsius: Double?, level: ThermalLevel) {
        self.cpuCelsius = cpuCelsius
        self.gpuCelsius = gpuCelsius
        self.level = level
    }
}
