import Foundation

/// Whoever says "50 GB kerak" is about to put 50 GB there. A Mac filled to the brim cannot update itself and slows down,
/// so what it keeps for itself is reached for as well, and the answer looks past the figure that was said.
public struct RoomGoal: Sendable, Equatable {
    /// What they will fill. The rest of what should be free belongs to the Mac.
    public let want: Int64, reserve: Int64
    public var whole: Int64 { want + reserve }
    public init(want: Int64, reserve: Int64) { self.want = want; self.reserve = reserve }

    /// Updates are unpacked there, and memory that does not fit is moved there. A round figure, larger on a larger disk.
    public static func reserve(of total: Int64) -> Int64 {
        let five: Int64 = 5_000_000_000
        return min(50_000_000_000, max(15_000_000_000, (total / 40 + five / 2) / five * five))
    }
    /// They said how much, or only that it is full: then as much again as the Mac needs lets everybody breathe.
    static func of(_ want: Int64?, _ disk: DiskSpace) -> RoomGoal? {
        let own = reserve(of: disk.total)
        if let want { return RoomGoal(want: want, reserve: own) }
        return disk.free < own * 2 ? RoomGoal(want: own, reserve: own) : nil
    }
    /// What the AI thinks should be free in the end, told apart the same way. nil when it is no figure to go by.
    static func of(gigabytes: Double, _ disk: DiskSpace) -> RoomGoal? {
        guard gigabytes.isFinite, gigabytes >= 1, gigabytes * 1e9 < Double(disk.total) else { return nil }
        let whole = Int64(gigabytes * 1e9), own = reserve(of: disk.total)
        return RoomGoal(want: max(0, whole - own), reserve: min(whole, own))
    }
    /// A hair less than the whole is as good: the Mac's own share is a round figure anyway.
    public func isMet(_ free: Int64, adding more: Int64 = 0) -> Bool { free + more >= whole - max(0, whole - free) / 30 }
    /// The large words over a plan: what it really comes to, never only what was hoped for. The line under them counts what is ticked, and so do they;
    /// only whether it can be reached at all goes by everything the plan offers.
    public func headline(_ free: Int64, ticked: Int64, of offered: Int64) -> String {
        if isMet(free, adding: max(offered, ticked)) { return tr("\(Language.current.size(whole)) böş joy qiliş mumkin") }
        if want > 0, free + ticked >= want { return tr("\(Language.current.size(want)) uçun yetarli, macOS uçun kam qoladi") }
        return tr("Böş joy \(Language.current.size(free + ticked)) böladi, \(Language.current.size(want > 0 ? want : whole)) uçun yetarli emas")
    }
    /// What the large words rest on.
    public func detail(_ free: Int64, ticked: Int64, of offered: Int64) -> String {
        let l = Language.current
        if isMet(free, adding: max(offered, ticked)) { return tr("\(l.size(want)) siz uçun, \(l.size(reserve)) macOS uçun. Böş joy qolmasa, Mac sekinlaşadi va yangilanmaydi.") }
        if free + ticked >= want { return tr("Keyin \(l.size(free + ticked - want)) böş qoladi, macOS uçun \(l.size(reserve)) kerak.") }
        return offered > ticked ? tr("Yana \(l.size(offered - ticked)) fayl orasidan tanlaş mumkin.") : tr("Qolgan joyni “Disk orbitasi” sahifasidan tanlab böşatiş mumkin.")
    }
    /// The larger of two, for when somebody who knows the world thinks the work takes more.
    public func atLeast(_ other: RoomGoal?) -> RoomGoal { other.map { $0.whole > whole ? $0 : self } ?? self }
    /// A new macOS is loaded, unpacked and put in place beside the old one.
    static let update: Int64 = 20_000_000_000
}

/// One decision for the person, however many files hang on it.
public struct Choice: Sendable {
    public let items: [CleanItem]
    /// nil when no list calls it needless: it is only large and has not been touched for weeks.
    public let reason: Reason?
    let size: Int64
    /// How lightly it is made: a spent installer goes without a thought, a chat does not come back.
    let ease: Double

