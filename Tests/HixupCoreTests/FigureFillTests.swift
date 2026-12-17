import Testing
@testable import HixupCore

@Suite struct FigureFillTests {
    @Test func percentValuesFillByTheirShare() {
        #expect(FigureFill.percent(30) == 0.3)
        #expect(FigureFill.percent(140) == 1)
        #expect(FigureFill.percent(-5) == 0)
        #expect(FigureFill.percent(nil) == nil)
    }

    @Test func powerFillsRelativeToTheAdapter() {
        #expect(FigureFill.power(watts: 24, adapterWatts: 96, rangeMaxWatts: 50) == 0.25)
        #expect(FigureFill.power(watts: 120, adapterWatts: 96, rangeMaxWatts: 50) == 1)
    }

    @Test func onBatteryPowerFillsRelativeToTheRangeMaximum() {
        #expect(FigureFill.power(watts: 10, adapterWatts: nil, rangeMaxWatts: 40) == 0.25)
        #expect(FigureFill.power(watts: 10, adapterWatts: nil, rangeMaxWatts: nil) == nil)
        #expect(FigureFill.power(watts: 10, adapterWatts: nil, rangeMaxWatts: 0) == nil)
    }
}
