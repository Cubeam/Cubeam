import CubeamCore
import Observation
import SwiftUI

/// Everything the map says, in one place.
enum MapText {
    static var disk: String { tr("Disk") }
    static var home: String { tr("Uy papkasi") }
    static var system: String { tr("macOS va boşqalar") }
    static var shared: String { tr("Umumiy nusxalar") }
    static var free: String { tr("Böş joy") }
    /// The name of all of them together: only macOS's own are called after it.
    static func snapshots(_ all: [DiskSnapshot]) -> String { all.allSatisfy(\.isByMacOS) ? tr("macOS nusxalari") : tr("Disk nusxalari") }
    static func snapshotsAbout(_ all: [DiskSnapshot]) -> String {
        guard let newest = all.first else { return "" }
        return all.count == 1 ? tr("\(1) ta, \(Format.moment(newest.made))") : tr("\(all.count) ta, eng yangisi \(Format.moment(newest.made))")
    }
    static func finder(_ counted: Int64, more: Int64) -> String { tr("Finderʼda \(Format.size(counted)) körsatiladi: yana \(Format.size(more)) joyni macOS kerak bölganda özi böşatadi") }
    static func small(_ count: Int) -> String { tr("\(count.formatted(.number.locale(Format.locale))) ta kiçik fayl") }
    static var stale: String { tr("Tozalaşdan oldingi holat") }
    static var reveal: String { tr("Finderʼda körsatiş") }
    static var systemHelp: String { tr("macOS, uning xizmat fayllari va himoyalangan papkalar") }
    static var sharedHelp: String { tr("Bir neça nusxa uçun umumiy joy. Barça nusxalar öçirilganda böşaydi") }
    static var closed: String { tr("Barça papkalarni köriş uçun töliq disk ruxsati kerak") }
    static func cleanIn(_ section: String) -> String { tr("“\(section)” bölimida tozalanadi") }
    static func cleanIn(_ section: String, part: Int64) -> String { tr("\(Format.size(part)) qismi “\(section)” bölimida tozalanadi") }
    static func share(_ part: Double) -> String {
        part < 0.01 ? "<1%" : "\(Int((part * 100).rounded()))%"
    }

    static func name(_ thing: DiskThing) -> String {
        switch thing.kind {
        case .disk: disk
        case .home: home
        case .system: system
        case .shared: shared
        case .free: free
        case .small: small(thing.count)
        case .snapshots, .folder, .file: thing.name.text
        }
    }
    /// All that have no column of their own. Where that is only the small files, it is their name: "1 more" would hide how many they are.
    static func others(_ all: [DiskThing]) -> String { all.count == 1 ? name(all[0]) : tr("Yana \(all.count.formatted(.number.locale(Format.locale))) ta") }
    /// The same words, and where the thing lies: its name is not that of its folder, so whoever looks for it needs this.
    static func placed(_ words: String, _ thing: DiskThing, home: String) -> String {
        let all = thing.paths
        guard let first = all.first else { return words }
        return all.count > 1 ? tr("\(words), \(all.count) ta joyda") : words + ", " + (first == home ? "~" : first.hasPrefix(home + "/") ? "~" + first.dropFirst(home.count) : first)
    }
    /// What it is and where it goes, for what is not opened. nil where nobody knows for certain.
    static func about(_ thing: DiskThing) -> String? {
        switch thing.kind { case .system: systemHelp; case .shared: sharedHelp; default: thing.about?.text }
    }
}

extension DiskThing {
    /// Of one with many places the largest ones: a dozen windows help nobody.
    @MainActor func reveal() { NSWorkspace.shared.activateFileViewerSelecting(places.prefix(3).compactMap(\.url)) }
}

@MainActor @Observable
final class MapModel {
    private(set) var map: DiskMap?
    /// From the disk down to what is open.
    private(set) var path: [DiskThing] = [] { didSet { look() } }
    /// Everything in what is open, the largest first. Named once for every step and not with every picture.
    private(set) var things: [DiskThing] = []
    /// The one that is spoken of: it is one thing, and there is no way into it.
    private(set) var picked: DiskThing?
    /// Something was cleaned since the disk was read.
    var isStale = false

    /// Free room at this moment. The map knows only what it was when the disk was read, and other pages would say something else.
    var free: Int64?

    /// The newest first.
    private(set) var snapshots: [DiskSnapshot] = []
    /// What this app has erased and they keep. All that is known of their size.
    private(set) var held: Int64 = 0
    /// The free room as Finder counts it.
    private(set) var finder: Int64?
    func look(at snapshots: [DiskSnapshot], held: Int64, finder: Int64?) {
        if self.snapshots != snapshots { self.snapshots = snapshots }
        if self.held != held { self.held = held }
        if self.finder != finder { self.finder = finder }
    }
    /// How much more than there is Finder tells of, when that is worth a word.
    var finderMore: Int64? {
        guard let free, let finder, finder - free >= 1_000_000_000 else { return nil }
        return finder - free
    }

    var isEmpty: Bool { map == nil }
    var focus: DiskThing? { path.last }
    var isAtTop: Bool { path.count < 2 }

