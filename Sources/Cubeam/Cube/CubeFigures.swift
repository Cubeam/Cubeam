import CubeamCore
import Foundation

extension CubePart {
    var section: Section? {
        switch self {
        case .junk: .junk
        case .agents: .agents
        case .developer: .developer
        case .large: .large
        case .apps: .apps
        case .disk: .map
        case .ice: .freezer
        case .back: nil
        }
    }
    init?(_ s: Section) {
        guard let part = Self.allCases.first(where: { $0.section == s.row }) else { return nil }
        self = part
    }
    /// In the order of the arrow keys.
    static let menu: [CubePart] = [.junk, .large, .apps, .disk, .agents, .developer, .ice]
}

/// What goes on in "Umumiy", which is the cube itself.
enum CubeStage: Equatable {
    case start, scanning, found, cleaning, trash, asking, erasing, free
    var isWork: Bool { [.scanning, .cleaning, .erasing].contains(self) }
}

/// What the cube and the names beside it say of one list. There may be thousands of rows, and a page that opens asks several times,
/// so it is counted once, and again only when a row or a tick has changed.
struct CubeSums {
    struct Key: Equatable { let stamp: Int, copies: Int, ticks: Int, leaving: Set<String> }
    /// Not on its way out yet: how much that is, how much of it is ticked, and whether there is anything at all.
    var left: Int64 = 0, ticked: Int64 = 0, isEmpty = true
    /// Of the large files: with those saved more than once, and a file that is in both lists only once.
    var both: Int64 = 0
    var strips: [CubeFacts.Strip] = []
    /// The apps on the cube by their seats, and how many nobody opened for a month, also those there is no tile for.
    var tiles: [Int: CubeFacts.Tile] = [:], idle = 0
}

extension AppModel {
    private func sums(_ s: Section) -> CubeSums {
        let m = self[s], key = CubeSums.Key(stamp: m.stamp, copies: s == .large ? self[.copies].stamp : 0, ticks: m.ticks, leaving: leaving)
        if let known = m.sums, known.key == key { return known.sums }
        var sums = CubeSums()
        for i in m.items where !leaving.contains(i.id) { sums.isEmpty = false; sums.left += i.size }
        sums.ticked = m.selected.reduce(0) { leaving.contains($1.id) ? $0 : $0 + $1.size }
        if s == .apps {
            let idle = AppWall.idle(m.apps.filter { !leaving.contains($0.id) }), ids = Set(idle.map(\.id))
            // What is ticked goes, so it is there too, however lately it was opened.
            let going = m.apps.filter { !$0.isGone && m.selection.contains($0.id) && !leaving.contains($0.id) && !ids.contains($0.id) }.prefix(AppWall.room)
            sums.idle = idle.count
            sums.tiles = Self.seated((idle.prefix(AppWall.room - going.count) + going).map { .init(path: $0.app.url.path, isTicked: m.selection.contains($0.id)) })
        } else if s == .large {
            let ids = Set(m.items.map(\.id))
            sums.both = self[.copies].groups.flatMap(\.sets).flatMap(\.extras).filter { !ids.contains($0.id) }.reduce(m.found) { $0 + $1.size }
        } else { sums.strips = Self.strips(m.groups.map(\.items), m.selection, leaving) }
        m.sums = (key, sums)
        return sums
    }

    private static func seated(_ tiles: [CubeFacts.Tile]) -> [Int: CubeFacts.Tile] { Dictionary(zip(AppWall.seats(tiles.count), tiles)) { a, _ in a } }

    var cubeStage: CubeStage {
        let m = self[.home]
        switch m.phase {
        case .intro: return .start
        case .scanning: return .scanning
        case .results: return .found
        case .cleaning: return .cleaning
        case .done:
            if m.isErasing { return .erasing }
            if m.outcome.erased || m.outcome.trashed.isEmpty && !m.outcome.removed.isEmpty { return .free }
            return .trash
        }
    }
    private static let notes = DispatchQueue(label: "notes", qos: .utility)
    /// What can go now, written down for the menu bar whenever a check or a cleaning has ended and when the person turns to something else.
    func leaveNote() {
        guard [.found, .trash, .free].contains(cubeStage), let at = lookedAt(.home) else { return }
        // Half a list would take from the panel what it has.
        guard awaited.isEmpty, noticePanel() else { return }
        // Everything found, with its ticks. What the panel does not take itself it names, and leads here.
        let told = parts.filter(isTold), all = told.flatMap { self[$0].items }.filter { !leaving.contains($0.id) }
        let on = Set(told.flatMap { self[$0].selected.map(\.id) }), own = CleanItem.once(all.filter(QuickClean.fits)), off = Set(own.lazy.filter { !on.contains($0.id) }.map(\.id))
        let note = JunkNote.of(all, off: off, at: at, home: workspace.home.path, isPartial: asksForAccess), store = BarStore(), workspace = workspace
        let ids = own.map { off.contains($0.id) ? "-" + $0.id : $0.id }, isNew = store.junk != note || ids != toldItems
        if store.junk != note { store.junk = note }
        toldItems = ids
        // An older version of the app may have left the list, and then the panel cannot use it.
        Self.notes.async { let quick = QuickWords.quick(workspace); if isNew || !quick.hasList { quick.leave(own, off: off, at: at) } }
    }

