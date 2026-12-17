import Foundation
import Testing
@testable import HixupCore

@Suite struct LatestValueTests {
    private func point(_ seconds: TimeInterval, cpu: Double?) -> TrendPoint {
        TrendPoint(timestamp: Date(timeIntervalSince1970: seconds), availableMemoryPercent: 30, cpuPercent: 0, energyWatts: 0, systemCPUPercent: cpu)
    }

    @Test func aPointWithoutValueAtTheEndDoesNotBlankTheTile() {
        let points = [point(0, cpu: 20), point(5, cpu: 35), point(10, cpu: nil)]
        #expect(points.latestValue(\.systemCPUPercent) == 35)
        #expect([point(0, cpu: nil)].latestValue(\.systemCPUPercent) == nil)
    }
}
