import Foundation

/// How much each owner held at one moment. Two of these tell who took the space in between.
public struct DiskReading: Codable, Sendable, Equatable {
    public struct Root: Codable, Sendable, Equatable {
        public var owner: DiskOwner
        public var size: Int64
        public init(owner: DiskOwner, size: Int64) { self.owner = owner; self.size = size }
    }
    public var at: Date
    public var total: Int64
    public var free: Int64
    /// Where each owner's parts begin, "~" standing for the home folder.
    public var roots: [String: Root]
    /// Folders that did not open. What lies in those closed in both readings counts as the system's.
    public var closed: Set<String>
    /// How much of what copies share is put down to each root. The sum of it is the root of `.shared`. Readings before 0.21 know only that sum.
    public var shares: [String: Int64]?
    /// Every place that was looked at. Readings before 0.21 left the temporary files out.
    public var places: Set<String>?
    /// Roots with a folder in them macOS gave no answer about, so that they hold more than is written here.
    public var partial: Set<String>?
    public init(at: Date, total: Int64, free: Int64, roots: [String: Root], closed: Set<String> = [], shares: [String: Int64]? = nil, places: Set<String>? = nil, partial: Set<String>? = nil) {
        self.at = at; self.total = total; self.free = free; self.roots = roots; self.closed = closed; self.shares = shares; self.places = places; self.partial = partial
    }

    /// How much each owner holds. Beside another reading only what both of them know counts: something that could be read only once would look like growth, or like a clean-up.
    /// It is left with the rest on both sides, and then that rest is not put down to macOS.
    func sizes(comparedWith other: DiskReading? = nil) -> [DiskOwner: Int64] {
        let once = other.map { closed.symmetricDifference($0.closed) } ?? [], unsure = other.map { (partial ?? []).union($0.partial ?? []) } ?? []
        let hidden = once.union(other.map { looked(beside: $0).symmetricDifference($0.looked(beside: self)) } ?? [])
        let shares = other != nil && other?.shares == nil ? nil : shares
        func isHidden(_ path: String) -> Bool { unsure.contains(path) || !hidden.isEmpty && hidden.contains { path == $0 || path.hasPrefix($0 + "/") } }
        var out: [DiskOwner: Int64] = [:], read: Int64 = 0
        for (path, root) in roots where !isHidden(path) {
            let size = shares.map { root.owner == .shared ? 0 : root.size + ($0[path] ?? 0) } ?? root.size
            out[root.owner, default: 0] += size
            read += size
        }
        out[once.isEmpty && unsure.isEmpty ? .system : .unknown, default: 0] += max(0, total - free) - read
        return out
    }
    private func looked(beside other: DiskReading) -> Set<String> { places ?? (other.places ?? []).subtracting(DiskMapScanner.passing) }
}

/// Files that appeared on one day and are still here.
public struct Arrival: Sendable, Equatable {
    public var owner: DiskOwner
    public var day: Int
    public var bytes: Int64
    /// The folder that holds most of them.
    public var place: String?
    public init(owner: DiskOwner, day: Int, bytes: Int64, place: String? = nil) { self.owner = owner; self.day = day; self.bytes = bytes; self.place = place }
}

/// Finds the day a moment belongs to without asking the calendar for every file.
struct DayFinder: Sendable {
    /// Ascending, with the number of the day that begins there.
    private let starts: [(at: Int, day: Int)]
    /// Nothing before this counts.
    let since: Int

    init(since: Date, now: Date = .now, calendar: Calendar = .current) {
        self.since = Int(since.timeIntervalSince1970.rounded(.up))
        var out: [(Int, Int)] = [], at = calendar.startOfDay(for: since)
        while at <= now, out.count < 400 {
            out.append((Int(at.timeIntervalSince1970), DiskHistory.day(at, calendar)))
            at = calendar.startOfDay(for: calendar.date(byAdding: .hour, value: 36, to: at)!)
        }
        starts = out
    }
    /// A file from the future, after the clock was wrong, belongs to no day.
    func day(_ moment: Int, until end: Int) -> Int? {
        guard moment >= since, moment <= end else { return nil }
        return starts.last { $0.at <= moment }?.day
    }
}
