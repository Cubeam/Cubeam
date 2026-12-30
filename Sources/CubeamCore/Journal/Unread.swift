import Darwin
import Synchronization

/// The folders that did not open while a list was read. The scanners go on without them, and then nobody knows why something is missing from the list.
public final class Unread: Sendable {
    /// Whoever goes on in a detached task takes it along.
    @TaskLocal public static var now: Unread?
    private struct State { var seen: Set<String> = [], numbers: [Int32: Int] = [:], places: [String] = [] }
    private let state = Mutex(State())
    public init() {}
    /// Not an error of macOS: it gave no answer in time.
    static let silence: Int32 = -1
    private static let most = 5000, named = 6

    /// Two readers may come by the same folder, which is one folder. One that is gone since its name was read is none.
    func note(_ path: String, _ number: Int32) {
        guard number != ENOENT else { return }
        state.withLock { s in
            guard s.seen.count < Self.most, s.seen.insert(path).inserted else { return }
            s.numbers[number, default: 0] += 1
            if s.places.count < Self.named { s.places.append(path) }
        }
    }
    var count: Int { state.withLock { $0.seen.count } }
    var places: [String] { state.withLock { $0.places } }
    /// "unread 12", "POSIX 1 x11", "no answer x1".
    var words: [String] {
        state.withLock { s in
            s.seen.isEmpty ? [] : ["unread \(s.seen.count)"] + s.numbers.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(4).map { "\($0.key == Self.silence ? "no answer" : "POSIX \($0.key)") x\($0.value)" }
        }
    }
}
