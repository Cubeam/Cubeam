import Testing
@testable import CubeamCore

@Suite struct BackSwipeTests {
    /// How many pages back these steps of two fingers lead.
    private func pages(_ steps: [(Double, Double)]) -> Int {
        var swipe = BackSwipe()
        swipe.begin()
        defer { swipe.end() }
        return steps.reduce(0) { swipe.move($1.0, $1.1) ? $0 + 1 : $0 }
    }

    @Test func aSwipeToTheRightIsOnePage() {
        #expect(pages(Array(repeating: (9, 1), count: 60)) == 1)
        // Nobody's fingers go quite straight, and the first point may go anywhere.
        #expect(pages([(0, 2), (-1, 1)] + Array(repeating: (12, 4), count: 20)) == 1)
        #expect(pages([(300, 0)]) == 1)
    }
    @Test func aListIsScrolledInPeace() {
        #expect(pages(Array(repeating: (2, 14), count: 80)) == 0)
        // Up first and then to the side, without lifting the fingers.
        #expect(pages(Array(repeating: (0, -10), count: 5) + Array(repeating: (30, 0), count: 20)) == 0)
        #expect(pages(Array(repeating: (10, 9), count: 40)) == 0)
    }
    @Test func shortOrToTheLeftIsNone() {
        #expect(pages(Array(repeating: (5, 0), count: 8)) == 0)
        #expect(pages(Array(repeating: (-12, 0), count: 40) + Array(repeating: (12, 0), count: 80)) == 0)
    }
    @Test func liftedFingersMoveNothing() {
        var swipe = BackSwipe()
        let before = swipe.move(500, 0)
        swipe.begin()
        swipe.end()
        let after = swipe.move(500, 0)
        #expect(!before && !after)
    }
}
