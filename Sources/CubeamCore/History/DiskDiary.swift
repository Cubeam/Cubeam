import Foundation

/// What each day brought to the disk and took from it.
///
/// Two readings tell *how much* every owner grew. The dates of the files tell *on which day*.
/// Before the first reading only the files that are still here can be dated, so those days are marked as traced:
/// what came and went in the meantime left no trace.
public struct DiskDiary: Codable, Sendable, Equatable {
    public struct Change: Codable, Sendable, Equatable {
        public var owner: DiskOwner
        public var bytes: Int64
        public var place: String?
        public init(_ owner: DiskOwner, _ bytes: Int64, place: String? = nil) { self.owner = owner; self.bytes = bytes; self.place = place }
    }
    public struct Page: Codable, Sendable, Equatable {
        public var day: Int
        /// Biggest first; what went comes last.
        public var changes: [Change]
        public var isTraced: Bool
        public init(day: Int, changes: [Change], isTraced: Bool = false) { self.day = day; self.changes = changes; self.isTraced = isTraced }
        public var added: Int64 { changes.reduce(0) { $0 + max(0, $1.bytes) } }
        public var removed: Int64 { changes.reduce(0) { $0 - min(0, $1.bytes) } }
    }

    /// The day of the first reading.
    public private(set) var started: Int?
    /// Closed for good: a later reading has taken over from the one that ended them.
    private var settled: [Page] = []
    /// Since `base`. Worked out anew by each reading of the same day.
    private var open: [Page] = []
    private var base: DiskReading?
    private var latest: DiskReading?

    static let memory = 90, traces = 30
    /// Smaller changes are kept as one.
    static let least: Int64 = 20_000_000

    public init() {}
    public var isEmpty: Bool { latest == nil }
    public var lastRead: Date? { latest?.at }
    /// How much everyone held at the last reading, the largest first.
    public var owners: [(owner: DiskOwner, size: Int64)] {
        guard let latest else { return [] }
        return latest.sizes().map { (owner: $0.key, size: $0.value) }.sorted { ($0.size, $1.owner.word) > ($1.size, $0.owner.word) }
    }

    /// Every day that had something, oldest first.
    public var pages: [Page] {
        var out: [Int: Page] = [:]
        for page in settled + open {
            guard let have = out[page.day] else { out[page.day] = page; continue }
            // Partly traced says no more than traced: files that came may stand where older ones stood.
            out[page.day] = Page(day: page.day, changes: Self.merged(have.changes + page.changes), isTraced: have.isTraced || page.isTraced)
        }
        return out.values.map { Page(day: $0.day, changes: Self.sameHands($0.changes), isTraced: $0.isTraced) }.sorted { $0.day < $1.day }
    }

    /// The reading a new one is measured against: the last one of an earlier day.
    private func base(for now: Date) -> DiskReading? {
        guard let latest else { return nil }
        return DiskHistory.day(latest.at) < DiskHistory.day(now) ? latest : base
    }
    /// How far back the files have to be dated.
    public func since(_ now: Date = .now) -> Date { base(for: now)?.at ?? Calendar.current.startOfDay(for: now.addingTimeInterval(-Double(Self.traces - 1) * 86_400)) }

    /// `levels` is the free space at the end of each day. It helps to date what left no file behind, such as a clean-up.
    public mutating func note(_ reading: DiskReading, arrivals: [Arrival], levels: DiskHistory = DiskHistory()) {
        // Two readings can run side by side: a slow one that began earlier and ends later has nothing to add.
        if let latest, latest.at > reading.at, latest.at.timeIntervalSince(reading.at) < 86_400 { return }
        let today = DiskHistory.day(reading.at), before = base(for: reading.at)
        // A clock set back would otherwise leave pages from the future.
        if let latest, latest.at > reading.at { self = DiskDiary() }
        else if before == latest { settled = pages }
        base = isEmpty ? nil : before
        latest = reading
        started = started ?? today
        open = base.map { Self.compare($0, reading, arrivals, levels) } ?? Self.trace(arrivals)
        settled.removeAll { $0.day <= today - Self.memory }
    }

