import Foundation

public protocol SystemDetailProviding: Sendable {
    func memoryPressure() -> MemoryPressureLevel
    func swapUsage() -> (used: UInt64, total: UInt64)
    func thermalLevel() -> ThermalLevel
    func lowPowerMode() -> Bool
    func network() async -> NetworkDetail
    func topMemory() async -> [MemoryConsumer]?
    func bluetooth() -> BluetoothDetail?
    func diagnosticReports(marker: Date, collectedAt: Date) -> [DiagnosticReport]?
}

public extension SystemDetailProviding {
    func topMemory() async -> [MemoryConsumer]? { nil }
    func bluetooth() -> BluetoothDetail? { nil }
    func diagnosticReports(marker: Date, collectedAt: Date) -> [DiagnosticReport]? { nil }
}

/// Sammelt die Tiefenmessung fuer einen Marker aus einem austauschbaren Provider.
public struct SystemDetailCollector: Sendable {
    private let provider: any SystemDetailProviding

    public init(provider: any SystemDetailProviding = SystemDetailProvider()) {
        self.provider = provider
    }

    public func collect() async -> SystemDetail {
        let start = Date()
        let cpuBefore = MeasurementCost.processCPUSeconds()
        let swap = provider.swapUsage()
        async let topMemory = provider.topMemory()
        let network = await provider.network()
        let memory = await topMemory
        let bluetooth = provider.bluetooth()
        let end = Date()
        return SystemDetail(
            memoryPressure: provider.memoryPressure(),
            swapUsedBytes: swap.used,
            swapTotalBytes: swap.total,
            thermal: provider.thermalLevel(),
            lowPowerMode: provider.lowPowerMode(),
            network: network,
            topMemory: memory,
            bluetooth: bluetooth,
            diagnosticReports: provider.diagnosticReports(marker: start, collectedAt: end),
            measurementCost: MeasurementCost(
                durationSeconds: end.timeIntervalSince(start),
                cpuSeconds: max(MeasurementCost.processCPUSeconds() - cpuBefore, 0)
            )
        )
    }
}