    /// The pieces that lead somewhere on this Mac.
    var cubeMenu: [CubePart] { CubePart.menu.filter { p in p.section.map { !$0.isForDevelopers || showsDeveloper } ?? false } }

    /// Whether its list is known to the cube: while the Mac is read anew the pieces light up one after another.
    private func isTold(_ s: Section) -> Bool {
        if awaited.contains(s) { return false }
        // Its own page may have been opened first.
        return self[.home].phase == .intro ? self[s].readAt != nil && read.contains(s) : hasLooked(s)
    }
    /// What the home page knows by now of a part that is still being read.
    private func arrived(_ s: Section) -> [CleanItem] { awaited.contains(s) ? self[s].arrivals.items.filter { !leaving.contains($0.id) } : [] }

    /// Ticked here or in the sections, and not moved yet.
    var pendingSize: Int64 {
        let told = parts.filter { awaited.contains($0) || isTold($0) }
        // Only large files and apps can stand in another list too, and nobody but the person ticks those.
        if leaving.isEmpty, self[.large].selection.isEmpty, self[.apps].selection.isEmpty { return told.reduce(0) { $0 + (awaited.contains($1) ? self[$1].arrivals.size : self[$1].selectedSize) } }
        return CleanItem.once(told.flatMap(going)).reduce(0) { leaving.contains($1.id) ? $0 : $0 + $1.size }
    }
    /// Found but not ticked, apart from large files and apps, which nobody calls junk.
    var undecidedSize: Int64 { safeParts.reduce(0) { isTold($1) ? $0 + max(0, self[$1].found - self[$1].selectedSize) : $0 } }
    /// In the Trash because of Cubeam, and still taking its room there.
    var trashSize: Int64 {
        waitingSize + sections.values.reduce(0) { sum, m in
            guard m.phase == .done, m.section != .freezer else { return sum }
            let all = m.outcome.trashed.reduce(0) { $0 + $1.item.size }
            return sum + max(0, all - (m.isErasing ? m.meter?.progress.bytes ?? 0 : 0))
        }
    }

    /// The figures of this Mac, as the cube shows them.
    var cube: CubeFacts {
        var f = CubeFacts()
        let asked = page == .search || page == .assistant ? self[current] : nil, work = asked.flatMap(work)
        let stage = work ?? cubeStage, gb = { (b: Int64) in Float(Double(b) / 1e9) }
        f.stand = stand
        f.lone = listed
        f.isChecked = stage != .start && stage != .scanning
        f.isFree = stage == .free
        f.full = disk.map { Float($0.used) / Float(max(1, $0.total)) } ?? 0.5
        for p in CubePart.allCases {
            guard let s = p.section, p != .disk, p != .ice else { continue }
            guard !s.isForDevelopers || showsDeveloper else { f.hidden.insert(p); continue }
            let new = arrived(s)
            if !new.isEmpty, p != .apps {
                // Not the whole of it yet, and the light grows with every thing that comes.
                f.holding.insert(p)
                f.strips[p] = p == .large ? [.init(gb: gb(SectionModel.total(new)))] : Self.strips(Dictionary(grouping: new, by: \.group).values.map { $0 }, self[s].arrivals.ticked, leaving)
                continue
            }
            guard isTold(s) else { continue }
            let sums = sums(s)
            switch p {
            case .apps: f.apps = sums.tiles
            case .large:
                // One light for all of them, and it only gets brighter with ticks: whether they go is for the person to say.
                let all = sums.left
                guard all > 0 else { break }
                f.holding.insert(p)
                f.ticked = Float(sums.ticked) / Float(all)
                // Beside what waits in the Trash, and when all is clean, only a line of it is left.
                f.strips[p] = [.init(gb: [.trash, .asking, .erasing, .free].contains(stage) ? min(0.24, gb(all)) : gb(all))]
            default:
                if !sums.isEmpty { f.holding.insert(p) }
                f.strips[p] = sums.strips
            }
        }
        f.waiting = gb(trashSize + (stage == .start ? 0 : pendingSize) + (stage == .cleaning ? leavingSize : 0))
        if stage == .scanning || asked != nil && isReading { f.looking = CubePart.menu.filter { p in p.section.map { parts.contains($0) && isLooking($0) } ?? false } }
        if page == .history, self[.history].phase == .scanning { f.looking = [.disk] }
        guard let asked, work == nil else { return f }
        switch (page, assistant.stage) {
        case (.search, _): if !search.isBlank { light(&f, by: asked.items, asked.selection) }
        case (_, .waiting), (_, .review):
            let going = assistant.going.flatMap { if case .items(let all) = $0.target { all } else { [CleanItem]() } }
            // It thinks about these, one after another.
            if assistant.stage == .waiting { f.looking = CubePart.menu.filter { p in going.contains { CubePart($0) == p } } } else { light(&f, by: going, []) }
        case (_, .plan): if assistant.hasList { light(&f, by: asked.items, asked.selection) }
        default: break
        }
        return f
    }

