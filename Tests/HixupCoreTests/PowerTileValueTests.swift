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

    @Test func theBreakdownLineIsAlwaysThereSoTheTileKeepsItsHeight() {
        #expect(PowerTileValue(watts: 6, parts: nil, isLive: false).breakdownText(language: .de) == "CPU – · GPU – · RAM – · Rest – W")
        #expect(PowerTileValue(watts: 6, parts: stored, isLive: false).breakdownText(language: .de) == "CPU 1,0 · GPU 0,1 · RAM 0,3 · Rest 4,6 W")
    }
}
