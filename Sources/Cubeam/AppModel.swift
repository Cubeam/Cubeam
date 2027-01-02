import AppKit
import CubeamCore
import Observation
import SwiftUI

enum Section: String, CaseIterable, Identifiable {
    case search, assistant, home, agents, developer, junk, large, copies, apps, freezer, map, history
    var id: String { rawValue }

    /// The rows of the sidebar. Two screens that answer the same question share one row and are switched at the top.
    static let everyday: [Section] = [.search, .assistant, .home, .junk, .large, .apps, .map]
    static let forDevelopers: [Section] = [.agents, .developer, .freezer]
    var isForDevelopers: Bool { Self.forDevelopers.contains(self) }
    var row: Section {
        switch self {
        case .copies: .large
        case .history: .map
        default: self
        }
    }
    var rowTitle: String { self == .map ? tr("Disk") : title }
    /// Where to look for more room when this one had nothing.
    var next: Section? {
        switch self {
        case .junk, .agents: .large
        case .large: .copies
        case .copies: .apps
        case .developer: .freezer
        case .home, .apps, .freezer: .map
        case .search, .assistant, .map, .history: nil
        }
    }

    var title: String {
        switch self {
        case .search: tr("Qidiruv")
        case .assistant: tr("Yordamçi")
        case .home: tr("Boş sahifa")
        case .agents: tr("AI agentlar")
        case .developer: tr("Dasturçi axlati")
        case .junk: tr("Keraksiz fayllar")
        case .large: tr("Katta fayllar")
        case .copies: tr("Bir xil fayllar")
        case .apps: tr("Ilovalar")
        case .freezer: tr("Muzlatgiç")
        case .map: tr("Disk orbitasi")
        case .history: tr("Disk tarixi")
        }
    }
    var symbol: String {
        switch self {
        case .search: "magnifyingglass"
        case .assistant: "text.bubble"
        case .home: "cube"
        case .agents: "arrow.triangle.branch"
        case .developer: "hammer"
        case .junk: "wind"
        case .large: "square.stack.3d.up"
        case .copies: "square.on.square"
        case .apps: "square.grid.2x2"
        case .freezer: "snowflake"
        case .map: "chart.pie"
        case .history: "calendar"
        }
    }
}

enum Phase: Equatable { case intro, scanning, results, cleaning, done }

struct Outcome: Equatable {
    var removed: [Removed] = []
    var failures: [RemovalFailure] = []
    var erased = false
    /// Left in the Trash by an earlier clean-up, and only its erasing is shown here.
    var isOld = false
    /// Ended by the person before all of it was done.
    var wasStopped: Bool { left > 0 }
    /// How many it had not come to.
    var left = 0
    /// Of those moved to the Trash, the ones no longer in it.
    var gone: Set<String> = []
    /// Asked for room: what comes back by itself is erased from the Trash without another question. The rest waits there for one.
    var isForGood = false
    /// Free space before the erasing and after it, as macOS counts it.
    var room: ClosedSpace?
    struct ClosedSpace: Equatable { var before: Int64, after: Int64; var gained: Int64 { after - before } }
    /// Of what was erased, what a snapshot of the disk keeps.
    var held: [HeldRoom] = []
    /// Of what still lies in the Trash, how much had gone when the erasing was stopped.
    var cut: Int64 = 0
    /// What the apps that went have left behind, and why.
    var stayed: [Staying] = []
    /// Every place of the apps that went was looked into once more, and nothing is there.
    var isAllGone: Bool { emptied > 0 && emptied == lookedInto && back == 0 }
    /// Apps that went, and those of them whose places were really read and hold nothing.
    var lookedInto = 0, emptied = 0
    /// Worth a word: a few megabytes among many are not.
    var tellsHeld: Bool { held.bytes >= max(50_000_000, cleared / 10) }
    var bytes: Int64 { removed.reduce(0) { $0 + $1.item.size } }
    /// Of those, what is really away and does not wait in the Trash.
    var cleared: Int64 { trashed.reduce(bytes + cut) { $0 - $1.item.size } }
    /// Of those, what lay in the Trash and has been erased from it.
    var moved: Int64 { removed.reduce(cut) { $1.trashed != nil && gone.contains($1.item.id) ? $0 + $1.item.size : $0 } }
    /// macOS really counts more room, and about as much as was erased. A few megabytes more come and go by themselves.
    /// Whoever asked for room hears the measured figure itself, so there a part of it is worth telling too.
    var hasMadeRoom: Bool { room.map { $0.gained > 0 && $0.gained >= (isForGood ? cleared / 10 : moved / 2) } ?? false }
    /// How many the person has taken back out of the Trash since. They are not among the removed any more.
    var back = 0
    /// Of what is really away, what programs make anew.
    var growsBack: Int64 { removed.reduce(0) { ($1.trashed == nil || gone.contains($1.item.id)) && [.caches, .logs, .scratch].contains(Reason.of($1.item)) ? $0 + $1.item.size : $0 } }
    /// A service of an app that went runs on until the Mac is started anew.
    var hasService: Bool { removed.contains { $0.stillRuns || $0.innerRuns } }
    /// It lies inside the app, so it is surely over only when the app has left the Trash too.
    var hasInnerService: Bool { removed.contains(where: \.innerRuns) }
    /// What can still be taken back.
    var trashed: [Removed] { removed.filter { $0.trashed != nil && !gone.contains($0.item.id) } }
}

extension ListOrder {
    var title: String {
        switch column {
        case .size: isReversed ? tr("Kiçigi oldin") : tr("Kattasi oldin")
        case .date: isReversed ? tr("Yangisi oldin") : tr("Eskisi oldin")
        case .name: isReversed ? tr("Nomi böyiça, oxiridan") : tr("Nomi böyiça")
        }
    }
    static func of(_ s: Section) -> [Column] {
        switch s {
        case .large, .agents, .developer, .copies, .apps, .freezer: [.size, .date, .name]
        // Caches are written to all the time, so there a date says nothing. Nor has a folder of the disk one.
        case .junk, .map: [.size, .name]
        default: []
        }
    }
}

/// One group of rows, already sorted, so views never sort while drawing.
struct RowGroup: Identifiable, Equatable {
    var id: Phrase { title }
    var title: Phrase
    var items: [CleanItem]
    var size: Int64
    /// Only for files saved more than once.
    var sets: [CopySet] = []
    /// What the button in the group's header ticks: safe rows, simulators that can no longer be opened, logs of helper agents, or all copies but one.
    var quick: [CleanItem] { !sets.isEmpty ? sets.flatMap(\.extras) : items.filter { $0.verdict == .safe || ([DeveloperScanner.deadSimulators, AgentScanner.helpers].contains(title) && $0.verdict == .review) } }
    /// Caches listed under their own worktree are not counted apart.
    var count: Int {
        if !sets.isEmpty { return sets.count }
        let ids = Set(items.map(\.id))
        return items.count { $0.parentID.map(ids.contains) != true }
    }
}

/// What could go for one reason. The things are in the order of the list.
struct Pile: Identifiable, Equatable {
    let id: Reason
    var items: [CleanItem] = []
    var apps: [InstalledApp] = []
    var size: Int64 = 0
    /// As much as there was when the list was read. It decides the place of the piece.
    var whole: Int64 = 0
    /// How many of them are ticked, and how much that is.
    var ticked = 0, tickedSize: Int64 = 0
    var isEmpty: Bool { items.isEmpty }
}

