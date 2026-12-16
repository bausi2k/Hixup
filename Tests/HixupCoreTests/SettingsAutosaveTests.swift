import Foundation
import Testing
@testable import HixupCore

@Suite struct SettingsAutosaveTests {
    private func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("hixup-autosave-\(UUID().uuidString).json")
    }

    @Test func unchangedSettingsAreNotWritten() throws {
        let url = temporaryURL()
        let written = try AgentSettings.defaults.save(to: url, ifChangedFrom: .defaults)
        #expect(!written)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func changedSettingsAreWrittenClamped() throws {
        let url = temporaryURL()
        var changed = AgentSettings.defaults
        changed.retentionDays = 9_999
        let written = try changed.save(to: url, ifChangedFrom: .defaults)
        #expect(written)
        #expect(AgentSettings.load(from: url).retentionDays == 365)
    }
}