    /// The answer to a question, seen on the cube: only the pieces it is about hold light.
    private func light(_ f: inout CubeFacts, by items: [CleanItem], _ on: Set<String>) {
        let ids = Set(items.map(\.id)), gb = { (b: Int64) in Float(Double(b) / 1e9) }
        // What lies in another one of them is counted with it.
        let all = items.filter { !leaving.contains($0.id) && $0.parentID.map(ids.contains) != true }
        (f.isChecked, f.holding, f.strips, f.ticked, f.apps) = (true, [], [:], 0, [:])
        for (part, own) in Dictionary(grouping: all, by: { CubePart($0) ?? .back }) where part.isMouth {
            let sizes = own.map(\.size).sorted(by: >), sum = sizes.reduce(0, +)
            f.holding.insert(part)
            if part == .large {
                f.strips[part] = [.init(gb: gb(sum))]
                f.ticked = Float(own.reduce(0) { on.contains($1.id) ? $0 + $1.size : $0 }) / Float(max(1, sum))
            } else { f.strips[part] = sizes.prefix(5).map { .init(gb: gb($0)) } + (sizes.count > 5 ? [.init(gb: gb(sizes.dropFirst(5).reduce(0, +)), age: 0.5)] : []) }
        }
        let apps = all.filter { if case .application = $0.kind { true } else { false } }.sorted { $0.size > $1.size }.prefix(AppWall.room)
        f.apps = Self.seated(apps.map { .init(path: $0.url.path, isTicked: on.contains($0.id)) })
        f.waiting = gb(trashSize + all.reduce(0) { on.contains($1.id) ? $0 + $1.size : $0 })
    }

    /// The ticked things of a section by group, the largest first. What does not fit is one strip.
    private static func strips(_ groups: [[CleanItem]], _ ticked: Set<String>, _ leaving: Set<String>) -> [CubeFacts.Strip] {
        let gb = { (b: Int64) in Float(Double(b) / 1e9) }
        let all = groups.compactMap { g -> (size: Int64, age: Float)? in
            var size: Int64 = 0, last = Date.distantPast
            for i in g where ticked.contains(i.id) && !leaving.contains(i.id) {
                size += i.size
                last = max(last, i.lastUsed ?? .distantPast)
            }
            guard size > 0 else { return nil }
            return (size, last == .distantPast ? 0.2 : Float(min(1, max(0, -last.timeIntervalSinceNow / 31_536_000))))
        }
        .sorted { $0.size > $1.size }
        let rest = all.dropFirst(6).reduce(0) { $0 + $1.size }
        return all.prefix(6).map { .init(gb: gb($0.size), age: ($0.age * 20).rounded() / 20) } + (rest > 0 ? [.init(gb: gb(rest), age: 0.5)] : [])
    }

    // MARK: Words

