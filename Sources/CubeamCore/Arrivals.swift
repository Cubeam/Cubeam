import Foundation

/// Hears of things the moment a scanner has wholly judged them. What still waits for another look comes with the end of the reading.
public typealias FoundHandler = @Sendable ([CleanItem]) -> Void

/// What a reading under way has found so far. The list of the section itself changes only when all of it has been read,
/// so until then the ticks the person has set there decide here too.
public struct Arrivals: Sendable, Equatable {
    private var all: [CleanItem] = []
    /// Cleaned while the reading went on, which may have seen it before.
    public private(set) var gone: Set<String> = []
    /// Still in their place.
    public private(set) var items: [CleanItem] = []
    /// Ticked among them, and how much that is.
    public private(set) var ticked: Set<String> = []
    public private(set) var going: [CleanItem] = []
    public private(set) var size: Int64 = 0
    /// Ticked or unticked by hand since they arrived.
    public private(set) var turned: Set<String> = []
    public init() {}

    /// `old`: the list as it stands until the end of the reading, with its `ticks`.
    public mutating func add(_ new: [CleanItem], old: [CleanItem], ticks: Set<String>) {
        let known = Set(all.map(\.id))
        all += new.filter { !known.contains($0.id) }
        weigh(old, ticks)
    }
    public mutating func weigh(_ old: [CleanItem], _ ticks: Set<String>) {
        items = all.filter { !gone.contains($0.id) }.compactMap { $0.lies(in: gone) ? nil : $0.without(gone, lyingIn: gone) }
        ticked = Ticks.carry(ticks, from: old, to: items).ticked.symmetricDifference(turned.intersection(items.map(\.id)))
        going = Ticks.going(items, ticked, with: [])
        size = going.reduce(0) { $0 + $1.size }
    }
    public mutating func turn(_ id: String, old: [CleanItem], ticks: Set<String>) { turned.formSymmetricDifference([id]); weigh(old, ticks) }
    public mutating func leave(_ ids: Set<String>, old: [CleanItem], ticks: Set<String>) { gone.formUnion(ids); weigh(old, ticks) }
    /// Put back from the Trash.
    public mutating func comeBack(_ ids: Set<String>, old: [CleanItem], ticks: Set<String>) { gone.subtract(ids); weigh(old, ticks) }

    /// For a reading that was stopped: what it has found takes the place of the same things in the old list, and the rest of that stays.
    public func merged(into old: [CleanItem]) -> [CleanItem] {
        let new = Set(all.map(\.id))
        // A cache has a row of its own only as long as its worktree has to stay, and that has just been judged anew.
        return old.filter { !new.contains($0.id) && $0.parentID.map(new.contains) != true } + all
    }
    /// The reading is over or was stopped. What was cleaned is remembered as long as it is still under way somewhere.
    public mutating func clear() { let gone = gone; self = Arrivals(); self.gone = gone }
    public var isEmpty: Bool { all.isEmpty }
}

/// Passes on what several threads find, at most a few times a second, so that the screen is not drawn anew for every file. The first comes through at once.
public final class ArrivalFeed: @unchecked Sendable {
    private let lock = NSLock(), pause: Duration, tell: @MainActor @Sendable ([CleanItem]) -> Void
    private var waiting: [CleanItem] = [], isOnItsWay = false
    public init(every pause: Duration = .milliseconds(250), _ tell: @escaping @MainActor @Sendable ([CleanItem]) -> Void) { self.pause = pause; self.tell = tell }

    public func add(_ items: [CleanItem]) {
        guard !items.isEmpty else { return }
        let isFirst = lock.withLock { waiting += items; defer { isOnItsWay = true }; return !isOnItsWay }
        guard isFirst else { return }
        Task { @MainActor in
            while let now = take() {
                tell(now)
                try? await Task.sleep(for: pause)
            }
        }
    }
    private func take() -> [CleanItem]? {
        lock.withLock {
            guard !waiting.isEmpty else { isOnItsWay = false; return nil }
            defer { waiting = [] }
            return waiting
        }
    }
}

/// Caches are read in a moment, but only as long as nobody else keeps the disk busy: side by side with everything else they came after ten seconds and more.
/// So the long readings begin when the short one is over, or after a while on a slow disk.
public actor HeadStart {
    private var isOver = false
    public init() {}
    public func end() { isOver = true }
    public func wait(most: Duration = .seconds(2)) async throws {
        let end = ContinuousClock.now + most
        while !isOver, .now < end { try await Task.sleep(for: .milliseconds(20)) }
    }
}
