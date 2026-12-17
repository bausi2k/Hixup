import HixupCore
import Observation

/// Live-Leistung fuer die Kachel: misst jede Sekunde, solange `run()` laeuft. Die View startet es nur bei
/// aktiver App und sichtbarem Dashboard; im Hintergrund misst allein der Dienst.
@MainActor
@Observable
final class LivePowerModel {
    private(set) var reading: LivePowerReading?
    private let sampler = LivePowerSampler()

    func run() async {
        while !Task.isCancelled {
            let sampler = sampler
            reading = await Task.detached { sampler.sample(at: .now) }.value
            try? await Task.sleep(for: .seconds(LivePowerSampler.interval))
        }
        reading = nil
    }
}