    private static func trace(_ arrivals: [Arrival]) -> [Page] {
        Dictionary(grouping: arrivals, by: \.day).map { day, all in Page(day: day, changes: merged(all.map { Change($0.owner, $0.bytes, place: $0.place) }), isTraced: true) }
    }

    /// Those that move all the time, or without anybody knowing when.
    private static let steady: Set<DiskOwner> = [.system, .shared, .swap, .unknown]

    private static func compare(_ a: DiskReading, _ b: DiskReading, _ arrivals: [Arrival], _ levels: DiskHistory) -> [Page] {
        let first = DiskHistory.day(a.at), last = DiskHistory.day(b.at)
        let old = a.sizes(comparedWith: b), new = b.sizes(comparedWith: a)
        var pages: [Int: [Change]] = [:]
        var undated: [Change] = []
        for c in sameHands(Set(old.keys).union(new.keys).map { Change($0, (new[$0] ?? 0) - (old[$0] ?? 0)) }) {
            let owner = c.owner, grown = c.bytes
            guard grown > 0 else { if grown < 0 { undated.append(c) }; continue }
            let came = arrivals.filter { $0.owner == owner && (first...last).contains($0.day) }, all = came.reduce(0) { $0 + $1.bytes }
            // Some of what came replaced something older. Only the growth counts.
            let share = min(1, Double(grown) / Double(max(1, all)))
            var left = grown
            for c in came {
                let part = min(left, Int64(Double(c.bytes) * share))
                left -= part
                if part > 0 { pages[c.day, default: []].append(Change(owner, part, place: c.place)) }
            }
            // The rest grew inside files that were already here, as the disk of a virtual machine does.
            if left > 0 { undated.append(Change(owner, left)) }
        }

        // What the free space of each day says beyond the dated ones. A day nobody wrote the free space of is told together with the next one,
        // and the last one takes the rest, so that the days together are what lies between the two readings.
        var open: [Int: Int64] = [:], free = a.free, dated: Int64 = 0
        for day in first..<max(first, last) {
            dated += (pages[day] ?? []).reduce(0) { $0 + $1.bytes }
            guard let end = levels.days.first(where: { $0.day == day })?.free else { continue }
            open[day] = free - end - dated
            (free, dated) = (end, 0)
        }
        open[last] = undated.reduce(0) { $0 + $1.bytes } - open.values.reduce(0, +)

        func put(_ c: Change, _ bytes: Int64, on day: Int) {
            open[day, default: 0] -= bytes
            pages[day, default: []].append(Change(c.owner, bytes, place: c.place))
        }
        /// The day with the most room for growth, or for something that went.
        func roomiest(_ way: Int64) -> Int? {
            open.max { ($0.value * way, $0.key) < ($1.value * way, $1.key) }.flatMap { $0.value * way > 0 ? $0.key : nil }
        }
        undated.sort { (abs($0.bytes), $1.owner.word) > (abs($1.bytes), $0.owner.word) }
        // One with a name goes to one day whole: a clean-up is not something that happened a little every day.
        for c in undated where !steady.contains(c.owner) { put(c, c.bytes, on: roomiest(c.bytes.signum()) ?? last) }
        // macOS and its memory on the disk move all the time, so they are shared out among the days. How much they moved in all stays as measured.
        for c in undated where steady.contains(c.owner) {
            var left = c.bytes
            while left != 0 {
                let day = roomiest(left.signum())
                let part = day.flatMap { open[$0] }.map { abs($0) < abs(left) ? $0 : left } ?? left
                put(c, part, on: day ?? last)
                left -= part
            }
        }
        // What is open even now came and went in between, or its day is not the one its files tell. Nobody saw whose it was, so it is not put down to macOS.
        if open.values.contains(where: { abs($0) >= least }) {
            for (day, bytes) in open where bytes != 0 { pages[day, default: []].append(Change(.unknown, bytes)) }
        }
        return pages.map { Page(day: $0, changes: merged($1)) }
    }

