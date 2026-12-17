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

    @Test func eachStatusGetsItsCompanion() {
        #expect(MascotCompanion.for(.ok) == .none)
        #expect(MascotCompanion.for(.warning) == .panting)
        #expect(MascotCompanion.for(.critical) == .running)
        #expect(MascotCompanion.for(.unknown) == .none)
    }

    @Test func pawprintsAppearOneAfterAnotherAndStartOver() {
        #expect(MascotCompanion.visiblePawprints(tick: 0) == 0)
        #expect(MascotCompanion.visiblePawprints(tick: 1) == 1)
        #expect(MascotCompanion.visiblePawprints(tick: 3) == 3)
        #expect(MascotCompanion.visiblePawprints(tick: 4) == 0)
        #expect(MascotCompanion.visiblePawprints(tick: 9) == 1)
    }
}
