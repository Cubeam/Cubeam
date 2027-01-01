#if DEBUG
import Foundation
import Testing
@testable import Cubeam

/// What somebody new is spared until the first check, and that nobody else notices any of it.
@MainActor @Suite(.serialized) struct FirstStartTests {
    private func clean(_ body: () -> Void) {
        let d = UserDefaults.standard, keys = ["bar.waits", "bar.wanted", "bar.news"], old = keys.map { d.object(forKey: $0) }
        keys.forEach(d.removeObject)
        body()
        for (k, v) in zip(keys, old) { d.set(v, forKey: k) }
    }

    @Test func whoeverHasCubeamAlreadyWaitsForNothing() {
        clean {
            #expect(BarStore().wanted && !BarStore().waits && !BarStore().isNews)
            #expect(!BarControl.endWaiting() && !BarStore().isNews)
            BarStore().wanted = false
            #expect(!BarControl.endWaiting() && !BarStore().wanted)
        }
    }
    @Test func thePanelComesWithTheEndOfTheFirstCheckAndIsToldOfOnce() {
        clean {
            BarStore().waits = true
            #expect(!BarStore().wanted)
            #expect(BarControl.endWaiting() && BarStore().wanted && BarStore().isNews)
            #expect(!BarControl.endWaiting())
        }
    }
    @Test func theSwitchEndsTheWaitingEitherWay() {
        clean {
            for on in [true, false] {
                BarStore().waits = true
                BarStore().wanted = on
                #expect(!BarStore().waits && BarStore().wanted == on && !BarControl.endWaiting())
            }
        }
    }
}
#endif
