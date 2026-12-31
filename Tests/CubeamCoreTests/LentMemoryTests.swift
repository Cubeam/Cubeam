import Foundation
import Testing
@testable import CubeamCore

/// What macOS lends while files are read has to go back at once: reading the apps held hundreds of megabytes until its end.
@Suite struct LentMemoryTests {
    private final class Count: @unchecked Sendable {
        private let lock = NSLock()
        private var now = 0, most = 0
        func add(_ n: Int) { lock.withLock { now += n; most = max(most, now) } }
        var all: (now: Int, most: Int) { lock.withLock { (now, most) } }
    }
    private final class Lent: NSObject {
        let count: Count
        init(_ count: Count) { self.count = count; super.init(); count.add(1) }
        deinit { count.add(-1) }
    }

    @Test func eachPieceOfWorkGivesBackWhatItWasLent() async throws {
        let count = Count(), hands = 3
        let out = try await concurrentMap(Array(0..<200), limit: hands) { n -> Int in
            _ = Unmanaged.passRetained(Lent(count)).autorelease()
            return n * 2
        }
        #expect(out == (0..<200).map { $0 * 2 })
        #expect(count.all.now == 0 && count.all.most <= hands)
    }
}