@MainActor @Observable
final class SectionModel: Identifiable {
    let section: Section
    var phase = Phase.intro
    var progress = ScanProgress()
    /// When its list was read last, today or before the app was closed. nil when it never was.
    var readAt: Date?
    /// The first reading was stopped halfway, and this is what it had found by then.
    var isPartial = false
    /// What the reading under way has found. `items` stay as they were until it is over.
    var arrivals = Arrivals() { didSet { arrived += 1 } }
    /// Goes up with them, as `stamp` does with the rows.
    private(set) var arrived = 0
    /// Apps are only counted meanwhile: what one of them leaves behind is known when all have been read, so none can be ticked before.
    var appsSeen = 0
    func arrive(_ new: [CleanItem]) { arrivals.add(new, old: items, ticks: selection) }
    private(set) var groups: [RowGroup] = []
    private(set) var apps: [InstalledApp] = []
    private(set) var found: Int64 = 0
    private(set) var selectedSize: Int64 = 0
    var order: ListOrder {
        didSet {
            guard order != oldValue else { return }
            UserDefaults.standard.set(order.word, forKey: "order." + section.rawValue)
            layOut()
        }
    }
    /// The file being looked at without opening it.
    var shown: URL?
    /// False when there is nothing to look at but a folder.
    func look(_ id: String) -> Bool {
        guard let item = items.first(where: { $0.id == id }), item.canBeSeen else { return false }
        shown = item.url
        return true
    }
    private(set) var items: [CleanItem] = []
    /// By the reasons why they could go. A reason keeps its place until the list is read anew, also when nothing is left of it.
    private(set) var piles: [Pile] = []
    /// What has no reason to go.
    private(set) var rest = Rest()
    struct Rest: Equatable { var items: [CleanItem] = [], apps: [InstalledApp] = [], size: Int64 = 0 }
    /// Goes up when the rows change, so that whoever arranges them knows when to do it again.
    private(set) var stamp = 0
    /// Files told of on another list, where more is known about them.
    @ObservationIgnored private(set) var elsewhere: Set<String> = []
    /// Their ticks go with them.
    func leaveOut(_ ids: Set<String>) -> Set<String> {
        guard ids != elsewhere else { return [] }
        elsewhere = ids
        let ticks = selection.intersection(ids)
        if !ticks.isEmpty { selection.subtract(ticks) }
        sort()
        return ticks
    }
    /// Told when the files of this list are others than before.
    @ObservationIgnored var arranged: ((SectionModel) -> Void)?
    var selection: Set<String> = [] { didSet { ticks += 1; recount(); if !arrivals.isEmpty { arrivals.weigh(items, selection) } } }
    /// Goes up with every tick, as `stamp` does with the rows.
    private(set) var ticks = 0
    /// What the cube shows of this list, see `AppModel.sums`.
    @ObservationIgnored var sums: (key: CubeSums.Key, sums: CubeSums)?
    var outcome = Outcome()
    var notice: Phrase?
    /// There while things from here are being moved to the Trash or erased from it.
    var meter: EraseMeter? {
        get { _ = beat; return counting }
        set {
            counting = newValue
            pulse?.cancel()
            pulse = newValue == nil ? nil : Task { [weak self] in
                while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(200)); self?.beat &+= 1 }
            }
        }
    }
    var isErasing: Bool { phase == .done && counting != nil }
    /// The work writes into its meter without telling the screen, so whoever shows it asks again a few times a second.
    private var counting: EraseMeter?
    private var beat = 0
    @ObservationIgnored private var pulse: Task<Void, Never>?
    /// The cleaning under way goes on with erasing by itself, see `makeRoom`.
    var isForGood = false
    /// While what was cleaned is on its way back.
    var isReturning = false
    /// Apps whose leftovers are shown, and copied files shown with all their places.
    private(set) var unfolded: Set<String> = []
    func unfold(_ id: String, _ on: Bool) {
        withAnimation(.snappy(duration: 0.28)) { if on { unfolded.insert(id) } else { unfolded.remove(id) } }
    }
    /// The folder somebody came for from the map or the history.
    private(set) var spot: URL?
    func look(at folder: URL?) {
        guard spot != folder else { return }
        spot = folder
        layOut()
    }
    func isAtSpot(_ item: CleanItem) -> Bool {
        guard let spot = spot?.path else { return false }
        return item.url.path == spot || item.url.path.hasPrefix(spot + "/") || spot.hasPrefix(item.url.path + "/")
    }
    /// Its name, when nothing in the list is from there.
    var missed: String? { spot.flatMap { s in items.contains(where: isAtSpot) ? nil : s.lastPathComponent } }
    /// Told after every tick a person sets or takes back.
    @ObservationIgnored var ticked: ((SectionModel) -> Void)?
    /// Takes over the ticks of the things both lists have.
    func follow(_ other: SectionModel) {
        let shared = Set(items.map(\.id)).intersection(other.items.map(\.id)), on = shared.intersection(other.selection), added = on.subtracting(selection)
        var next = selection.subtracting(shared).union(on)
        // Here too either the whole worktree goes or only its caches.
        for item in items where added.contains(item.id) {
            if let parent = item.parentID { next.remove(parent) } else { next.subtract(items.lazy.filter { $0.parentID == item.id }.map(\.id)) }
        }
        if next != selection { selection = next }
    }
    /// The row the arrow keys are at.
    func press(_ id: String) { press(id, among: nil) }
    /// `among`: the rows of a sheet that shows only some of the list.
    func press(_ id: String, among: Set<String>?) {
        if let app = apps.first(where: { $0.id == id }) { toggle(app, among: among) } else if let item = items.first(where: { $0.id == id }) { toggle(item) }
    }
    @ObservationIgnored var task: Task<Void, Never>?

    init(_ section: Section) {
        self.section = section
        order = UserDefaults.standard.string(forKey: "order." + section.rawValue).flatMap(ListOrder.init(word:)).flatMap { ListOrder.of(section).contains($0.column) ? $0 : nil } ?? .size
    }

    /// `keeping` replaces the usual preselection: in search a tick is the one of the section the thing is from.
    func show(_ items: [CleanItem], apps: [InstalledApp] = [], keeping: Set<String>? = nil, isFresh: Bool = true) {
        if isFresh { piles = [] }
        if section == .copies { arrange(items); return }
        self.items = items
        self.apps = apps
        found = Self.total(items)
        layOut()
        selection = keeping.map { $0.intersection(items.map(\.id)) } ?? Set(items.lazy.filter(\.preselected).map(\.id))
    }

    /// Shares everything out among its reasons, in the order the rows stand in.
    private func sort() {
        guard ![.search, .assistant, .home].contains(section) else { return }
        var piles = piles.map { Pile(id: $0.id, whole: $0.whole) }, rest = Rest(), known = Dictionary(uniqueKeysWithValues: piles.enumerated().map { ($1.id, $0) })
        let isFresh = piles.isEmpty
        func add(_ r: Reason?, _ items: [CleanItem], app: InstalledApp? = nil, size: Int64) {
            guard let r else {
                rest.items += items
                if let app { rest.apps.append(app) }
                rest.size += size
                return
            }
            let i = known[r] ?? piles.count
            if i == piles.count { piles.append(Pile(id: r)); known[r] = i }
            piles[i].items += items
            if let app { piles[i].apps.append(app) }
            piles[i].size += size
        }
        switch section {
        case .apps: for a in apps { add(Reason.of(a), [a.app] + a.leftovers, app: a, size: a.total) }
        case .copies:
            let extras = groups.flatMap(\.sets).flatMap(\.extras)
            if !extras.isEmpty || known[.copies] != nil { add(.copies, extras, size: found) }
        default:
            // What goes with its worktree is not told of twice, and a cache of one that stays is taken off its size.
            let gone = Set(items.lazy.filter { Reason.of($0) == .finished }.map(\.id)), ids = Set(items.map(\.id))
            var taken: Int64 = 0
            for item in order.sorted(items) where !elsewhere.contains(item.id) {
                if let parent = item.parentID, ids.contains(parent) {
                    guard !gone.contains(parent) else { continue }
                    taken += item.size
                }
                add(Reason.of(item), [item], size: item.size)
            }
            rest.size = max(0, rest.size - taken)
        }
        // The largest is the nearest to the eye. After that nothing changes its place.
        if isFresh { piles.sort { $0.size > $1.size } }
        for i in piles.indices where piles[i].whole == 0 { piles[i].whole = piles[i].size }
        self.piles = piles
        self.rest = rest
        stamp += 1
        count()
    }
    private func count() {
        var piles = piles
        for i in piles.indices {
            (piles[i].ticked, piles[i].tickedSize) = (0, 0)
            for item in Ticks.going(piles[i].items, selection, with: apps) { piles[i].ticked += 1; piles[i].tickedSize += item.size }
        }
        if piles != self.piles { self.piles = piles }
    }
    /// Everything of one reason, or none of it when all of it is ticked already.
    func toggle(_ pile: Pile) { toggle(pile.items.lazy.filter { !$0.needsOwnTick }.map(\.id)) }
    func toggle(_ ids: [String]) { tick(ids, !ids.allSatisfy(selection.contains)) }
    func tick(_ ids: [String], _ on: Bool) {
        if !on { selection.subtract(ids) } else {
            // Either the whole worktree goes or only its caches, never both.
            let own = Set(ids)
            selection = selection.union(ids).subtracting(items.compactMap { own.contains($0.id) ? $0.parentID : nil }).subtracting(items.lazy.filter { $0.parentID.map(own.contains) == true }.map(\.id))
        }
        ticked?(self)
    }

    /// Puts the rows in order. Ticks are not touched.
    private func layOut() {
        defer { sort() }
        if section == .copies {
            groups = groups.map { g in
                var g = g
                g.sets = order.sorted(g.sets) { ($0.size, $0.kept.lastUsed, $0.kept.name) }
                return g
            }
            return
        }
        apps = order.sorted(apps)
        let found = items.filter(isAtSpot)
        // When everything is from there, the usual groups say more.
        let first = found.count < items.count ? Set(found.map(\.id)) : []
        if !first.isEmpty {
            let wanted = { (a: InstalledApp) in first.contains(a.id) || a.leftovers.contains { first.contains($0.id) } }
            apps = apps.filter(wanted) + apps.filter { !wanted($0) }
        }
        groups = Dictionary(grouping: items.filter { !first.contains($0.id) }, by: { section == .large ? FileSort.of($0.url).title : $0.group })
            .map { RowGroup(title: $0, items: order.sorted($1), size: Self.total($1)) }
            .sorted { $0.size > $1.size }
        // Much here is the person's own choice, so what is already ticked comes first.
        if section == .developer || section == .agents { groups = groups.filter { $0.items.contains(where: \.preselected) } + groups.filter { !$0.items.contains(where: \.preselected) } }
        if !first.isEmpty, let spot { groups.insert(RowGroup(title: "Tanlangan papka: \(spot.lastPathComponent)", items: order.sorted(found), size: Self.total(found)), at: 0) }
    }

    /// The list was read anew. What was ticked or unticked by hand stays so.
    func renew(_ fresh: [CleanItem], apps: [InstalledApp] = []) {
        let old = selection, (ticked, lost) = Ticks.carry(old, from: items, to: fresh)
        show(fresh, apps: apps)
        if section != .copies { selection = ticked }
        let gone = section == .copies ? old.subtracting(selection).count : lost
        notice = gone > 0 ? "Tanlangan fayllardan \(gone) tasi öçirilgan yoki özgargan" : nil
    }

    /// Which copy the person chose to keep, by set.
    @ObservationIgnored private var kept: [String: String] = [:]

    /// Nothing is ever ticked by itself here.
    private func arrange(_ items: [CleanItem]) {
        let sets = CopySet.make(items, keeping: kept), valid = Set(sets.map(\.id))
        self.items = items.filter { if case .copy(let t) = $0.kind { valid.contains(t.set) } else { false } }
        found = sets.reduce(0) { $0 + $1.size }
        groups = CopyScanner.order.compactMap { title in
            let own = sets.filter { $0.kept.group == title }
            return own.isEmpty ? nil : RowGroup(title: title, items: own.flatMap { [$0.kept] + $0.extras }, size: own.reduce(0) { $0 + $1.size }, sets: own)
        }
        layOut()
        selection = selection.intersection(sets.flatMap { $0.extras.map(\.id) })
        arranged?(self)
    }

    /// Another copy stays instead. If all the rest were to go, the one kept so far goes with them.
    func keep(_ item: CleanItem, in set: CopySet) {
        guard set.canSwap else { return }
        let all = set.extras.allSatisfy { selection.contains($0.id) }
        kept[set.id] = item.id
        var next = selection
        next.remove(item.id)
        arrange(items)
        if all { next.insert(set.kept.id) }
        selection = next
    }

    /// A cache is already part of its worktree's size when both are listed.
    static func total(_ items: [CleanItem]) -> Int64 {
        let ids = Set(items.map(\.id))
        return items.reduce(0) { $1.parentID.map(ids.contains) == true ? $0 : $0 + $1.size }
    }

    var selected: [CleanItem] { Ticks.going(items, selection, with: apps) }
    func isFree(_ item: CleanItem) -> Bool { Ticks.isFree(item, selection, with: apps) }
    /// Ticked, and it would really go.
    func isGoing(_ item: CleanItem) -> Bool { selection.contains(item.id) && isFree(item) }

    func toggle(_ item: CleanItem) {
        guard item.verdict != .blocked, isFree(item) else { return }
        if section == .copies, !groups.contains(where: { $0.sets.contains { $0.extras.contains { $0.id == item.id } } }) { return }
        var next = selection
        if next.remove(item.id) == nil {
            next.insert(item.id)
            // Either the whole worktree goes or only its caches, never both.
            if let parent = item.parentID { next.remove(parent) } else {
                next.subtract(items.lazy.filter { $0.parentID == item.id }.map(\.id))
            }
        }
        selection = next
        ticked?(self)
    }
    func toggle(_ app: InstalledApp, among: Set<String>? = nil) {
        guard app.app.verdict != .blocked else { return }
        selection = Ticks.turned(app, in: selection, among: among)
        ticked?(self)
    }
    /// The group tick never touches a row that needs a look of its own.
    func toggleQuick(in group: RowGroup) {
        let ids = group.quick.map(\.id)
        if ids.allSatisfy(selection.contains) { selection.subtract(ids) } else {
            selection = selection.union(ids).subtracting(group.items.compactMap(\.parentID))
        }
        ticked?(self)
    }
    /// The same rows, some of them as they stand now. Ticks and order of the groups are kept.
    func change(_ new: [CleanItem]) {
        let new = Dictionary(new.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        guard items.contains(where: { new[$0.id] != nil }) else { return }
        show(items.map { new[$0.id] ?? $0 }, apps: apps, keeping: selection, isFresh: false)
    }
    func drop(_ ids: Set<String>) {
        // A large file goes with the worktree it lies in, whichever list that is on.
        let ids = ids.union(items.lazy.filter { $0.lies(in: ids) }.map(\.id))
        // A worktree that stays is smaller without its caches.
        var less: [String: Int64] = [:]
        for i in items where ids.contains(i.id) { if let parent = i.parentID { less[parent, default: 0] += i.size } }
        var left = items.filter { !ids.contains($0.id) && !($0.parentID.map(ids.contains) ?? false) }
        // What an app left and what did not go with it is told of on the page of the result. Without its app there is no row for it here.
        let alone = Set(apps.lazy.filter { ids.contains($0.id) }.flatMap(\.leftovers).map(\.id))
        if !alone.isEmpty { left.removeAll { alone.contains($0.id) } }
        // A cache that went as a cache is not among what its app keeps any more.
        left = left.compactMap { $0.without(ids, lyingIn: ids) }
        let now = Dictionary(left.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let rest = selection.intersection(left.map(\.id))
        if !less.isEmpty { for n in left.indices { if let gone = less[left[n].id] { left[n].size = max(0, left[n].size - gone) } } }
        show(left, apps: apps.compactMap { app in
            guard let own = now[app.app.id] else { return nil }
            var app = app
            app.app = own
            app.leftovers = app.leftovers.compactMap { now[$0.id] }
            return app
        }, isFresh: false)
        selection = section == .copies ? selection.intersection(rest) : rest
    }
    /// A list as it stood before a clean-up.
    struct Copy { let items: [CleanItem], apps: [InstalledApp], selection: Set<String> }
    var copy: Copy { .init(items: items, apps: apps, selection: selection) }
    /// With the ticks as they were. What did not come back stays away.
    func takeBack(_ old: Copy, without lost: Set<String>) {
        show(old.items, apps: old.apps, isFresh: false)
        selection = old.selection
        if !lost.isEmpty { drop(lost) }
    }
    private func recount() {
        selectedSize = selected.reduce(0) { $0 + $1.size }
        if !piles.isEmpty { count() }
    }
}

@MainActor @Observable
final class AppModel {
    let workspace: Workspace
    @ObservationIgnored let git = Git.locate()
    let sections: [Section: SectionModel]
    var current: Section = .home {
        didSet {
            if oldValue != current { inside.enter(current, forFolder: self[current].spot != nil) }
            // The folder somebody came for is on top only until they leave.
            if oldValue != current { self[oldValue].look(at: nil); lookAtSnapshots() }
            // A notification, an address or a menu leads somewhere, and the page of a new version gives way.
            updates.leave()
        }
    }
    /// Nobody has opened Cubeam on this Mac before.
    let isNew = UserDefaults.standard.bool(forKey: LanguageChoice.due)
    var disk: DiskSpace? { didSet { map.free = disk?.free } }
    private(set) var fullAccess = true
    /// macOS refuses. Not the same as not having it: where nothing can be known, nobody is asked for anything.
    private(set) var asksForAccess = false
    /// The big button of the list on screen.
    var cleaning: CleanCommand?
    /// "Umumiy" is the cube.
    var isAtCube: Bool { current == .home && !updates.isShown }
    /// One of its pieces is open.
    var isInside: Bool { !updates.isShown && current != .history && CubePart(current) != nil }
    let inside = InsideModel()
    let search = SearchModel()
    let map = MapModel()
    let history = HistoryModel()
    let assistant = AssistantModel()
    let freezer = FreezerModel()
    let feedback = FeedbackModel()
    let updates = Updates()
    /// The parts the home page still waits for. What they have found so far is told and can be cleaned already, see `SectionModel.arrivals`.
    private(set) var awaited: Set<Section> = []
    /// Goes on while the page cleans or shows what came of it, so it is not the task of the page.
    @ObservationIgnored private var homeLook: Task<Void, Never>?
    /// Parts read at least once since the app opened.
    private(set) var read: Set<Section> = []
    /// Clean-ups, erasures and freezings under way. The app must not quit or restart for an update until this is zero.
    private(set) var working = 0
    @ObservationIgnored private var activity: NSObjectProtocol?
    /// Called once, when nothing is under way any more.
    @ObservationIgnored var whenFree: (() -> Void)?
    /// The settings window cleans finished worktrees by itself, and is told here to stop after the one under way.
    @ObservationIgnored var stopFinished: (() -> Void)?
    func beginWork() {
        // Neither sleep nor a quick log-out in the middle of it.
        if working == 0 { activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .suddenTerminationDisabled], reason: "Working on files") }
        working += 1
    }
    func endWork() {
        working -= 1
        guard working == 0 else { return }
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        let next = whenFree
        whenFree = nil
        next?()
    }
    /// What is under way is finished, the rest stays where it is.
    func stopWork() {
        for m in sections.values { m.meter?.stop() }
        freezer.stop()
        stopFinished?()
    }

    init() {
        #if DEBUG
        // A pretend Mac for trying the app without touching real files.
        if let path = ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] {
            var pretend = Workspace.sandbox(URL(filePath: path))
            // Pretend files, but the Trash of macOS itself: `CUBEAM_REAL_TRASH=1`.
            if ProcessInfo.processInfo.environment["CUBEAM_REAL_TRASH"] != nil { pretend.trashOverride = nil }
            workspace = pretend
        } else { workspace = .live }
        #else
        workspace = .live
        #endif
        sections = Dictionary(uniqueKeysWithValues: Section.allCases.map { ($0, SectionModel($0)) })
        self[.search].phase = .intro
        search.workspace = workspace
        for s in Self.sharing + [.search] { self[s].ticked = { [weak self] in self?.share($0) } }
        // A file saved more than once is told of there, and not a second time among the large ones.
        self[.copies].arranged = { [weak self] copies in
            guard let ticks = self?[.large].leaveOut(Set(copies.groups.flatMap(\.sets).flatMap(\.extras).map(\.id))), !ticks.isEmpty else { return }
            copies.selection.formUnion(ticks)
        }
        search.elsewhere = { [weak self] in
            guard let self else { return ([], []) }
            return (Set(Self.sharing.flatMap { self[$0].items.map(\.id) }), Self.sharing.reduce(into: []) { $0.formUnion(self[$1].selection) })
        }
        assistant.app = self
        updates.isAppBusy = { [weak self] in (self?.working ?? 0) > 0 }
        updates.settle = { [weak self] in if let self, current != .home { current = .home } }
        ledger = TrashLedger.load(in: workspace, id: BarControl.mainID)
        Task { await listTheUnlisted() }
        // macOS tells of every program that comes or goes this way, also of one without a window.
        openWatch = NSWorkspace.shared.observe(\.runningApplications, options: [.initial]) { [weak self] _, _ in
            Task { @MainActor in self?.lookAtOpenApps() }
        }
        refresh()
        Task { await openHistory() }
        Task { await openLooks(); freeRows() }
    }

    subscript(_ s: Section) -> SectionModel { sections[s]! }

    // MARK: Language

    private(set) var language = Language.current
    func speak(_ language: Language) {
        guard language != self.language else { return }
        LanguageChoice.choose(language)
        self.language = language
        MenuWords.shared.soon()
        BarControl.tellChanged()
        // The labels under the sentence were worded when it was read.
        ask(search.text)
    }
    private(set) var look = LookChoice.current
    /// Every window of the app follows at once, and the panel in the menu bar, which is another program, is told.
    func wear(_ look: LookChoice) {
        guard look != self.look else { return }
        self.look = look
        LookChoice.current = look
        NSApp.appearance = look.appearance
        BarControl.tellChanged()
    }
    /// For menus, which are redrawn only when something they read from the model changes.
    func say(_ p: Phrase) -> String { p.text(in: language) }

    /// Sections for people who code are shown where there is a sign of it, or where the person asked for them.
    private(set) var showsDeveloper = true
    nonisolated static let developerKey = "developer.shown"
    func showDeveloper(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: Self.developerKey)
        lookForDeveloper()
        BarControl.tellChanged()
        if !on, current.isForDevelopers { current = .home }
    }
    private func lookForDeveloper() {
        let now = UserDefaults.standard.object(forKey: Self.developerKey) as? Bool ?? DeveloperScanner.isUsed(in: workspace)
        if showsDeveloper != now { showsDeveloper = now }
    }
    /// Something may still lead into a hidden section, such as a notification; then its row is there too.
    var rows: [Section] { Section.everyday + (showsDeveloper || current.isForDevelopers ? Section.forDevelopers : []) }

    /// What "Umumiy" and search read. Slow sections stay out of it.
    var parts: [Section] { [.junk, .large, .apps] + (showsDeveloper ? [.agents, .developer] : []) }
    /// Parts that preselect safe things, so "Umumiy" can clean them in one go.
    var safeParts: [Section] { [.junk] + (showsDeveloper ? [.agents, .developer] : []) }

    /// A click in the sidebar.
    func open(row: Section) {
        current = row
        self[current].look(at: nil)
    }
    /// From the map or the history: the section comes up with that very folder on top, read first if nobody has yet.
    func open(_ section: Section, at path: String) {
        let model = self[section]
        // Before the page appears: a list that changes its order while sliding in keeps the old one.
        model.look(at: URL(filePath: path))
        withAnimation(.spring(duration: 0.4, bounce: 0.12)) { if current == section { inside.enter(section, forFolder: true) } else { current = section } }
        if model.phase == .done, !model.isErasing, !model.isReturning { finish(section) }
        if model.phase == .intro, !isLooking(section) { scan(section) }
    }

    /// Free room changes by itself while the window stays open. One figure for every page, and nothing is drawn again while it reads the same.
    func lookAtRoom() {
        lookAtSnapshots()
        guard let now = DiskSpace.current(at: workspace.home), now.total != disk?.total || Format.size(now.free) != disk.map({ Format.size($0.free) }) else { return }
        disk = now
    }

    /// What this app has erased since it was opened and a snapshot keeps.
    @ObservationIgnored private var held: [HeldRoom] = []
    func keepInMind(_ new: HeldRoom) { held.append(new) }
    /// What there is to say about the free room beside the figure itself: what Finder calls it, and the snapshots. Only for the page of the disk and for a result that speaks of them.
    func lookAtSnapshots() {
        let speaking = sections.values.filter { !$0.outcome.held.isEmpty }
        guard openPart == .disk || !speaking.isEmpty else { return }
        let home = workspace.home
        Task {
            let (all, finder) = await Task.detached(priority: .utility) { (DiskSnapshot.all(at: home), DiskSpace.inFinder(at: home)) }.value
            held = held.still(in: all)
            for m in speaking where m.outcome.held != m.outcome.held.still(in: all) {
                // It has gone while the result was read, and its room is free now.
                m.outcome.held = m.outcome.held.still(in: all)
                if let before = m.outcome.room?.before, let now = DiskSpace.current(at: home)?.free { m.outcome.room = .init(before: before, after: now) }
            }
            map.look(at: all, held: held.bytes, finder: finder)
        }
    }

    func refresh() {
        freeRows()
        noticePanel()
        disk = DiskSpace.current(at: workspace.home)
        lookAtSnapshots()
        lookForDeveloper()
        if let disk { history.look(at: BarStore().history, total: disk.total) }
        lookIntoFreezer()
        lookAtAccess()
        lookIntoTrash()
    }

    /// The Trash may have been emptied in Finder while a finish screen waits, and then nothing is left to erase or to complain about.
    private func lookIntoTrash() {
        for (section, model) in sections where section != .freezer && model.phase == .done && !model.isErasing {
            let left = model.outcome.trashed, gone = left.filter(\.isGone)
            guard !gone.isEmpty else { continue }
            model.outcome.gone.formUnion(gone.map(\.item.id))
            model.notice = nil
            if gone.count == left.count { model.outcome.erased = true }
        }
        keepLedger()
        // An empty sheet would tell of 0 KB that Cubeam has erased.
        if let s = trashSheet, inTrash(s).isEmpty, goneForGood(s).isEmpty { trashSheet = nil }
    }

    @ObservationIgnored private var quickAt = BarStore().quickAt
    /// What the panel was last told it may take, and what of that is not ticked.
    @ObservationIgnored var toldItems: [String]?
    @ObservationIgnored private var isTaking = false
    /// The panel may have read the Mac, cleaned or set ticks meanwhile, and the lists here follow. False while that is under way: until then nothing new is written down for the panel.
    @discardableResult func noticePanel() -> Bool {
        guard !isTaking else { return false }
        guard !sections.values.contains(where: { $0.phase == .cleaning }) else { return true }
        guard let at = BarStore().quickAt, at != quickAt else { takeTicks(); return true }
        isTaking = true
        Task {
            await takeFromPanel()
            isTaking = false
            leaveNote()
        }
        return false
    }
    private func takeFromPanel() async {
        quickAt = BarStore().quickAt
        let folder = looksFolder, version = Self.version
        for section in parts {
            guard let look = await Task.detached(priority: .userInitiated, operation: { LastLook.load(section.rawValue, version: version, in: folder) }).value else { continue }
            let list = self[section]
            guard look.at > list.readAt ?? .distantPast, ![.cleaning, .scanning].contains(list.phase), filling[section] == nil else { continue }
            list.renew(look.items, apps: look.apps)
            list.readAt = look.at
            read.insert(section)
            if list.phase == .intro { list.phase = .results }
        }
        for (section, list) in sections where section != .search && list.phase != .cleaning && !list.items.isEmpty {
            let gone = Set(list.items.lazy.filter { QuickClean.hasGone($0) }.map(\.id))
            guard !gone.isEmpty else { continue }
            list.drop(gone)
            keepLook(section)
        }
        takeTicks()
        refreshSearch()
        map.isStale = true
    }
    /// A tick set or taken away in the panel stands here too. It is for all of one reason.
    private func takeTicks() {
        let store = BarStore()
        guard var note = store.junk, let ticks = note.ticks, !ticks.isEmpty else { return }
        for section in parts {
            var on: [String] = [], off: [String] = []
            for i in self[section].items { if let isOn = QuickList.key(i).flatMap({ ticks[$0] }) { if isOn { on.append(i.id) } else { off.append(i.id) } } }
            if !off.isEmpty { self[section].tick(off, false) }
            if !on.isEmpty { self[section].tick(on, true) }
        }
        note.ticks = nil
        store.junk = note
    }

    // MARK: What waits in the Trash

    /// Moved there by earlier clean-ups, and its page is closed.
    @ObservationIgnored private var ledger: [Removed] = []
    /// Those of them surely still there: they take up room until erased, and "Umumiy" says so.
    private(set) var waiting: [Removed] = []
    /// Whose sheet about the Trash is open: the page of a result, or `.home` also for what earlier clean-ups have left.
    var trashSheet: Section?
    var waitingSize: Int64 { waiting.reduce(0) { $0 + $1.item.size } }

    /// Written down at once: the app may be closed with a result page open.
    private func keepLedger() {
        ledger = TrashLedger.merged(ledger.filter { !$0.isGone })
        // The panel has a list of its own of what it moved, so that neither of the two writes over the other.
        let there = TrashLedger.merged(ledger.filter(\.isThere) + QuickClean.waiting(in: workspace, id: BarControl.mainID) + LeftDesk.waiting(in: workspace, id: BarControl.mainID))
        if waiting != there { withAnimation(.easeInOut(duration: 0.3)) { waiting = there } }
        let open = sections.values.filter { $0.section != .freezer && $0.phase == .done }.flatMap(\.outcome.trashed)
        TrashLedger.save(ledger + open, to: TrashLedger.file(in: workspace, id: BarControl.mainID))
    }

    /// Somebody took these away some day, and nobody has written down that they lie in the Trash. Until a move was finished just now they were not even there.
    private func listTheUnlisted() async {
        let w = workspace, git = git, known = ledger + waiting
        let (came, found) = await Task.detached {
            Remover(w, git: git, runningApps: { [] }).tidyRecords()
            let came = w.trashOverride == nil ? Asking.finishMoving() : []
            return (came.count, Asking.unlisted(came, in: w, known: known))
        }.value
        // Written down by a clean-up meanwhile.
        let listed = ledger + waiting + sections.values.flatMap(\.outcome.trashed), new = found.filter { r in !r.moves.contains { Asking.isListed($0.to, in: listed) } }
        if !new.isEmpty { ledger += new; keepLedger() }
        if came > 0, !found.isEmpty { await tell("Oldingi köçiriş yakunlandi. Savatda: \(found.prefix(min(3, came)).map(\.item.name).joined(separator: ", "))", on: self[.home], for: 120) }
    }

    /// Its own page on "Umumiy", with the progress and the result every erasing has. What was not chosen goes on waiting.
    func eraseWaiting(_ chosen: Set<String>) {
        let model = self[.home], removed = waiting.filter { chosen.contains($0.item.id) }
        guard [.intro, .results].contains(model.phase), !removed.isEmpty else { return }
        ledger.removeAll { chosen.contains($0.item.id) }
        waiting.removeAll { chosen.contains($0.item.id) }
        model.outcome = Outcome(removed: removed, isOld: true)
        model.notice = nil
        model.phase = .done
        eraseTrashed(.home)
    }

    /// Out of the Trash and back to their places. The lists of the day they went are gone, so they show at the next look.
    func putBackWaiting(_ chosen: Set<String>) {
        let model = self[.home], removed = waiting.filter { chosen.contains($0.item.id) }
        guard [.intro, .results].contains(model.phase), !model.isReturning, !removed.isEmpty else { return }
        beginWork()
        model.isReturning = true
        Task {
            let given = await giveBack(removed, isOld: true)
            endWork()
            model.isReturning = false
            let back = Set(removed.map(\.item.id)).subtracting(given.failed.map(\.id))
            ledger.removeAll { back.contains($0.item.id) }
            ledger += given.came.left
            if !back.isEmpty { map.isStale = true }
            refresh()
            await tell(given.words(back.count), on: model, for: given.isWhole ? 6 : 20)
        }
    }
    /// What came of a way back.
    struct GivenBack {
        var failed: [(id: String, reason: SafetyError, isService: Bool)] = []
        var came = Remover.CameBackAll()
        var isWhole: Bool { failed.isEmpty && came.words == nil }
        @MainActor func words(_ count: Int) -> Phrase {
            let first: Phrase = failed.isEmpty ? "\(count) ta fayl joyiga qaytarildi" : AppModel.whyLost(failed)
            return came.words.map { "\(first). \($0)" } ?? first
        }
    }
    /// The last one first: a folder made anew for one of them must not stand in the way of another. Says which could not go back.
    private func giveBack(_ removed: [Removed], isOld: Bool) async -> GivenBack {
        let remover = Remover(workspace, git: git, runningApps: { Self.runningApps() }), workspace = workspace
        return await Task.detached(priority: .userInitiated) {
            // Among those that have waited for long are the panel's, and it may be erasing them at this moment.
            let turn = isOld ? QuickClean.turn(in: workspace, id: BarControl.mainID) : nil
            defer { turn?.end() }
            var out = GivenBack()
            for r in removed.reversed() { do { out.came.add(r, try remover.putBack(r)) } catch { out.failed.append((r.item.id, .of(error), r.hasService)) } }
            return out
        }.value
    }
    private func tell(_ word: Phrase, on model: SectionModel, for seconds: Double) async {
        model.notice = word
        try? await Task.sleep(for: .seconds(seconds))
        if model.notice == word, [.intro, .results].contains(model.phase) { model.notice = nil }
    }

    /// Also asked every few seconds while somebody is giving the access, so that the note goes by itself.
    func lookAtAccess() {
        let now = Self.access()
        if fullAccess != (now == .given) { fullAccess = now == .given }
        if asksForAccess != (now == .missing) { asksForAccess = now == .missing }
        guard fullAccess else { return }
        // Should it ever be taken away again, the note starts from the beginning.
        for key in [AccessNote.asked, AccessNote.hidden] where UserDefaults.standard.object(forKey: key) != nil { UserDefaults.standard.removeObject(forKey: key) }
    }

    /// While somebody is giving the access in the settings: often at first, then ever more seldom, and never behind other windows. Whoever comes back to the app is answered at once by `refresh`.
    func waitForAccess() async {
        var pause = 2.0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(pause), tolerance: .seconds(pause / 4))
            if NSApp.occlusionState.contains(.visible) { lookAtAccess() }
            pause = min(60, pause * 1.15)
        }
    }

    nonisolated static func access() -> FullAccess {
        #if DEBUG
        // `CUBEAM_ACCESS=/path`: given as soon as that file is there. Only with a sandbox, or the walk could raise real questions.
        if ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] != nil, let sign = ProcessInfo.processInfo.environment["CUBEAM_ACCESS"] {
            return FileManager.default.fileExists(atPath: sign) ? .given : .missing
        }
        #endif
        return .look()
    }
    nonisolated static func hasFullAccess() -> Bool { access() == .given }

    nonisolated static func runningApps() -> Set<String> {
        Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    }

    /// Where each open program lies: one a gone app left behind is closed only there.
    nonisolated static func runningPlaces() -> [String: Set<String>] {
        NSWorkspace.shared.runningApplications.reduce(into: [:]) { if let id = $1.bundleIdentifier?.lowercased(), let p = $1.bundleURL?.path { $0[id, default: []].insert(p) } }
    }

    // MARK: Open apps

    /// Inner names of the programs that run at this moment, in small letters. Asked of macOS, never kept with a list.
    private(set) var openApps: Set<String> = []
    @ObservationIgnored private var openWatch: NSKeyValueObservation?
    func isOpen(_ a: InstalledApp) -> Bool { !a.isGone && openApps.contains(a.bundleID.lowercased()) }

    private func lookAtOpenApps() {
        let now = Set(Self.runningApps().map { $0.lowercased() }), hasClosed = !openApps.isSubset(of: now)
        if now != openApps { openApps = now }
        guard hasClosed else { return }
        Task {
            // Its helpers hold its files a little longer than the app itself.
            for pause in [0.5, 2, 5] {
                try? await Task.sleep(for: .seconds(pause))
                freeRows()
            }
        }
    }

    /// Rows that waited for a program to be closed wait no more. Asked when a program ends and when somebody comes back to the window.
    private func freeRows() {
        let lists = Self.sharing.filter { ![.cleaning, .scanning].contains(self[$0].phase) }.map { ($0, self[$0].items.filter { $0.whenFree != nil }) }.filter { !$0.1.isEmpty }
        guard !lists.isEmpty else { return }
        let workspace = workspace
        Task {
            let freed = await Task.detached(priority: .userInitiated) { CleanItem.freed(lists.flatMap(\.1), in: workspace, running: Self.runningApps()) }.value
            guard !freed.isEmpty else { return }
            for (section, _) in lists where ![.cleaning, .scanning].contains(self[section].phase) { self[section].change(freed); keepLook(section) }
            refreshSearch()
        }
    }

    /// Closes what has to go, as ⌘Q does. When one of them asks about unsaved work, its window comes to the front, and there is a minute to answer. Those that stay open are told by name.
    private func close(for items: [CleanItem], _ meter: EraseMeter) async -> Set<String> {
        let behind = Closing.leftBehind(items, at: Self.runningPlaces(), in: workspace), apps = Closing.needed(for: items, running: Self.runningApps())
        // Without the helpers of an app that is here again.
        let names = apps.merging(Closing.needed(for: items, running: Set(behind.keys), at: behind)) { a, _ in a }, only = behind.filter { apps[$0.key] == nil }
        guard !names.isEmpty else { return [] }
        meter.wait(for: names.values.sorted())
        defer { meter.goOn(at: Self.uptime) }
        let left = await Closing(ask: { id in
            await MainActor.run { for a in Self.copies(of: id, at: only[id]) { a.terminate() } }
        }, late: { left in
            meter.wait(for: left.compactMap { names[$0] }.sorted(), isLate: true)
            await MainActor.run {
                // Only from the hand of somebody who is looking at Cubeam.
                guard NSApp.isActive, let first = left.sorted().lazy.compactMap({ Self.copies(of: $0, at: only[$0]).first }).first else { return }
                NSApp.yieldActivation(to: first)
                first.activate()
            }
        }, running: { Self.runningApps().filter { id in only[id.lowercased()].map { !Self.copies(of: id.lowercased(), at: $0).isEmpty } ?? true } }).close(Set(names.keys), in: workspace, isStopped: { meter.wasStopped })
        for (id, name) in names.sorted(by: { $0.value < $1.value }) { Journal.ended(name, app: id, left.contains(id) ? .notClosed : nil) }
        return left
    }
    /// The same for what a gone app left running: as ⌘Q does it, by its place and never by its inner name alone.
    nonisolated static let closingHelpers = Closing(ask: { place in
        await MainActor.run { for pid in Closing.programs(at: place) { NSRunningApplication(processIdentifier: pid)?.terminate() } }
    }, running: { Closing.places() })
    /// `places`: only those that run from there.
    nonisolated private static func copies(of id: String, at places: Set<String>? = nil) -> [NSRunningApplication] {
        let all = NSWorkspace.shared.runningApplications.filter { a in a.bundleIdentifier?.lowercased() == id && a.processIdentifier != getpid() && (places.map { a.bundleURL.map(\.path).map($0.contains) == true } ?? true) }
        #if DEBUG
        // A pretend Mac may have an app of the same name as a real one, and that one is somebody's.
        if let root = ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] { return all.filter { $0.bundleURL?.resolvingSymlinksInPath().path.hasPrefix(URL(filePath: root).resolvingSymlinksInPath().path + "/") == true } }
        #endif
        return all
    }

    // MARK: Scanning

    /// Which sections are being read now, and for whom: "Umumiy", search and the assistant read others too.
    private(set) var filling: [Section: Filling] = [:]
    struct Filling: Equatable { let by: Section; fileprivate let turn = UUID() }
    /// Its list is being read, from its own page or from another.
    func isLooking(_ section: Section) -> Bool { self[section].phase == .scanning || filling[section] != nil }
    /// There is a list to show, even if an empty one.
    func hasLooked(_ section: Section) -> Bool { section == .home ? parts.contains(where: hasLooked) : self[section].readAt != nil || self[section].isPartial }
    func lookedAt(_ section: Section) -> Date? { section == .home ? parts.compactMap { self[$0].readAt }.min() : self[section].readAt }

    /// The home page has been checked at least once. While that goes on for the first time, it has not.
    var hasChecked: Bool { lookedAt(.home) != nil && !(isFirstCheck && (self[.home].phase == .scanning || !awaited.isEmpty)) }
    private var isFirstCheck = false
    /// The panel has just come to the menu bar by itself, and the home page says so until that is closed.
    private(set) var tellsOfBar = BarStore().isNews
    /// The panel waits for whoever is new until the home page has all of its lists.
    func bringBar() { if cubeStage == .found, unlooked.isEmpty, BarControl.endWaiting() { tellsOfBar = true } }
    func closeBarNote() { BarStore().isNews = false; tellsOfBar = false }

    func scan(_ section: Section) {
        if section == .home { return scanAll() }
        let model = self[section]
        // Somebody is reading it already, and the list comes up here as well.
        if let now = filling[section], now.by != section { return }
        model.task?.cancel()
        model.notice = nil
        letGo(of: model)
        model.progress = ScanProgress()
        // Without full access some folders stay closed, and nobody knows how far the line would come.
        if section == .map, let disk = DiskSpace.current(at: workspace.home) { map.begin(whole: disk.total, entries: Self.hasFullAccess() ? Rising.entries(beside: workspace.home.path) : nil) }
        model.phase = .scanning
        model.task = Task {
            let began = ContinuousClock.now
            do {
                try await fill(section, reportingTo: model)
                // Long enough for the eye to follow the plate even when there is little to read.
                try await Task.sleep(until: began + .seconds(1.6))
                model.phase = .results
                if section == .map { map.stopFollowing() }
            } catch is CancellationError {
                // Whoever cancelled already chose the next phase.
            } catch {
                Journal.problem(.reading, error, ["section \(section.rawValue)"])
                model.notice = .plain(error.localizedDescription)
                model.phase = hasLooked(section) ? .results : .intro
                if section == .map { map.stopFollowing() }
            }
        }
    }

    /// The look of the home page at all of its parts.
    private func scanAll() {
        let model = self[.home]
        homeLook?.cancel()
        model.task?.cancel()
        model.notice = nil
        letGo(of: model)
        model.progress = ScanProgress()
        // The count of the last look is over, and this one may first have to wait for the panel.
        counted = Survey(all: parts)
        isFirstCheck = lookedAt(.home) == nil
        awaited = Set(parts)
        model.phase = .scanning
        homeLook = Task {
            let began = ContinuousClock.now
            do {
                // The panel may be reading the same at this moment, and then its lists will do.
                let asked = Date.now, turn = try await QuickClean.readingTurn(in: workspace, id: BarControl.mainID)
                defer { turn?.end() }
                if let at = BarStore().quickAt, at > asked { await takeFromPanel() }
                let left = parts.filter { self[$0].readAt ?? .distantPast < asked }
                awaited.formIntersection(left)
                if !left.isEmpty { try await fill(left, reportingTo: model) }
                // Long enough for the eye to follow the plate even when there is little to read.
                try await Task.sleep(until: began + .seconds(1.6))
            } catch is CancellationError {
                // Whoever cancelled already chose the next phase.
                return
            } catch {
                guard !Task.isCancelled else { return }
                Journal.problem(.reading, error, ["section home"])
                model.notice = .plain(error.localizedDescription)
                keepArrivals()
            }
            // A clean-up begun meanwhile, or its result, keeps the page.
            if model.phase == .scanning { model.phase = hasLooked(.home) ? .results : .intro } else { leaveNote() }
        }
    }
    /// Nobody waits for the rest any more. What was found by now is not lost.
    private func keepArrivals() {
        for section in awaited where !self[section].arrivals.isEmpty {
            let list = self[section]
            settle(section, list.arrivals.merged(into: list.items), apps: list.apps)
            if list.readAt == nil { list.isPartial = true }
            if list.phase == .intro { list.phase = .results }
        }
        awaited = []
        refreshSearch()
    }
    /// The new list takes the place of the old one and of what had arrived of it, all in one moment: the figure on the home page never falls in between.
    private func settle(_ section: Section, _ items: [CleanItem], apps: [InstalledApp]) {
        let list = self[section], gone = list.arrivals.gone, turned = list.arrivals.turned
        list.arrivals.clear()
        list.renew(items, apps: apps)
        if !turned.isEmpty { list.selection.formSymmetricDifference(turned.intersection(list.items.map(\.id))) }
        awaited.remove(section)
        // Seen by the reading before a clean-up took it away.
        guard !gone.isEmpty else { return }
        let was = list.copy
        list.drop(gone)
        guard list.items != was.items else { return }
        for (page, before) in befores where gone.isSubset(of: before.gone.union(before.emptied)) { befores[page]?.lists[section] = (was, Set(list.items.map(\.id))) }
    }

    /// How far a look at several sections has come. Counted in whole sections: nobody knows how much there is in one before it has been read.
    struct Survey: Equatable {
        let all: [Section]
        fileprivate(set) var done: Set<Section> = []
        var left: [Section] { all.filter { !done.contains($0) } }
        /// The last ones are named: they take the longest, and somebody is waiting for them.
        @MainActor var line: String {
            let count = done.isEmpty ? tr("\(all.count) ta bölim tekşirilmoqda") : tr("\(all.count) ta bölimdan \(done.count) tasi tekşirildi")
            return (1...2).contains(left.count) ? count + ". " + tr("Hozir: \(left.map(\.title).joined(separator: ", "))") : count
        }
    }
    private var counted: Survey?
    /// nil while no more than one section is being read.
    var survey: Survey? { [Section.home, .search, .assistant].contains { self[$0].phase == .scanning } ? counted : nil }

    /// Several at once, told of as they end.
    private func fill(_ parts: [Section], reportingTo model: SectionModel) async throws {
        counted = Survey(all: parts)
        try await withThrowingTaskGroup(of: Void.self) { group in
            let ahead = HeadStart()
            for part in parts {
                group.addTask {
                    if parts.contains(.junk), part != .junk, part != .developer { try await ahead.wait() }
                    defer { if part == .junk { Task { await ahead.end() } } }
                    try await self.fill(part, reportingTo: model)
                    await self.count(part)
                }
            }
            try await group.waitForAll()
        }
    }
    private func count(_ part: Section) {
        // Read by somebody else meanwhile.
        awaited.remove(part)
        withAnimation(.easeOut(duration: 0.3)) { _ = counted?.done.insert(part) }
    }

    #if DEBUG
    /// A pretend Mac is read in no time. `CUBEAM_LAG=2` lets every section begin two seconds after the one before it, and takes a moment over each thing it finds.
    @ObservationIgnored var lag = ProcessInfo.processInfo.environment["CUBEAM_LAG"].flatMap(Double.init)
    /// Lets a test keep a section open after everything in it was found.
    @ObservationIgnored var hold: (@Sendable (Section) async -> Void)?
    #endif

    private func fill(_ section: Section, reportingTo model: SectionModel) async throws {
        let target = self[section], workspace = workspace, running = Self.runningApps()
        // Somebody waits for this list and works in another window meanwhile. An app that is not in front macOS slows down many times over. The Mac may still fall asleep.
        let claim = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Reading")
        defer { ProcessInfo.processInfo.endActivity(claim) }
        func counter() -> ProgressHandler {
            let share = Share()
            return { p in
                Task { @MainActor in
                    guard model.phase == .scanning else { return }
                    let step = share.advance(to: p)
                    model.progress = ScanProgress(path: p.path, bytesFound: model.progress.bytesFound + step.0, itemsFound: model.progress.itemsFound + step.1)
                }
            }
        }
        let report = counter()
        // Being read on its own page at this moment: that is waited for, not done twice.
        if model.section != section, target.phase == .scanning {
            await target.task?.value
            try Task.checkCancellation()
            return
        }
        // Search or the assistant is at it: their list will do, unless they were stopped.
        let asked = Date.now
        while let now = filling[section], now.by != model.section { try await Task.sleep(for: .milliseconds(50)) }
        if let at = target.readAt, at > asked { return }
        let mine = Filling(by: model.section)
        filling[section] = mine
        defer { if filling[section] == mine { filling[section] = nil } }
        target.arrivals = Arrivals()
        target.appsSeen = 0
        let feed = ArrivalFeed { [weak self, weak target] new in
            // Late ones are in the list already.
            guard let self, let target, self.filling[section] == mine else { return }
            withAnimation(.snappy(duration: 0.3)) { if section == .apps { target.appsSeen += new.count } else { target.arrive(new) } }
        }
        #if DEBUG
        let lag = lag
        if let lag { try await Task.sleep(for: .seconds(lag * Double((parts.firstIndex(of: section) ?? 0) + 1))) }
        #endif
        switch section {
        case .home, .search, .assistant: return
        case .map, .history:
            try await readDisk(for: section, progress: report)
            return
        case .copies:
            target.renew(try await Journal.reading(section.rawValue) { try await CopyScanner(workspace).scan(progress: report) } sum: { ($0.count, $0.reduce(0) { $0 + $1.size }) })
        case .freezer:
            let workspace = workspace
            freezer.show(try await Journal.reading(section.rawValue) { try await ProjectScanner(workspace).scan(progress: report) } sum: { ($0.count, $0.reduce(0) { $0 + $1.size }) })
            await Task.detached { Freezer(workspace).tidy() }.value
            freezer.reload(workspace)
            return
        case .agents, .developer, .junk, .large, .apps:
            let look = try await Reading(workspace, git: git, running: running).look(at: section, progress: report, also: counter()) {
                #if DEBUG
                if let lag { Thread.sleep(forTimeInterval: lag / 5) }
                #endif
                feed.add($0)
            }
            #if DEBUG
            await hold?(section)
            #endif
            try Task.checkCancellation()
            settle(section, look.items, apps: look.apps)
            if target.isPartial { target.isPartial = false }
            if section == .agents, git == nil { target.notice = "Git örnatilmagan. Loyiha nusxalari tekşirilmadi" }
        }
        read.insert(section)
        target.readAt = .now
        // Each part is there as soon as it is read, without waiting for the slowest.
        if target !== model, target.phase == .intro { target.phase = .results }
        keepLook(section)
        refreshSearch()
    }

    // MARK: The last look

    private static let looks = DispatchQueue(label: "looks", qos: .utility)
    private static var version: String { Updates.current }
    private var looksFolder: URL { LastLook.folder(in: workspace, id: BarControl.mainID) }

    /// Written down after every reading and every clean-up, so that it is there again after the app was closed.
    private func keepLook(_ section: Section) {
        let list = self[section]
        guard section == .copies || parts.contains(section) || section.isForDevelopers && section != .freezer, let at = list.readAt else { return }
        let look = LastLook(at: at, items: list.items, apps: list.apps), folder = looksFolder, version = Self.version
        Self.looks.async { look.save(section.rawValue, version: version, in: folder) }
    }
    /// "Umumiy" still opens on the plate and only offers the way to them.
    private func openLooks() async {
        let folder = looksFolder, version = Self.version
        for section in [Section.junk, .large, .copies, .apps, .agents, .developer] {
            guard let look = await Task.detached(priority: .userInitiated, operation: { LastLook.load(section.rawValue, version: version, in: folder) }).value else { continue }
            let list = self[section]
            guard list.readAt == nil, list.phase == .intro, filling[section] == nil else { continue }
            list.show(look.items, apps: look.apps)
            list.readAt = look.at
            list.phase = .results
        }
    }
    // MARK: Whose is it?

    @ObservationIgnored private var book: (at: Date, all: OriginBook, facts: OriginFacts)?
    /// By the same facts as the list of apps. The first reading takes its time, later ones a few seconds, and one is good for ten minutes.
    func origins() async -> OriginBook? {
        if let book, -book.at.timeIntervalSinceNow < 600 { return book.all }
        let workspace = workspace, access = workspace.trashOverride != nil || Self.hasFullAccess()
        let all = await Task.detached(priority: .userInitiated) { () -> (OriginBook, OriginFacts)? in
            guard let facts = try? await OriginKeeper.shared.facts(in: workspace, file: OriginKeeper.file(in: workspace, id: BarControl.mainID), fullAccess: access) else { return nil }
            return (OriginBook(OriginJudge(facts)), facts)
        }.value
        if let all { book = (.now, all.0, all.1) }
        return all?.0
    }

    /// What one program may lose, for a question about one folder. The whole list of them takes much longer.
    func look(at id: String) async -> [InstalledApp] {
        let scanner = AppScanner(workspace, runningApps: Self.runningApps(), ownBundleID: Bundle.main.bundleIdentifier, memory: OriginKeeper.file(in: workspace, id: BarControl.mainID),
                                 fullAccess: workspace.trashOverride != nil || Self.hasFullAccess())
        return (try? await scanner.scan(only: id, facts: book?.facts) { _ in }) ?? []
    }
    /// The lists of this start, not the ones remembered from the last.
    var topicsRead: Set<MacFacts.Topic> { Set(read.compactMap { MacFacts.Topic(rawValue: $0.rawValue) }) }

    func showLastLook() { if self[.home].phase == .intro, hasLooked(.home) { self[.home].phase = .results } }

    /// One walk over the disk serves both the map and the history.
    private func readDisk(for section: Section, isQuiet: Bool = false, progress: @escaping ProgressHandler) async throws {
        let scanner = DiskMapScanner(workspace, fullAccess: Self.hasFullAccess())
        guard let disk = DiskSpace.current(at: workspace.home) else {
            if section == .map { map.show(try await scanner.scan(disk: nil, progress: progress)) }
            return
        }
        let workspace = workspace, since = history.diary.since()
        var rising: (@Sendable (Rising) -> Void)?
        if section == .map {
            OrbitMemory.shared.open(workspace, id: BarControl.mainID)
            if map.rise != nil { rising = map.follow() }
        }
        let rises = rising
        let found = try await Journal.reading(section.rawValue) {
            let unread = Unread.now
            let walk = Task.detached(priority: isQuiet ? .utility : .userInitiated) { try await Unread.$now.withValue(unread) { try await scanner.read(since: since, disk: disk, isQuiet: isQuiet, rising: rises, progress: progress) } }
            // A detached task does not hear by itself that it is stopped: it would read on to the end of the disk.
            return try await withTaskCancellationHandler { try await walk.value } onCancel: { walk.cancel() }
        } sum: { _ in nil }
        if section == .map { map.show(found.map) }
        lookAtRoom()
        let kept = try await DiaryWork.write((found.reading, found.arrivals), in: workspace)
        // A look that ran behind the finished picture changes its figures, not its place.
        history.show(kept.diary, levels: kept.levels, total: disk.total, anew: !isQuiet)
        if self[.history].phase == .intro { self[.history].phase = .results }
    }

    private func openHistory() async {
        await history.open(in: workspace, id: BarControl.mainID)
        if !history.isEmpty, self[.history].phase == .intro { self[.history].phase = .results }
    }

    /// Looks again without taking the known days off the screen: when asked, or when the last look is some hours old.
    func refreshHistory(always: Bool = false) {
        guard self[.history].phase == .results, !history.isRefreshing else { return }
        guard always || -(history.diary.lastRead ?? .distantPast).timeIntervalSinceNow > 4 * 3600 else { return }
        history.refresh { [self] in try? await readDisk(for: .history, isQuiet: !always) { _ in } }
    }

    /// Turns one scanner's running totals into steps, so several can add up in one counter.
    @MainActor private final class Share {
        private var bytes: Int64 = 0, items = 0
        nonisolated init() {}
        func advance(to p: ScanProgress) -> (Int64, Int) {
            guard p.itemsFound >= items, p.bytesFound >= bytes else { return (0, 0) }
            defer { bytes = p.bytesFound; items = p.itemsFound }
            return (p.bytesFound - bytes, p.itemsFound - items)
        }
    }

    // MARK: Search

    var unread: [Section] { parts.filter { !read.contains($0) } }
    /// Without any list, even an old one.
    var unlooked: [Section] { parts.filter { self[$0].readAt == nil } }
    var isReading: Bool { !awaited.isEmpty || ([.home, .search, .assistant] + parts).contains { self[$0].phase == .scanning } }

    func ask(_ sentence: String) {
        search.text = sentence
        let model = self[.search]
        if model.phase == .intro || model.phase == .results { model.phase = search.isBlank ? .intro : .results }
        search.look(showingIn: model)
        // With full access reading asks nothing, so nobody has to press a button first. Without it macOS would.
        if fullAccess, !hasReadBySearch, !search.isBlank, !unread.isEmpty {
            hasReadBySearch = true
            readForSearch()
        }
    }
    @ObservationIgnored private var hasReadBySearch = false

    /// What these find search shows too, and a tick set in one place is set in the other.
    private static let sharing: [Section] = [.agents, .developer, .junk, .large, .apps]
    private func share(_ m: SectionModel) {
        if m.section == .search { for s in Self.sharing { self[s].follow(m) } } else { self[.search].follow(m) }
    }

    /// Hands search the newest lists, keeping the sentence and whatever is still ticked.
    private func refreshSearch() {
        let items = [Section.agents, .developer, .junk, .large].flatMap { self[$0].items }
        search.prepare(items: items, apps: self[.apps].apps, home: workspace.home, showingIn: self[.search])
    }

    /// Reads whatever has not been read yet. Results appear part by part.
    func readForSearch() {
        let model = self[.search]
        guard !unread.isEmpty, !isReading, model.phase == .intro || model.phase == .results else { return }
        model.phase = .scanning
        model.task = Task {
            await readUnread(reportingTo: model)
            model.phase = search.isBlank ? .intro : .results
        }
    }

    /// The same for the assistant, which waits for it. If another section is reading already, its lists are worth waiting for.
    /// `only` these, where the question is about nothing else.
    func readRest(for section: Section, only: Set<Section>? = nil) async {
        func missing() -> [Section] { unread.filter { only?.contains($0) ?? true } }
        while isReading, !missing().isEmpty, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
        guard !missing().isEmpty, !Task.isCancelled else { return }
        self[section].phase = .scanning
        await readUnread(reportingTo: self[section], only: only)
    }

    private func readUnread(reportingTo model: SectionModel, only: Set<Section>? = nil) async {
        let parts = unread.filter { only?.contains($0) ?? true }
        model.notice = nil
        model.progress = ScanProgress()
        do {
            try await fill(parts, reportingTo: model)
        } catch is CancellationError {
        } catch {
            Journal.problem(.reading, error, ["section \(model.section.rawValue)"])
            model.notice = .plain(error.localizedDescription)
        }
        if unread.isEmpty, self[.home].phase == .intro { self[.home].phase = .results }
    }

    /// Where the notification leads: a fresh look, unless something is under way there.
    func showWorktrees() {
        current = .agents
        if [.intro, .results].contains(self[.agents].phase) { scan(.agents) }
    }

    /// `cubeam://check`, sent by the menu bar. Anyone can send such an address, so it only ever looks and never removes.
    func follow(_ url: URL) {
        guard url.scheme == BarControl.scheme else { return }
        // Asked for from the menu bar, it has to be seen, also when it lies in the Dock.
        NSApp.windows.first { $0.isMiniaturized && $0.identifier?.rawValue.hasPrefix("main") == true }?.deminiaturize(nil)
        if url.host() == "history" { showHistory(); return }
        if url.host() == "trash" { showWaiting(); return }
        if url.host() == "access" {
            current = .home
            UserDefaults.standard.removeObject(forKey: AccessNote.hidden)
            return
        }
        // What the panel leaves to the window: the whole list of one section.
        if let section = url.host().flatMap(QuickList.Place.init)?.section, parts.contains(section) {
            noticePanel()
            current = section
            inside.show(.all)
            if !hasLooked(section), self[section].phase == .intro { scan(section) }
            return
        }
        let section: Section? = switch url.host() { case "check": .home; case "map": .map; default: nil }
        guard let section else { return }
        current = section
        guard [.intro, .results].contains(self[section].phase) else { return }
        // A list of today is what was asked for. It says itself when it was read.
        if section == .home, unlooked.isEmpty, let at = lookedAt(.home), -at.timeIntervalSinceNow < 24 * 3600 {
            showLastLook()
        } else if section == .map, self[.map].phase == .results, !map.isEmpty, !map.isStale { return } else { scan(section) }
    }

    func showFeedback() { feedback.open(at: current, access: Self.access()) }

    /// The known days come up at once; only an empty diary has to be begun.
    func showHistory() {
        current = .history
        if history.isEmpty, self[.history].phase == .intro { scan(.history) } else { refreshHistory() }
    }

    /// From the menu bar: the question about what lies in the Trash, on the page that has it.
    func showWaiting() {
        // The panel may have put something there a moment ago.
        lookIntoTrash()
        let home = self[.home]
        // A result shows only its own part of the Trash. With something of an earlier clean-up beside it, its page is closed as by "Tayyor", and all of it is one list.
        if home.phase == .done, !home.isErasing, !home.isReturning, !waiting.isEmpty { finish(.home) }
        let page = ([.home] + Section.allCases).first { s in
            let m = self[s]
            return s != .freezer && !m.isErasing && !m.isReturning && (m.phase == .done || s == .home && [.intro, .results].contains(m.phase)) && !inTrash(s).isEmpty
        }
        current = page ?? .home
        trashSheet = page
    }

    /// ⌘R.
    var canRescan: Bool { !updates.isShown && ![.search, .assistant].contains(current) && filling[current] == nil && [.intro, .results].contains(self[current].phase) }
    func rescan() {
        guard canRescan else { return }
        if current == .history, self[.history].phase == .results { refreshHistory(always: true) } else { scan(current) }
    }

    func cancel(_ section: Section) {
        let model = self[section]
        // Its clean-up is no part of this.
        if section == .home {
            homeLook?.cancel()
            keepArrivals()
        } else { model.task?.cancel() }
        if section == .search { return }
        if section == .map { map.stopFollowing() }
        // What was found before stays, and of "Umumiy" the parts that were read by now.
        model.phase = (section == .map ? map.isEmpty : section == .history ? history.isEmpty : section == .freezer ? freezer.isEmpty : !hasLooked(section)) ? .intro : .results
    }

    // MARK: Cleaning

    /// Already in the Trash while the rest of a clean-up goes on, so the cube can let go of it piece by piece. The lists change only at its end.
    private(set) var leaving: Set<String> = []
    private(set) var leavingSize: Int64 = 0
    @ObservationIgnored private var befores: [Section: Before] = [:]
    /// What the one press on the home page would do. Its line is drawn far more often than a tick changes.
    var homePlan: CleanPlan {
        let key = parts.flatMap { [self[$0].stamp, self[$0].ticks] + (awaited.contains($0) ? [self[$0].arrived] : []) }
        if let planKept, planKept.key == key { return planKept.plan }
        let plan = CleanPlan(pending(.home))
        planKept = (key, plan)
        return plan
    }
    @ObservationIgnored private var planKept: (key: [Int], plan: CleanPlan)?

    /// Home cleans whatever is ticked in its rows: the safe things by themselves, the rest where the person ticked it.
    func pending(_ section: Section) -> [CleanItem] {
        section == .home ? CleanItem.once(parts.flatMap(going)) : self[section].selected
    }
    /// What the home page takes of one part: of one that is still being read, what has arrived.
    func going(_ part: Section) -> [CleanItem] { awaited.contains(part) ? self[part].arrivals.going : self[part].selected }
    func isGoing(_ item: CleanItem, in list: SectionModel) -> Bool { awaited.contains(list.section) ? list.arrivals.ticked.contains(item.id) : list.isGoing(item) }
    func turn(_ item: CleanItem, in list: SectionModel, among: Set<String>) {
        if awaited.contains(list.section) { list.arrivals.turn(item.id, old: list.items, ticks: list.selection) } else { list.press(item.id, among: among) }
    }
    /// The home page cleans what has been found also while the rest is still being read.
    private func canClean(_ section: Section) -> Bool { self[section].phase == .results || section == .home && self[.home].phase == .scanning }

    /// Those that stayed where they were, once more. The result page then speaks of both tries.
    func retry(_ section: Section) {
        let model = self[section]
        guard model.phase == .done, !model.isErasing, !model.isReturning else { return }
        clean(section, model.outcome.failures.filter(\.canRetry).map(\.item), again: true, forGood: model.outcome.isForGood)
    }

    func clean(_ section: Section) {
        guard canClean(section) else { return }
        clean(section, pending(section), again: false)
    }

    /// One yes for the whole way: to the Trash, and what of this very clean-up comes back by itself is then erased from it. For whoever needs the room now.
    /// `Remover.eraseAtOnce` decides what that is. Everything else stays in the Trash until a second yes, like after any other clean-up.
    func makeRoom(_ section: Section) {
        guard canClean(section) else { return }
        clean(section, pending(section), again: false, forGood: true)
    }

    /// The one press of the home page and of a section: caches are erased, everything else goes to the Trash, and the line above the button has said how much of each.
    /// `only` these, whatever else is ticked there. Copies are cleaned from the page of large files, even when those have not been read.
    func cleanUp(_ section: Section, only items: [CleanItem]? = nil) {
        guard canClean(section) || items != nil && self[section].phase == .intro else { return }
        let all = items ?? pending(section)
        clean(section, all, again: false, forGood: CleanPlan(all).makesRoom)
    }
    /// The only questions left before that press: somebody's open app would be closed, macOS will want a password, or something goes past the Trash that nothing brings back.
    func asksFirst(_ items: [CleanItem]) -> Bool { CleanPlan(items).needsLook || !Closing.needed(for: items, running: openApps, at: Self.runningPlaces()).isEmpty }

    private func clean(_ section: Section, _ asked: [CleanItem], again: Bool, forGood: Bool = false) {
        let model = self[section], items = CleanItem.inOrder(CleanItem.once(asked)), asking = items.filter(\.asksPassword)
        guard !items.isEmpty else { return }
        let remover = Remover(workspace, git: git, runningApps: { Self.runningApps() })
        let meter = EraseMeter(items, at: Self.uptime)
        model.meter = meter
        model.isForGood = forGood
        model.phase = .cleaning
        // Some things free their room at once, so it is measured before the first one goes.
        let now = DiskSpace.current(at: workspace.home)?.free, free = forGood ? (again ? model.outcome.room?.before : nil) ?? now : nil
        beginWork()
        model.task = Task {
            defer { endWork() }
            var outcome = again ? model.outcome : Outcome(), gone: Set<String> = []
            outcome.failures.removeAll(where: \.canRetry)
            outcome.isForGood = forGood
            if again { outcome.erased = false }
            if let free { outcome.room = .init(before: free, after: free) }
            let known = outcome.failures.count
            // Should somebody turn the Mac off in the middle, the next start still knows what lies in the Trash.
            let notes = TrashLedger.Notes(in: workspace, id: BarControl.mainID)
            for r in outcome.trashed { notes.add(r) }
            // Things that went but for a part, apps that would not go, and the places that are empty now.
            var partly = 0, staying: [String: any Error] = [:], emptied: Set<String> = []
            for id in await close(for: items, meter) { staying[id] = SafetyError.notClosed }
            // macOS asks for the password once, so all that needs it goes in one move.
            var asked: [String: Result<Removed, any Error>]?
            let began = Date()
            // Told to the screen a few times a second at most: there may be thousands of small things.
            var untold: (ids: Set<String>, size: Int64) = ([], 0), told = Date()
            for item in items where !meter.wasStopped {
                meter.begin(item)
                defer { meter.end() }
                do {
                    // An app that stays needs what it keeps.
                    if let why = item.appID.flatMap({ staying[$0] }) { throw why }
                    let r: Removed
                    if asking.contains(where: { $0.id == item.id }) {
                        if asked == nil {
                            let all = asking.filter { $0.appID.flatMap { staying[$0] } == nil }
                            asked = Dictionary(uniqueKeysWithValues: zip(all.map(\.id), await Task.detached(priority: .userInitiated) { await remover.moveToTrash(asking: all) }.value))
                        }
                        r = try (asked?[item.id] ?? .failure(SafetyError.missing)).get()
                        notes.add(r)
                    } else {
                        // Written down there too: on a slow disk the window would stand still with every line.
                        let isBesideReading = !filling.isEmpty
                        r = try await Task.detached(priority: .userInitiated) {
                            let r = isBesideReading ? try await OwnReading.passing(item) { try await remover.moveToTrash(item) } : try await remover.moveToTrash(item)
                            notes.add(r)
                            return r
                        }.value
                    }
                    outcome.removed.append(r)
                    gone.insert(item.id)
                    if case .trace = item.kind { emptied.formUnion(r.moves.map(\.from.path)) }
                    if let left = r.refused { outcome.failures.append(left); partly += 1 }
                    untold.ids.insert(item.id)
                    untold.size += item.size
                } catch SafetyError.missing {
                    gone.insert(item.id)
                    continue
                } catch {
                    if case .application(let id) = item.kind { staying[id.lowercased()] = error }
                    outcome.failures.append(RemovalFailure(item: item, error))
                }
                if -told.timeIntervalSinceNow > 0.12, !untold.ids.isEmpty {
                    leaving.formUnion(untold.ids)
                    leavingSize += untold.size
                    untold = ([], 0)
                    told = Date()
                }
            }
            leaving.formUnion(untold.ids)
            leavingSize += untold.size
            // The cube needs a moment to let go, however fast the disk is.
            while meter.progress.isOver, Date().timeIntervalSince(began) < 2.8 { try? await Task.sleep(for: .milliseconds(50)) }
            try? await Task.sleep(for: .milliseconds(650))
            // The same file can be listed in several sections.
            var before = (again ? befores[section] : nil) ?? Before(gone: [], search: search.remembered, ticks: self[.search].selection)
            before.gone.formUnion(gone)
            before.emptied.formUnion(emptied)
            // Whoever is reading may have seen these in their place.
            for s in filling.keys { self[s].arrivals.leave(gone.union(emptied), old: self[s].items, ticks: self[s].selection) }
            for a in self[.apps].apps.isEmpty ? model.apps : self[.apps].apps where outcome.removed.contains(where: { $0.item.id == a.id }) {
                // Not what the list said before, but what is there now: an app may have written something on its way out.
                let isRead = a.roots?.isEmpty == false, left = !isRead ? a.staying ?? [] : await Task.detached(priority: .userInitiated) { Remainder.of(a) }.value
                outcome.stayed += left
                outcome.lookedInto += 1; outcome.emptied += isRead && left.isEmpty ? 1 : 0
                if gone.contains(a.id) { Journal.left(a.app.fullName, app: a.bundleID, left) }
            }
            for (section, list) in sections where section != .search && !list.items.isEmpty {
                let was = list.copy
                list.drop(gone.union(emptied))
                if list.items != was.items { before.lists[section] = (before.lists[section]?.was ?? was, Set(list.items.map(\.id))); keepLook(section) }
            }
            // Two clean-ups may go on at once, each with its own things.
            leavingSize = max(0, leavingSize - outcome.removed.reduce(0) { leaving.contains($1.item.id) ? $0 + $1.item.size : $0 })
            leaving.subtract(gone)
            self[.search].selection.subtract(gone)
            search.forget(gone)
            refreshSearch()
            if !outcome.removed.isEmpty { map.isStale = true }
            befores[section] = before
            let failed = outcome.failures.count - known, left = items.count - gone.count - (failed - partly)
            outcome.left += left
            let past = outcome.removed.count { gone.contains($0.item.id) && $0.trashed == nil }
            Journal.cleaned(section.rawValue, asked: items.count, size: items.reduce(0) { $0 + $1.size }, moved: gone.count - past, erased: past, failed: failed, left: left, free: now)
            model.outcome = outcome
            // Of what did not go now, only the new. What needs no Trash is away already.
            Sharing.note(freed: outcome.removed.filter { gone.contains($0.item.id) && $0.trashed == nil }.map(\.item), failed: Array(outcome.failures.dropFirst(known)), in: workspace)
            model.notice = outcome.left > 0 ? "Töxtatildi. \(outcome.left) ta fayl öçirilmadi" : nil
            model.meter = nil
            model.phase = .done
            refresh()
            notes.end()
            // Stopped halfway, it waits in the Trash like after any other clean-up.
            guard forGood, !meter.wasStopped else { return }
            if outcome.trashed.contains(where: \.item.comesBack) { eraseTrashed(section, atOnce: true) } else if outcome.cleared > 0 { watchRoom(section) }
        }
    }

    /// macOS gives some of the room back late. The figure on the screen follows it for a minute, and says only what was measured.
    private func watchRoom(_ section: Section) {
        let model = self[section], all = model.outcome.removed, home = workspace.home
        guard let before = model.outcome.room?.before else { return }
        Task {
            for i in 0..<40 {
                guard model.phase == .done, !model.isErasing, model.outcome.removed == all, let now = DiskSpace.current(at: home)?.free else { return }
                if now > model.outcome.room?.after ?? 0 { model.outcome.room = .init(before: before, after: now); disk = DiskSpace.current(at: home) }
                if now - before >= (model.outcome.cleared - model.outcome.held.bytes) / 10 * 9 { return }
                try? await Task.sleep(for: .milliseconds(i < 10 ? 500 : 2000))
            }
        }
    }

    /// How things stood before the clean-up whose result is on the screen.
    private struct Before {
        /// And what the clean-up left, to tell a list that was read anew meanwhile.
        var lists: [Section: (was: SectionModel.Copy, left: Set<String>)] = [:]
        var gone: Set<String>, emptied: Set<String> = []
        let search: SearchModel.Remembered?, ticks: Set<String>
    }

    /// "Qaytariş": what this clean-up has put in the Trash goes back to where it was, all of it or only what was `chosen`, and the lists look as if it had never gone.
    func putBack(_ section: Section, _ chosen: Set<String>? = nil) {
        let model = self[section], removed = model.outcome.trashed.filter { chosen?.contains($0.item.id) ?? true }
        guard model.phase == .done, !model.isErasing, !model.isReturning, !removed.isEmpty else { return }
        beginWork()
        model.isReturning = true
        let isOld = model.outcome.isOld
        Task {
            let given = await giveBack(removed, isOld: isOld), failed = given.failed
            endWork()
            model.isReturning = false
            let back = Set(removed.map(\.item.id)).subtracting(failed.map(\.id))
            guard !back.isEmpty else {
                model.notice = Self.whyLost(failed)
                return
            }
            ledger += given.came.left
            if var before = befores[section] {
                before.gone.subtract(back)
                let lost = before.gone
                for (section, list) in before.lists {
                    let now = self[section]
                    // Read anew meanwhile, or somebody is cleaning there: what came back shows at the next look.
                    guard Set(now.items.map(\.id)) == list.left, [.intro, .results, .done].contains(now.phase) else { continue }
                    now.takeBack(list.was, without: lost)
                    // The rest may come back later.
                    before.lists[section]?.left = Set(now.items.map(\.id))
                    keepLook(section)
                }
                if let was = before.search { search.remember(was, without: lost) }
                self[.search].selection = before.ticks.subtracting(lost)
                // All of it is back, and so is what had lain in these places.
                let there = before.gone.isEmpty ? back.union(before.emptied) : back
                if before.gone.isEmpty { before.emptied = [] }
                for s in filling.keys { self[s].arrivals.comeBack(there, old: self[s].items, ticks: self[s].selection) }
                befores[section] = before
            }
            refreshSearch()
            map.isStale = true
            // Some of it is erased or still lies in the Trash: the page goes on telling of that.
            if model.outcome.cleared > 0 || model.outcome.trashed.count > back.count {
                model.outcome.removed.removeAll { back.contains($0.item.id) }
                model.outcome.back += back.count
                model.notice = given.isWhole ? nil : given.words(back.count)
                refresh()
                return
            }
            letGo(of: model, keeping: back)
            model.phase = isOld && !hasLooked(section) ? .intro : section == .home && !awaited.isEmpty ? .scanning : .results
            refresh()
            await tell(given.words(back.count), on: model, for: given.isWhole ? 6 : 20)
        }
    }
    private static func whyLost(_ failed: [(id: String, reason: SafetyError, isService: Bool)]) -> Phrase {
        failed.contains { $0.reason == .lockedPlace && $0.isService }
            ? "\(failed.count) tasi himoyalangan joydan olingan. Finderʼda avvalgi papkasiga sudrab qaytarilsa, xizmat Mac qayta yoqilganda işlaydi"
            : failed.contains { $0.reason == .lockedPlace }
            ? "\(failed.count) tasi himoyalangan joydan olingan. Finderʼda Savatdan avvalgi papkasiga sudrab qaytariş kerak"
            : failed.allSatisfy { $0.reason == .placeTaken }
            ? "\(failed.count) tasi Savatda qoldi. Örnida yangi fayl bor"
            : failed.allSatisfy { $0.reason == .halfErased }
            ? "\(failed.count) tasining bir qismi öçirilgan, şuning uçun qaytarilmadi. Kerak bölganda qayta yaratiladi"
            : "\(failed.count) tasi qaytarilmadi, Savatda qoldi"
    }

    /// The result page is left, and with it the way back.
    private func letGo(of model: SectionModel, keeping back: Set<String> = []) {
        // What stays in the Trash is not forgotten with the page.
        ledger += model.outcome.trashed.filter { !back.contains($0.item.id) && TrashLedger.holds($0) }
        let removed = model.outcome.removed.filter { !back.contains($0.item.id) && $0.needsSettling }
        model.outcome = Outcome()
        befores[model.section] = nil
        keepLedger()
        guard !removed.isEmpty else { return }
        let remover = Remover(workspace, git: git, runningApps: { [] })
        beginWork()
        Task {
            await Task.detached { for r in removed { remover.settle(r) } }.value
            endWork()
        }
    }
    /// The app is going with a result page still open.
    func settleAll() {
        let remover = Remover(workspace, git: git, runningApps: { [] })
        for m in sections.values { for r in m.outcome.removed where r.needsSettling { remover.settle(r) } }
        // What is still being written down.
        Self.looks.sync {}
    }

    static var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// Erases from the Trash only what this app just put there, all of it or only what was `chosen`.
    /// `atOnce`: nobody was asked about the Trash itself, so only what comes back by itself goes.
    func eraseTrashed(_ section: Section, _ chosen: Set<String>? = nil, atOnce: Bool = false) {
        let model = self[section], removed = model.outcome.trashed.filter { (!atOnce || $0.item.comesBack) && chosen?.contains($0.item.id) ?? true }, all = model.outcome.removed
        guard !model.isErasing, !model.isReturning, !removed.isEmpty else { return }
        let remover = Remover(workspace, git: git, runningApps: { Self.runningApps() })
        beginWork()
        let meter = EraseMeter(removed, at: Self.uptime)
        model.meter = meter
        model.notice = nil
        let workspace = workspace, home = workspace.home, before = model.outcome.room?.before ?? DiskSpace.current(at: home)?.free, isOld = model.outcome.isOld
        Task {
            defer { endWork() }
            let (gone, failed, kept, cut) = await Task.detached(priority: .userInitiated) { () -> (Set<String>, [Removed], Int, Remover.Stopped?) in
                // Among those that have waited for long are the panel's, and it may be putting them back at this moment.
                let turn = isOld ? QuickClean.turn(in: workspace, id: BarControl.mainID) : nil
                defer { turn?.end() }
                var gone: Set<String> = [], failed: [Removed] = [], kept = 0, cut: Remover.Stopped?
                meter.watchSnapshots(at: home)
                for r in removed where !meter.wasStopped {
                    meter.begin(r.item)
                    do {
                        if atOnce { if try !remover.eraseAtOnce(r, meter) { kept += 1; meter.end(); continue } } else { try remover.erase(r, meter, stops: true) }
                        gone.insert(r.item.id)
                    } catch let stop as Remover.Stopped { cut = stop } catch { failed.append(r) }
                    meter.end()
                }
                // macOS gives the space back a moment later, much of it after some seconds.
                let bytes = removed.reduce(cut?.erased ?? 0) { gone.contains($1.item.id) ? $0 + $1.item.size : $0 } - (meter.held?.bytes ?? 0)
                for i in 1...12 where !gone.isEmpty || cut != nil {
                    try? await Task.sleep(for: .milliseconds(300))
                    if i > 1, let before, let now = DiskSpace.current(at: home)?.free, now - before >= bytes / 10 * 9 { break }
                }
                return (gone, failed, kept, cut)
            }.value
            model.meter = nil
            Journal.cleaned(section.rawValue, asked: removed.count, size: removed.reduce(0) { $0 + $1.item.size }, erased: gone.count, failed: failed.count, left: removed.count - gone.count - failed.count, held: meter.held?.bytes ?? 0, free: before)
            Sharing.note(freed: removed.filter { gone.contains($0.item.id) }.map(\.item), in: workspace)
            defer { refresh() }
            if let new = meter.held { keepInMind(new) }
            guard model.phase == .done, model.outcome.removed == all else { return }
            if let new = meter.held { model.outcome.held.append(new) }
            model.outcome.gone.formUnion(gone)
            // The rest of what was stopped halfway waits in the Trash, as large as it is now.
            if let cut, let i = model.outcome.removed.firstIndex(where: { $0.item.id == cut.left.item.id && $0.trashed != nil }) {
                model.outcome.removed[i] = cut.left
                model.outcome.cut += cut.erased
            }
            if let before, let after = DiskSpace.current(at: home)?.free { model.outcome.room = .init(before: before, after: after) }
            if failed.isEmpty, gone.count + kept < removed.count {
                model.notice = "Töxtatildi. \(removed.count - gone.count) ta fayl Savatda qoldi"
            } else if failed.isEmpty {
                model.outcome.erased = model.outcome.trashed.isEmpty
                if model.outcome.isForGood { watchRoom(section) }
            } else {
                model.notice = Self.access() == .missing
                    ? "\(failed.count) tasi Savatdan öçirilmadi. Töliq disk ruxsati kerak"
                    : failed.allSatisfy(\.needsFinder)
                    ? "\(failed.count) tasi Savatdan öçirilmadi. Ularni Finderʼda öçiriş kerak"
                    : "\(failed.count) tasi Savatdan öçirilmadi. Keyinroq qayta urinib köring"
            }
        }
    }

    func finish(_ section: Section) {
        let model = self[section]
        letGo(of: model)
        model.notice = nil
        if section == .search {
            model.phase = search.isBlank ? .intro : .results
            return
        }
        if section == .freezer {
            model.phase = freezer.isEmpty ? .intro : .results
            return
        }
        // Back to the plan: what is done is marked there, the rest still waits.
        if section == .assistant {
            model.phase = .results
            assistant.goOn()
            return
        }
        // The reading has gone on meanwhile, and what it found since is there.
        model.phase = section == .home && !awaited.isEmpty ? .scanning : hasLooked(section) ? .results : .intro
    }
    /// "Tayyor" on the page of one piece. Where nothing is left to clean the home page comes up: an empty page leads nowhere.
    func close(_ p: CubePart) {
        let section = main(p).section
        guard p.opensAsList ? lists(p).allSatisfy({ self[$0].items.isEmpty }) : shelves(p).allSatisfy({ $0.size == 0 }) else { return finish(section) }
        goHome()
        // Its own words change only when the page is out of sight. Both in one moment, and SwiftUI often left the old page standing beside the cube of the new one.
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            if self[section].phase == .done, !self[section].isErasing, !self[section].isReturning { finish(section) }
        }
    }
}