    /// Hundreds of rows are no answer. The fewest and the lightest decisions that open `gap`, and nothing that is not needed for it.
    static func fewest(_ all: [Choice], for gap: Int64) -> [Choice] {
        // The gap has the Mac's own room in it, so a hair less is as good.
        let enough = gap - gap / 30
        guard enough > 0 else { return [] }
        func cost(_ c: [Choice]) -> Double { c.reduce(0) { $0 + 1 / $1.ease } + 0.15 * Double(sum(c)) / Double(enough) }
        var best: [Choice]?
        func weigh(_ c: [Choice]) { if sum(c) >= enough, best.map({ cost(c) < cost($0) }) ?? true { best = c } }
        let byUse = all.sorted { Double($0.size) * $0.ease > Double($1.size) * $1.ease }
        for order in [byUse, all.sorted { ($0.ease, $0.size) > ($1.ease, $1.size) }] {
            var taken: [Choice] = [], more: Int64 = 0
            for c in order where more < enough { taken.append(c); more += c.size }
            // What was taken first may not be needed any more.
            for c in taken.sorted(by: { ($0.ease, $0.size) < ($1.ease, $1.size) }) where more - c.size >= enough {
                more -= c.size
                taken.removeAll { $0.items.first?.id == c.items.first?.id }
            }
            weigh(taken)
        }
        for c in all where c.size >= enough { weigh([c]) }
        return best ?? Array(byUse.prefix(8))
    }
    static func sum(_ all: [Choice]) -> Int64 { all.reduce(0) { $0 + $1.size } }

    static func of(_ s: Finding.Source, now: Date) -> [Choice] {
        var out = s.items.compactMap { i -> Choice? in
            let reason = Reason.of(i)
            // Whatever is meant to lie untouched, like a backup, is never brought up.
            guard i.verdict == .review, i.size >= 50_000_000, !Backups.holds(i), i.inside == nil, !isFreshBuild(i, now), let ease = reason.map(ease) ?? idle(i, now) else { return nil }
            return Choice(items: [i], reason: reason, size: i.size, ease: ease)
        }
        for a in s.apps where !Backups.holds(a) && !s.running.contains(where: { $0.lowercased() == a.bundleID.lowercased() }) {
            // The memory of an app that is gone is never proposed: somebody may put the app in again and look for it.
            // Nor what macOS asks the password for: that belongs to the page of apps, where it is told beforehand.
            let rows = a.parts.filter { !$0.asksPassword }
            if !rows.isEmpty, let r = Reason.of(a, now: now) { out.append(Choice(items: rows, reason: r, size: Finding.sum(rows), ease: ease(r))) }
        }
        return out.sorted { $0.size > $1.size }
    }
    /// To build it all again takes hours, and a project in use needs it tomorrow.
    private static func isFreshBuild(_ i: CleanItem, _ now: Date) -> Bool {
        let isBuild = switch i.kind { case .largeFile: i.group == LargeFileScanner.builds; case .buildCache: ToolParts.isBuildFolder(i.url); default: false }
        return isBuild && now.timeIntervalSince(i.lastUsed ?? now) < 30 * 86_400
    }
    private static func ease(_ r: Reason) -> Double {
        switch r {
        case .installers, .deadSimulators, .copies, .orphans: 3
        case .recordings, .untouched, .halfYear: 2
        case .chats: 0.7
        default: 1
        }
    }

    /// No list calls it needless, yet it is large and nobody has touched it for weeks: something fetched or filmed once.
    private static func idle(_ i: CleanItem, _ now: Date) -> Double? {
        guard i.kind == .largeFile, i.size >= 1_000_000_000, let used = i.lastUsed else { return nil }
        let days = now.timeIntervalSince(used) / 86_400
        guard days >= 30, days < 3650, fetched.contains(i.url.pathExtension.lowercased()) else { return nil }
        return isTakeout(i.url) ? 2.5 : 1 + min(1, days / 365)
    }
    private static let fetched: Set<String> = ["zip", "7z", "rar", "dmg", "iso", "xip", "pkg", "ipsw", "mov", "mp4", "m4v", "mkv", "avi", "webm"]
    static func isTakeout(_ url: URL) -> Bool { url.lastPathComponent.lowercased().prefixMatch(of: /takeout-[0-9]{8}t[0-9]{6}z/) != nil }
}

extension CleanItem {
    /// What Google packs when somebody asks for their data. The originals stay with Google for as long as the account does.
    public var isTakeout: Bool { Choice.isTakeout(url) }
}
