import Testing
@testable import CubeamCore

@Suite struct IntroTests {
    private func call(_ change: (inout IntroCall) -> Void) -> IntroCall.Answer {
        var c = IntroCall()
        c.isFirst = true
        change(&c)
        return c.answer
    }

    @Test func belongsToTheFirstStart() {
        #expect(call { _ in } == .play)
        #expect(call { $0.isFirst = false } == .home)
    }
    @Test func waitsUntilTheAppIsInItsPlace() {
        #expect(call { $0.isInstalling = true } == .wait)
        #expect(call { $0.isInstalling = true; $0.isStill = true } == .wait)
        #expect(call { $0.isInstalling = true; $0.isFirst = false } == .home)
    }
    @Test func givesWayToWhateverElseIsWanted() {
        #expect(call { $0.isStill = true } == .home)
        #expect(call { $0.isSpoken = true } == .home)
        #expect(call { $0.isCalledAway = true } == .home)
    }

    /// Goes down step by step as the app does, on a chip that needs so long for the full size.
    private func settles(at full: Double) -> Double? {
        var share = 1.0
        for _ in 0..<10 {
            switch IntroPace.answer(ms: full * share * share, at: share) {
            case .play: return share
            case .smaller(let next): #expect(next < share); share = next
            case .no: return nil
            }
        }
        Issue.record("never settles")
        return nil
    }
    @Test func isDrawnSmallerOnASlowerChip() {
        #expect(settles(at: 5) == 1)
        #expect(settles(at: 9) == 1)
        #expect(settles(at: 13) == 0.8)
        #expect(settles(at: 20).map { abs($0 - 0.64) < 0.001 } == true)
        #expect(settles(at: 40) == IntroPace.least)
        #expect(settles(at: 50) == nil)
    }
    @Test func aLatePictureNowAndThenChangesNothing() {
        var late = IntroPace.Late()
        for i in 0..<200 {
            let isHeavy = late.add(0.033, at: Double(i) * 0.1)
            #expect(!isHeavy)
        }
        #expect(late.count == 200)
        let isHeavy = late.add(0.0167, at: 30)
        #expect(!isHeavy)
        #expect(late.count == 200)
    }
    @Test func manyWithinASecondMakeItLighter() {
        var late = IntroPace.Late(), calls: [Int] = []
        for i in 1...30 where late.add(0.033, at: Double(i) * 0.033) { calls.append(i) }
        #expect(calls == [12, 24])
    }

    @Test func theTuneIsHeardWithItsPicture() {
        // Sent at the first picture: what is heard after the wait is where the film is by then, and what is still on its way is sent before.
        for (since, latency) in [(0.0, 0.0), (-0.016, 0.015), (0.2, 0.18), (1.4, 0)] {
            let s = IntroTune.start(since: since, latency: latency)
            #expect(s.wait >= IntroTune.lead)
            #expect(abs(since + s.wait + latency - s.at) < 0.000_001, "since \(since), latency \(latency)")
        }
    }
    @Test func itsCloseMakesRoomForAllElse() {
        #expect(!IntroTune.hasToGo(isOn: true, isOtherWanted: false, isAlone: true))
        #expect(IntroTune.hasToGo(isOn: false, isOtherWanted: false, isAlone: true))
        #expect(IntroTune.hasToGo(isOn: true, isOtherWanted: true, isAlone: true))
        #expect(IntroTune.hasToGo(isOn: true, isOtherWanted: false, isAlone: false))
    }
}
