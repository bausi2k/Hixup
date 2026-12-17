import HixupCore
import Observation

/// Live-Leistung fuer die Kachel: misst im Takt von `pace`, solange `run(pace:)` laeuft. Die View startet es nur bei
/// aktiver App und sichtbarem Dashboard; im Hintergrund misst allein der Dienst.
@MainActor
@Observable
final class LivePowerModel {
    private(set) var reading: LivePowerReading?

    func run(pace: PowerUpdatePace) async {
        // Neues Tempo, neues Fenster: der Sampler startet mit leerem Mittel.
        let sampler = LivePowerSampler(pace: pace)
        while !Task.isCancelled {
            reading = await Task.detached { sampler.sample(at: .now) }.value
            try? await Task.sleep(for: .seconds(pace.interval))
        }
        reading = nil
    }
}