    func show(_ map: DiskMap) {
        self.map = map
        isStale = false
        path = [map.names.disk(map)]
    }
    private func look() {
        things = if let map, let focus { map.names.things(in: focus) } else { [] }
        picked = nil
    }

    /// Opens what can be opened. Anything else is spoken of, until it is pressed again.
    func press(_ thing: DiskThing) {
        guard things.contains(where: { $0.id == thing.id }) else { return }
        if thing.canOpen { path.append(thing) } else if thing.kind != .small, thing.kind != .free { picked = picked?.id == thing.id ? nil : thing }
    }
    func drop() { if picked != nil { picked = nil } }
    /// One step back: first to all things of the folder, and only then up.
    func climb() { if picked != nil { picked = nil } else if path.count > 1 { path.removeLast() } }
    func go(to thing: DiskThing) {
        guard let i = path.firstIndex(where: { $0.id == thing.id }) else { return }
        path = Array(path[...i])
    }

    /// A section that can clean a thing safely, and how much of it lies where that section looks. The map itself never removes anything.
    struct Cleaner: Equatable { var section: Section, size: Int64, path: String, isAll: Bool }
    nonisolated static func cleaner(of thing: DiskThing, in w: Workspace) -> Cleaner? {
        var found: [Section: Cleaner] = [:]
        let heart = thing.canOpen ? thing.places[0].children.first : thing.heart
        let isOwn = heart.map { $0.kind == .file && $0.size >= LargeFileScanner.minimum && !LargeFileScanner.isPart(URL(filePath: $0.path), home: w.home) } == true
        for place in thing.places {
            guard !place.path.isEmpty, let s = cleaner(place.path, in: w, isOwn: isOwn) else { continue }
            // An app that says itself where its parts are removed knows better than the list of the apps.
            if s == .apps, thing.about != nil { continue }
            found[s, default: Cleaner(section: s, size: 0, path: place.path, isAll: false)].size += place.size
        }
        guard var best = found.values.max(by: { $0.size < $1.size }) else { return nil }
        best.isAll = Double(best.size) >= 0.9 * Double(thing.size)
        return best
    }

    /// The same for any path. `isOwn` says that the person's own big files lie there.
    nonisolated static func cleaner(_ path: String, in w: Workspace, isOwn: Bool) -> Section? {
        let p = path + "/", h = w.home.path
        let match: Section? = if AgentScanner.covers(path, home: h) { .agents }
            else if DeveloperScanner.covers(path, in: w) { .developer }
            else if p.hasPrefix(h + "/Library/Caches/") || p.hasPrefix(h + "/Library/Logs/") { .junk }
            else if p.hasPrefix(h + "/Library/Application Support/MobileSync/") { .large }
            // The simulators, and Xcode as a whole. What nobody cleans in it, such as its settings, leads nowhere.
            else if p.hasPrefix(h + "/Library/Developer/CoreSimulator/") || [h + "/Library/Developer/", h + "/Library/Developer/Xcode/"].contains(p) { .developer }
            else if p.hasPrefix("/Applications/") || p.hasPrefix(h + "/Applications/") { .apps }
            else if Workspace.freezerNames.contains(where: { p.hasPrefix("\(h)/\($0)/") }) { .freezer }
            else if isOwn, !p.contains("/."), !p.hasPrefix(h + "/Library/"), p.hasPrefix(h + "/") { .large }
            else { nil }
        return match
    }
}

/// One column of the disk: a thing, or all that have no column of their own.
struct Layer: Identifiable {
    let id: Int
    let size: Int64
    /// nil for the rest.
    var thing: DiskThing?
    /// What the rest is made of.
    var others: [DiskThing] = []
    var isFree: Bool { thing?.kind == .free }
    /// A press leads into it, or for the rest to its list.
    var leads: Bool { thing?.canOpen ?? true }
    @MainActor var title: String { thing.map(MapText.name) ?? MapText.others(others) }
    static let others = -1, snapshots = -2
}

extension MapModel {
    /// What has a name and a size. The free room is no thing.
    private var named: [DiskThing] { things.filter { $0.kind != .free && $0.kind != .small && $0.size > 0 } }
    /// How many of them have a column of their own.
    private var own: Int { DiskColumns.own(of: named.count, isFree: things.contains { $0.kind == .free && $0.size > 0 }, hasSmall: things.contains { $0.kind == .small }) }
    /// All the others: the largest first, and what is too small for a name last.
    var others: [DiskThing] { named.dropFirst(own) + things.filter { $0.kind == .small } }

    /// The columns: by size, on the disk itself with the room that is free among them, and at the end all the others as one.
    var layers: [Layer] {
        let others = others, rest = others.reduce(0) { $0 + $1.size }
        let all = named.prefix(own).map { Layer(id: $0.id, size: $0.size, thing: $0) } + things.filter { $0.kind == .free && $0.size > 0 }.map { Layer(id: $0.id, size: free ?? $0.size, thing: $0) }
        return all.enumerated().sorted { ($1.element.size, $0.offset) < ($0.element.size, $1.offset) }.map(\.element) + (rest > 0 ? [Layer(id: Layer.others, size: rest, others: others)] : [])
    }
}
