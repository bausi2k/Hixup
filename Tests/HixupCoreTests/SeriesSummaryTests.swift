import Foundation
import Testing
@testable import HixupCore

@Suite struct SeriesSummaryTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func series(_ values: [Double], step: TimeInterval = 60) -> [(Date, Double)] {
        values.enumerated().map { (start.addingTimeInterval(Double($0.offset) * step), $0.element) }
    }

    @Test func emptySeriesHasNoSummary() {
        #expect(SeriesSummary(points: []) == nil)
    }

    @Test func computesMinimumMeanAndMaximum() throws {
        let summary = try #require(SeriesSummary(points: series([10, 20, 30, 40])))
        #expect(summary.minimum == 10)
        #expect(summary.mean == 25)
        #expect(summary.maximum == 40)
    }

    @Test func countsTimeAboveThreshold() throws {
        let summary = try #require(SeriesSummary(points: series([10, 95, 96, 20]), threshold: .above(90)))
        #expect(summary.secondsBeyondThreshold == 120)
    }

    @Test func countsTimeBelowThreshold() throws {
        let summary = try #require(SeriesSummary(points: series([50, 10, 12, 50]), threshold: .below(15)))
        #expect(summary.secondsBeyondThreshold == 120)
    }

    @Test func gapsInTheDataAreCapped() throws {
        let points = [(start, 95.0), (start.addingTimeInterval(3_600), 95.0)]
        let summary = try #require(SeriesSummary(points: points, threshold: .above(90), maximumGap: 300))
        #expect(summary.secondsBeyondThreshold == 300)
    }

    @Test func withoutThresholdThereIsNoTimeBeyond() throws {
        let summary = try #require(SeriesSummary(points: series([95, 96])))
        #expect(summary.secondsBeyondThreshold == nil)
    }

    @Test func markerSoundIsOnByDefaultAndCanBeTurnedOff() throws {
        #expect(AgentSettings.defaults.markerSound)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        var settings = AgentSettings.defaults
        settings.markerSound = false
        try settings.save(to: url)
        #expect(!AgentSettings.load(from: url).markerSound)
    }
}
