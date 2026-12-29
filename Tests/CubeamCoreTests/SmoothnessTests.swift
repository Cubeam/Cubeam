import Testing
@testable import CubeamCore

@Suite struct SmoothnessTests {
    private func summary(_ gaps: [Double]) -> Smoothness.Summary? {
        var s = Smoothness()
        for g in gaps { s.add(g) }
        return s.summary
    }

    @Test func evenMotion() {
        #expect(summary(Array(repeating: 1.0 / 60, count: 300)) == .init(rate: 60, pause: 17))
    }
    @Test func oneLongWaitIsSeen() {
        let s = summary(Array(repeating: 1.0 / 60, count: 299) + [0.4])
        #expect(s?.pause == 400 && s!.rate < 60)
    }
    @Test func tooLittleSaysNothing() {
        #expect(summary(Array(repeating: 0.02, count: Smoothness.least - 1)) == nil && summary([]) == nil)
        #expect(summary(Array(repeating: 0, count: 100)) == nil)
    }
    /// What was slow long ago does not count any more.
    @Test func onlyTheLatest() {
        #expect(summary(Array(repeating: 0.5, count: 50) + Array(repeating: 0.02, count: Smoothness.most)) == .init(rate: 50, pause: 20))
    }
}