    /// When a copy of a folder goes, what the two shared is all the other's again, and when one is made it is shared again. Nothing came to the disk or left it.
    /// Readings since 0.21 know whose the shared blocks are. The older ones know only the sum of them, so what it lost or won is taken off those who moved the other way.
    static func sameHands(_ changes: [Change]) -> [Change] {
        guard let pool = changes.firstIndex(where: { $0.owner == .shared && $0.bytes != 0 }) else { return changes }
        var out = changes
        let way = out[pool].bytes.signum()
        for i in out.indices.filter({ out[$0].bytes.signum() == -way && ![.system, .small, .swap, .unknown].contains(out[$0].owner) }).sorted(by: { (abs(out[$0].bytes), out[$1].owner.word) > (abs(out[$1].bytes), out[$0].owner.word) }) {
            let same = min(abs(out[pool].bytes), abs(out[i].bytes)) * way
            out[i].bytes += same
            out[pool].bytes -= same
            if out[pool].bytes == 0 { break }
        }
        return merged(out.filter { $0.bytes != 0 })
    }

    /// One line for each owner, the tiny ones together.
    private static func merged(_ changes: [Change]) -> [Change] {
        var sums: [DiskOwner: Change] = [:], tiny: Int64 = 0
        for c in changes {
            guard var have = sums[c.owner] else { sums[c.owner] = c; continue }
            // The place of the bigger part speaks for both.
            if c.place != nil, have.place == nil || c.bytes > have.bytes { have.place = c.place }
            have.bytes += c.bytes
            sums[c.owner] = have
        }
        var out = sums.values.filter { c in
            guard abs(c.bytes) < least || c.owner == .small else { return true }
            tiny += c.bytes
            return false
        }
        if tiny != 0 { out.append(Change(.small, tiny)) }
        return out.sorted { ($0.bytes, $1.owner.word) > ($1.bytes, $0.owner.word) }
    }
}

// MARK: The answer

/// Why the disk filled up, in one sentence.
public enum DiskAnswer: Equatable, Sendable {
    /// One day stands out.
    case day(Int, DiskOwner, Int64)
    /// Nobody took much at once, but one owner took it little by little.
    case slowly(DiskOwner, Int64, days: Int)
    /// Much came, but in many places, and none of them stands out: on one day, or over all of them.
    case together(Int64, day: Int?, days: Int)
    /// The disk did not fill up.
    case quiet
}

public struct DiskSum: Equatable, Sendable, Identifiable {
    public var id: DiskOwner { owner }
    public var owner: DiskOwner
    public var added: Int64
    public var removed: Int64
    /// The day it grew most, and where.
    public var peak: Int
    public var place: String?
    public var net: Int64 { added - removed }
    public init(owner: DiskOwner, added: Int64, removed: Int64, peak: Int, place: String?) {
        self.owner = owner; self.added = added; self.removed = removed; self.peak = peak; self.place = place
    }
}

extension DiskDiary {
    /// Less than this is not an answer to "why is my disk full".
    static let notable: Int64 = 1_000_000_000

    /// Everyone who changed something in these days, whoever brought most first.
    public static func sums(_ pages: [Page]) -> [DiskSum] {
        var out: [DiskOwner: (sum: DiskSum, best: Int64)] = [:]
        for page in pages {
            for c in page.changes {
                var o = out[c.owner] ?? (DiskSum(owner: c.owner, added: 0, removed: 0, peak: page.day, place: c.place), 0)
                if c.bytes > 0 { o.sum.added += c.bytes } else { o.sum.removed -= c.bytes }
                if c.bytes > o.best { o.best = c.bytes; o.sum.peak = page.day; o.sum.place = c.place }
                out[c.owner] = o
            }
        }
        return out.values.map(\.sum).sorted { ($0.added, $0.net, $1.owner.word) > ($1.added, $1.net, $0.owner.word) }
    }

