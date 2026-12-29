import Foundation

/// When lost space is worth a word. Says it once and then keeps quiet until it has got clearly worse.
public struct RoomRule: Sendable, Equatable, Codable {
    public enum Word: Sendable, Equatable { case low, tight, fast(lost: Int64) }

    public static let limits: ClosedRange<Int64> = 5...50
    static let gb: Int64 = 1_000_000_000
    /// Below this macOS itself begins to suffer.
    public static let tight = 5 * gb
    /// What more has to be lost before it speaks again.
    static let again = 3 * gb
    /// How far above the limit a cleaning should bring it, so that the next word is not a day away.
    public static let spare = 5 * gb

    /// How much was free when it last spoke.
    var saidAt: Int64?
    var saidTight = false
    /// Free space over the last hour, one figure in five minutes.
    var past: [Past] = []
    struct Past: Sendable, Equatable, Codable { let at: Date, free: Int64 }
    public init() {}
    /// It has said a word that still counts.
    public var hasSpoken: Bool { saidAt != nil }

    /// The word that is due. It counts as said only after `said`: with nothing to offer, nothing is shown and nothing is used up.
    public mutating func word(free: Int64, limit: Int64, now: Date = .now) -> Word? {
        past.removeAll { now.timeIntervalSince($0.at) > 3900 || $0.at > now }
        if past.last.map({ now.timeIntervalSince($0.at) >= 300 }) ?? true { past.append(.init(at: now, free: free)) }
        // A little above the limit, so that a wavering figure does not speak each time it passes.
        if free > limit + Self.gb, !(lost(free) >= 2 * Self.gb) { saidAt = nil; saidTight = false }
        if free < Self.tight, !saidTight { return .tight }
        let isWorse = saidAt.map { free <= $0 - Self.again } ?? true
        if free < limit { return isWorse ? (free < Self.tight ? .tight : .low) : nil }
        // At this pace the limit is less than an hour away.
        let lost = lost(free)
        return isWorse && lost >= 5 * Self.gb && free - lost < limit ? .fast(lost: lost) : nil
    }
    public mutating func said(_ word: Word, free: Int64) {
        saidAt = free
        if word == .tight { saidTight = true }
    }
    private func lost(_ free: Int64) -> Int64 { max(0, (past.first?.free ?? free) - free) }

    /// How much has to go so that nobody has to think of it again soon.
    public static func goal(free: Int64, limit: Int64) -> Int64 { max(0, limit + spare - free) }
}

/// Which finished worktrees to offer when space is short: as few as will do, first those whose work has fully arrived.
public struct RoomPlan: Sendable, Equatable {
    public let all: [FinishedWork]
    public let sizes: TogetherSize
    /// Those that are ticked to begin with.
    public let chosen: Set<String>
    /// What is still missing when all of them go.
    public let missing: Int64

    public init(_ finished: [FinishedWork], sizes: TogetherSize, goal: Int64) {
        all = finished.sorted { a, b in a.stage == b.stage ? a.lastTouched < b.lastTouched : (a.stage ?? .sent) > (b.stage ?? .sent) }
        self.sizes = sizes
        var chosen: Set<String> = []
        for w in all where sizes.freed(chosen) < goal { chosen.insert(w.path) }
        // What brings next to nothing is no answer to a full disk.
        for w in all where chosen.contains(w.path) && sizes.freed(chosen.subtracting([w.path])) >= goal { chosen.remove(w.path) }
        self.chosen = chosen
        missing = max(0, goal - sizes.freed(chosen))
    }
}

/// What was asked about each worktree and what the person said. A question comes once, and once more when the work is merged.
public struct AskBook: Sendable, Equatable, Codable {
    public enum Answer: String, Sendable, Codable {
        /// Asked, and nobody has said anything yet.
        case waiting
        /// Not now, when it was only sent.
        case notNow
        /// Never again.
        case no
        /// Finished before anybody was to be asked. No question comes about it, and nobody has said that it stays.
        case old
    }
    struct Line: Sendable, Equatable, Codable { var stage: FinishedWork.Stage, answer: Answer }
    var lines: [String: Line] = [:]
    /// Brought back, so somebody needs them. By their place alone: one may come back without its branch.
    var back: Set<String> = []
    public init() {}

    private static func key(_ w: FinishedWork) -> String { w.path + "\n" + (w.branch ?? "") }

    /// Whether this one is to be asked about now.
    public func isDue(_ w: FinishedWork) -> Bool {
        guard let stage = w.stage, !isBack(w) else { return false }
        guard let l = lines[Self.key(w)] else { return true }
        return [.notNow, .old].contains(l.answer) && l.stage == .sent && stage == .merged
    }
    public func isWaiting(_ w: FinishedWork) -> Bool { lines[Self.key(w)]?.answer == .waiting }
    /// The person has said that it stays, so it never goes without a question either.
    public func isKept(_ w: FinishedWork) -> Bool { isBack(w) || lines[Self.key(w)]?.answer == .no }
    /// "Not now" was said of the very stage it is in.
    public func isPutOff(_ w: FinishedWork) -> Bool { lines[Self.key(w)].map { $0.answer == .notNow && $0.stage == w.stage } ?? false }
    /// Brought back and not worked on since. It is not even offered when space is short.
    public func isBack(_ w: FinishedWork) -> Bool { back.contains(w.path) && !w.hasBegun }

    public mutating func asked(_ w: FinishedWork) { if let s = w.stage { lines[Self.key(w)] = Line(stage: s, answer: .waiting) } }
    public mutating func refused(_ w: FinishedWork) { if let s = w.stage { lines[Self.key(w)] = Line(stage: s, answer: s == .merged ? .no : .notNow) } }
    public mutating func passed(_ w: FinishedWork) { if let s = w.stage, lines[Self.key(w)] == nil { lines[Self.key(w)] = Line(stage: s, answer: .old) } }
    public mutating func neverAsk(_ w: FinishedWork) { if let s = w.stage { lines[Self.key(w)] = Line(stage: s, answer: .no) } }
    /// Worktrees that are gone need no line. One that was opened again keeps its own: it was wanted back.
    public mutating func forget(exceptFor paths: Set<String>) { back.formIntersection(paths); lines = lines.filter { paths.contains(String($0.key.prefix { $0 != "\n" })) } }
    public mutating func cameBack(_ g: GoneWorktree) { lines = lines.filter { !$0.key.hasPrefix(g.path + "\n") }; back.insert(g.path) }
}
