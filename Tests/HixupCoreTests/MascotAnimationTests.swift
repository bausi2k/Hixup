import Testing
@testable import HixupCore

@Suite struct MascotAnimationTests {
    @Test func theDogMovesOnlyWhileTheAppIsActive() {
        #expect(MascotAnimation.isAnimated(appActive: true, reduceMotion: false))
        #expect(!MascotAnimation.isAnimated(appActive: false, reduceMotion: false))
    }

    @Test func reduceMotionStopsTheDog() {
        #expect(!MascotAnimation.isAnimated(appActive: true, reduceMotion: true))
    }

    @Test func eachStatusGetsItsPose() {
        #expect(MascotPose.for(.ok) == .sitting)
        #expect(MascotPose.for(.warning) == .alert)
        #expect(MascotPose.for(.critical) == .running)
        #expect(MascotPose.for(.unknown) == .sitting)
    }

    @Test func posesUseTheCustomSymbols() {
        #expect(MascotPose.sitting.symbolName(tick: 0) == "hixup.dog.sit")
        #expect(MascotPose.alert.symbolName(tick: 7) == "hixup.dog.alert")
        #expect(MascotPose.running.symbolName(tick: 0) == "hixup.dog.run.1")
    }

    @Test func theGallopCyclesThroughFourPhases() {
        let names = (0..<6).map { MascotPose.running.symbolName(tick: $0) }
        #expect(names == ["hixup.dog.run.1", "hixup.dog.run.2", "hixup.dog.run.3",
                          "hixup.dog.run.4", "hixup.dog.run.1", "hixup.dog.run.2"])
    }

    @Test func negativeTicksStillGiveAValidPhase() {
        #expect(MascotPose.running.symbolName(tick: -1) == "hixup.dog.run.4")
    }

    @Test func oneStrideTakesSeventyTwoHundredths() {
        #expect(MascotPose.gallopFrameInterval * Double(MascotPose.gallopPhaseCount) == 0.72)
    }
}