    /// The second line of a name on the cube.
    func figure(_ p: CubePart) -> String {
        guard let s = p.section else { return "" }
        let m = self[s], isDone = [.trash, .asking, .erasing].contains(cubeStage)
        switch p {
        case .disk: return disk.map { tr("\(Format.size($0.free)) böş") } ?? ""
        case .ice: return freezer.frozen.isEmpty ? "" : tr("\(freezer.frozen.count) ta loyiha")
        case .back: return ""
        default: break
        }
        // Another page of this section is at work.
        if m.phase == .cleaning || m.meter != nil { return tr("Jarayon davom etmoqda") }
        if awaited.contains(s) {
            if p == .apps, m.appsSeen > 0 { return tr("\(m.appsSeen) ta ilova") }
            let size = p == .large ? SectionModel.total(arrived(s)) : going(s).reduce(0) { leaving.contains($1.id) ? $0 : $0 + $1.size }
            return size > 0 ? Format.size(size) : tr("Tekşirilmoqda")
        }
        if cubeStage != .cleaning, isLooking(s) { return tr("Tekşirilmoqda") }
        guard isTold(s) else { return cubeStage == .start || cubeStage == .scanning ? "" : tr("Tekşirilmagan") }
        let sums = sums(s)
        // The count of all of them is said above the cube to whoever points here.
        if p == .apps { return sums.idle > 0 ? tr("\(sums.idle) tasi bir oy oçilmagan") : tr("\(m.apps.count { !$0.isGone }) ta ilova") }
        if p == .large { return sums.both > 0 ? Format.size(sums.both) : tr("toza") }
        if sums.left == 0 { return isDone && self[.home].outcome.trashed.contains { CubePart($0.item) == p } ? tr("Savatda") : tr("toza") }
        let stays = leaving.isEmpty ? m.found : SectionModel.total(m.items.filter { !leaving.contains($0.id) })
        return sums.ticked > 0 ? Format.size(sums.ticked) : tr("\(Format.size(stays)) qoladi")
    }

    /// What is said under the cube of the app that lies there while somebody points at it.
    func pointed(at path: String) -> (name: String, line: String)? {
        guard let one = self[.apps].apps.first(where: { $0.app.url.path == path }) else { return nil }
        // A longer one would reach the words of the next pieces. In the list it stands in full.
        let name = one.app.name.count > 24 ? one.app.name.prefix(23).trimmingCharacters(in: .whitespaces) + "…" : one.app.name
        return (name, Format.ago(one.opened).map { tr("\($0) oçilgan") } ?? Format.size(one.total))
    }

    func lookedWhen(_ s: Section) -> String {
        guard let at = lookedAt(s) else { return tr("Tekşiruv ötkazilmagan") }
        let days = Format.days(since: at)
        return days > 0 ? tr("\(days) kundan beri tekşirilmagan") : tr("Bugun tekşirilgan")
    }

    /// More about a piece that somebody points at.
    func detail(_ p: CubePart) -> String {
        guard let s = p.section else { return "" }
        let m = self[s]
        if let notice = m.notice { return notice.text }
        switch p {
        case .disk:
            if history.forecast.isNear, let pace = history.forecast.pace { return HistoryText.fact(pace) }
            return disk.map { tr("Disk hajmi \(Format.size($0.total))") } ?? ""
        case .ice, .back: return tr("Uzoq vaqt oçilmagan loyihalar siqiladi")
        default: break
        }
        if awaited.contains(s) {
            if p == .apps, m.appsSeen > 0 { return tr("Qoldiq fayllari aniqlanmoqda") }
            let count = arrived(s).count { $0.parentID == nil }
            return count == 0 ? tr("Tekşirilmoqda") : p == .large ? tr("\(count) ta katta fayl") : tr("\(count) ta topildi")
        }
        guard isTold(s) else { return isLooking(s) ? tr("Tekşirilmoqda") : lookedWhen(s) }
        let ticked = m.selection.isEmpty ? "" : ", " + tr("\(Format.size(m.selectedSize)) tanlangan")
        switch p {
        case .large: return tr("\(m.items.count) ta katta fayl") + ticked
        case .apps: return tr("\(m.apps.count { !$0.isGone }) ta ilova") + ticked
        default:
            let count = m.items.count { $0.parentID == nil }
            if count == 0 { return tr("Keraksiz fayllar aniqlanmadi") }
            return m.found > m.selectedSize && m.selectedSize > 0 ? tr("\(count) ta topildi, jami \(Format.size(m.found))") : tr("\(count) ta topildi")
        }
    }
}

extension CubePart {
    /// Which piece a thing came from.
    init?(_ item: CleanItem) {
        switch item.kind {
        case .junk: self = .junk
        case .largeFile, .copy: self = .large
        case .application, .trace: self = .apps
        case .worktree, .buildCache, .agent, .pieces: self = .agents
        case .developer, .simulator, .tool, .launcher: self = .developer
        case .project, .thawed: self = .ice
        }
    }
}
