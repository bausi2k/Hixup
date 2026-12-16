import Foundation

/// Ein Messwert im Umfeld eines Markers: Mittel davor, Wert beim Marker, Spitze im Fenster.
public struct MarkerMetric: Equatable, Sendable {
    public let before: Double?
    public let atMarker: Double?
    public let peak: Double?
}

public struct MarkerMetrics: Equatable, Sendable {
    public let freeMemory: MarkerMetric
    public let cpuTotal: MarkerMetric
    public let energy: MarkerMetric
    public let pageins: MarkerMetric
    /// Swap-Zuwachs im Fenster (hoechster minus erster Wert); `nil` ohne Swap-Messung.
    public let swapGrowthBytes: Int64?
    /// Pageins lagen in mindestens zwei aufeinanderfolgenden Messpunkten ueber der Schwelle
    /// (bei 5-s-Takt ca. 10 s, weil jede Rate die vorigen 5 s abdeckt).
    public let sustainedPaging: Bool

    /// Pageins pro Sekunde, ab denen Auslagern spuerbar wird.
    public static let heavyPageinsPerSecond = 1_000.0

    /// - Parameter snapshots: Messpunkte im Fenster um den Marker. "Spitze" ist beim Speicher das Minimum.
    public static func compute(marker: Marker, snapshots: [Snapshot]) -> MarkerMetrics {
        let before = snapshots.filter { $0.timestamp < marker.timestamp }
        let atMarker = snapshots.min {
            abs($0.timestamp.timeIntervalSince(marker.timestamp)) < abs($1.timestamp.timeIntervalSince(marker.timestamp))
        }
        func metric(_ value: (Snapshot) -> Double?, peak: ([Double]) -> Double?) -> MarkerMetric {
            let past = before.compactMap(value)
            return MarkerMetric(
                before: past.isEmpty ? nil : past.reduce(0, +) / Double(past.count),
                atMarker: atMarker.flatMap(value),
                peak: peak(snapshots.compactMap(value))
            )
        }
        return MarkerMetrics(
            freeMemory: metric({ $0.memory.availablePercent }, peak: { $0.min() }),
            cpuTotal: metric({ $0.systemCPUPercent }, peak: { $0.max() }),
            energy: metric({ $0.processes.reduce(0) { $0 + $1.energyWatts } }, peak: { $0.max() }),
            pageins: metric({ $0.paging?.pageinsPerSecond }, peak: { $0.max() }),
            swapGrowthBytes: swapGrowth(snapshots),
            sustainedPaging: sustainedPaging(snapshots)
        )
    }

    private static func swapGrowth(_ snapshots: [Snapshot]) -> Int64? {
        let swap = snapshots.sorted { $0.timestamp < $1.timestamp }.compactMap(\.swapUsedBytes)
        guard let first = swap.first, let highest = swap.max() else { return nil }
        return Int64(highest) - Int64(first)
    }

    private static func sustainedPaging(_ snapshots: [Snapshot]) -> Bool {
        let heavy = snapshots.sorted { $0.timestamp < $1.timestamp }
            .map { ($0.paging?.pageinsPerSecond ?? 0) > heavyPageinsPerSecond }
        return zip(heavy, heavy.dropFirst()).contains { $0 && $1 }
    }
}
