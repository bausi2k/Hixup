import Testing
@testable import HixupCore

@Suite struct PowerTileValueTests {
    private let stored = ComponentPower(cpuWatts: 1, gpuWatts: 0.1, neuralEngineWatts: 0, memoryWatts: 0.3)
    private let live = ComponentPower(cpuWatts: 2, gpuWatts: 0.2, neuralEngineWatts: 0, memoryWatts: 0.4)

    @Test func liveValuesWinWhenComplete() {
        let value = PowerTileValue.make(live: LivePowerReading(watts: 9, parts: live), storedWatts: 6, storedParts: stored)
        #expect(value == PowerTileValue(watts: 9, parts: live, isLive: true))
    }

    @Test func whileLiveWarmsUpTheServiceBreakdownFillsIn() {
        let value = PowerTileValue.make(live: LivePowerReading(watts: 9, parts: nil), storedWatts: 6, storedParts: stored)
        #expect(value == PowerTileValue(watts: 9, parts: stored, isLive: true))
    }

    @Test func withoutLiveTheStoredValuesAreShown() {
        #expect(PowerTileValue.make(live: nil, storedWatts: 6, storedParts: nil) == PowerTileValue(watts: 6, parts: nil, isLive: false))
        #expect(PowerTileValue.make(live: nil, storedWatts: nil, storedParts: stored) == nil)
    }

    @Test func theBreakdownLinesAreAlwaysThereSoTheTileKeepsItsHeight() {
        #expect(PowerTileValue(watts: 6, parts: nil, isLive: false).breakdownLines(language: .de) == ["CPU – · GPU –", "RAM – · Rest – W"])
        #expect(PowerTileValue(watts: 6, parts: stored, isLive: false).breakdownLines(language: .de) == ["CPU 1,0 · GPU 0,1", "RAM 0,3 · Rest 4,6 W"])
        let withEngine = ComponentPower(cpuWatts: 1, gpuWatts: 0.1, neuralEngineWatts: 0.3, memoryWatts: 0.3)
        #expect(PowerTileValue(watts: 6, parts: withEngine, isLive: false).breakdownLines(language: .de) == ["CPU 1,0 · GPU 0,1 · NE 0,3", "RAM 0,3 · Rest 4,3 W"])
    }

    @Test func barSharesAddUpToTheTotal() {
        let shares = PowerTileValue(watts: 6, parts: stored, isLive: false).barShares
        #expect(shares.map(\.part) == [.cpu, .gpu, .neuralEngine, .memory, .rest])
        #expect(abs(shares.map(\.fraction).reduce(0, +) - 1) < 0.0001)
        #expect(abs(shares[0].fraction - 1.0 / 6) < 0.0001)
        #expect(PowerTileValue(watts: 6, parts: nil, isLive: false).barShares.isEmpty)
    }

    @Test func partsAboveAMeasuredTotalStillGiveAFullBar() {
        let big = ComponentPower(cpuWatts: 8, gpuWatts: 0, neuralEngineWatts: 0, memoryWatts: 0)
        let shares = PowerTileValue(watts: 6, parts: big, isLive: false).barShares
        #expect(abs(shares.map(\.fraction).reduce(0, +) - 1) < 0.0001)
        #expect(shares.first { $0.part == .rest }?.fraction == 0)
    }
}
