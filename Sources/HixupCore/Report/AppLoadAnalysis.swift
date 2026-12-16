import Foundation

/// Anhaltende CPU-Last einer App inklusive ihrer Helfer.
public struct AppLoad: Equatable, Sendable {
    public let name: String
    /// Hoechste Zahl gleichzeitiger Prozesse der App im Fenster.
    public let processCount: Int
    /// Hoechste summierte CPU-Last (100 % = ein Kern).
    public let peakPercent: Double
}

/// Findet Apps, deren Prozesse zusammen ueber laengere Zeit viel CPU brauchen. Liegt unter der
/// Alarm-Schwelle und wirkt nur in der Marker-Diagnose.
public enum AppLoadAnalysis {
    public static let thresholdPercent = 80.0
    /// Aufeinanderfolgende Messpunkte ueber der Schwelle; bei 5-s-Takt 15 s, weil jede Rate die vorigen 5 s abdeckt.
    public static let minimumSamples = 3

    public static func sustained(_ snapshots: [Snapshot]) -> [AppLoad] {
        var runs: [String: (length: Int, load: AppLoad)] = [:]
        var sustainedApps: [String: AppLoad] = [:]
        for snapshot in snapshots.sorted(by: { $0.timestamp < $1.timestamp }) {
            let byApp = Dictionary(grouping: snapshot.processes.filter { !StatusEvaluator.isOwnProcess(name: $0.name) }, by: \.appKey)
            var next: [String: (length: Int, load: AppLoad)] = [:]
            for (app, processes) in byApp {
                let total = processes.reduce(0) { $0 + $1.cpuPercent }
                guard total >= thresholdPercent else { continue }
                let previous = runs[app]
                let load = AppLoad(
                    name: app,
                    processCount: max(previous?.load.processCount ?? 0, processes.count),
                    peakPercent: max(previous?.load.peakPercent ?? 0, total)
                )
                next[app] = ((previous?.length ?? 0) + 1, load)
                if next[app]!.length >= minimumSamples {
                    let earlier = sustainedApps[app]
                    sustainedApps[app] = AppLoad(
                        name: app,
                        processCount: max(earlier?.processCount ?? 0, load.processCount),
                        peakPercent: max(earlier?.peakPercent ?? 0, load.peakPercent)
                    )
                }
            }
            runs = next
        }
        return sustainedApps.values.sorted { $0.peakPercent != $1.peakPercent ? $0.peakPercent > $1.peakPercent : $0.name < $1.name }
    }
}
