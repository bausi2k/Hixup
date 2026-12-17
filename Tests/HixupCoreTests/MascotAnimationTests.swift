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
}