    public func pages(last days: Int, today: Int = DiskHistory.day()) -> [Page] { pages.filter { $0.day > today - days && $0.day <= today } }
    /// The days that say who grew: all changes of a measured day together are what the disk lost or won. A traced day only knows what came and is still here,
    /// not what it took the place of, so it speaks alone or not at all.
    public func measured(last days: Int, today: Int = DiskHistory.day()) -> [Page] {
        let all = pages(last: days, today: today), known = all.filter { !$0.isTraced && $0.day > started ?? 0 }
        return known.isEmpty ? all : known
    }

    /// The last week first. Only when it was quiet, the whole month.
    public func answer(today: Int = DiskHistory.day()) -> DiskAnswer {
        for days in [7, Self.traces] {
            let pages = pages(last: days, today: today)
            let jumps = pages.flatMap { page in page.changes.filter { $0.bytes >= Self.notable && ![.small, .unknown].contains($0.owner) && stays($0, since: page.day, in: pages) }.map { (day: page.day, change: $0) } }
            // Of two that weigh about the same, the one with a name helps more.
            func weight(_ c: Change) -> Int64 { [.system, .shared, .swap].contains(c.owner) ? c.bytes / 2 : c.bytes }
            let top = jumps.max { (weight($0.change), $0.day) < (weight($1.change), $1.day) }
            let slow = Self.sums(measured(last: days, today: today)).filter { $0.net >= Self.notable && ![.small, .unknown].contains($0.owner) }.max { weight(Change($0.owner, $0.net)) < weight(Change($1.owner, $1.net)) }
            if let top, slow.map({ $0.owner == top.change.owner ? $0.net < top.change.bytes * 2 : $0.net < top.change.bytes * 3 }) ?? true { return .day(top.day, top.change.owner, top.change.bytes) }
            if let slow { return .slowly(slow.owner, slow.net, days: days) }
            // The towers show whole days, so a day that brought much is not passed over because nobody brought much of it.
            func net(_ pages: [Page]) -> Int64 { pages.reduce(0) { $0 + $1.added - $1.removed } }
            let known = measured(last: days, today: today), all = net(known)
            if all >= Self.notable {
                let best = known.map { (day: $0.day, bytes: net([$0])) }.max { ($0.bytes, $0.day) < ($1.bytes, $1.day) }
                if let best, best.bytes >= Self.notable, all < best.bytes * 3 { return .together(best.bytes, day: best.day, days: days) }
                return .together(all, day: nil, days: days)
            }
        }
        return .quiet
    }

    /// What has been cleaned away since explains nothing.
    private func stays(_ c: Change, since day: Int, in pages: [Page]) -> Bool {
        let gone = pages.filter { $0.day >= day }.flatMap(\.changes).reduce(0) { $1.owner == c.owner && $1.bytes < 0 ? $0 - $1.bytes : $0 }
        return gone * 2 < c.bytes
    }
}

// MARK: On the disk

extension DiskDiary {
    /// Kept next to the app's own files, on this Mac only.
    public static func file(in w: Workspace, id: String) -> URL { w.library.appending(path: "Application Support/\(id)/diary") }

    public static func load(_ file: URL) -> DiskDiary {
        guard let packed = try? Data(contentsOf: file) as NSData, let data = try? packed.decompressed(using: .lzfse) as Data,
              let diary = try? PropertyListDecoder().decode(DiskDiary.self, from: data) else { return DiskDiary() }
        return diary
    }
    public func save(_ file: URL) throws {
        let coder = PropertyListEncoder()
        coder.outputFormat = .binary
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (coder.encode(self) as NSData).compressed(using: .lzfse).write(to: file, options: .atomic)
    }

    /// The app, the menu bar and the daily look may all want to write. Whoever comes second leaves it to the first.
    public static func alone<T>(_ file: URL, _ work: () async throws -> T) async rethrows -> T? {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let fd = Darwin.open(file.path + ".lock", O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return nil }
        // A program being started at this moment has a copy of it for an instant, so closing alone would not free it.
        defer { flock(fd, LOCK_UN); close(fd) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { return nil }
        return try await work()
    }
}
