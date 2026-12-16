import Foundation
import Testing
@testable import HixupCore

@Suite struct CrashReportingTests {
    private let dsn = "https://key@o1.ingest.de.sentry.io/2"

    @Test func crashReportsAreOffByDefault() {
        #expect(!AgentSettings.defaults.sendCrashReports)
        #expect(CrashReportingConfiguration.dsn(infoValue: dsn, settings: .defaults) == nil)
    }

    @Test func consentWithDSNEnablesReporting() {
        var settings = AgentSettings.defaults
        settings.sendCrashReports = true
        #expect(CrashReportingConfiguration.dsn(infoValue: " \(dsn) ", settings: settings) == dsn)
    }

    @Test(arguments: [nil, "", "   ", "$(SENTRY_DSN)"])
    func missingDSNKeepsReportingOff(infoValue: String?) {
        var settings = AgentSettings.defaults
        settings.sendCrashReports = true
        #expect(CrashReportingConfiguration.dsn(infoValue: infoValue, settings: settings) == nil)
    }

    @Test func consentSurvivesSavingAndLoading() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        var settings = AgentSettings.defaults
        settings.sendCrashReports = true
        try settings.save(to: url)
        #expect(AgentSettings.load(from: url).sendCrashReports)
    }

    @Test func olderSettingsFilesKeepReportingOff() throws {
        let data = Data(#"{"sampleInterval": 5}"#.utf8)
        #expect(try !JSONDecoder().decode(AgentSettings.self, from: data).sendCrashReports)
    }
}
