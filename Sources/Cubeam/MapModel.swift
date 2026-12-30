import CubeamCore
import Observation
import SwiftUI
import Synchronization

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
    /// What a folder holds beside its largest things. In one with thousands of equal files that is most of it, so it is not called small.
    static func small(_ count: Int) -> String { count > 0 ? tr("Qolgan \(count.formatted(.number.locale(Format.locale))) tasi") : tr("Qolganlari") }
    static func more(_ count: Int) -> String { tr("Yana \(count) ta") }
    static func gain(_ size: Int64) -> String { tr("\(Format.size(size)) böşaydi") }
    /// The same words behind a comma.
    static func later(_ words: String) -> String { words.prefix(1).lowercased() + words.dropFirst() }
    static var stale: String { tr("Tozalaşdan oldingi holat") }
    static var reveal: String { tr("Finderʼda körsatiş") }
    static let macOS = "macOS"
    static var swap: String { tr("Xotiraga siğmagani") }
    static var guarded: String { tr("Himoyalangan qism") }
    static var systemHelp: String { tr("macOS, uning xizmat fayllari va himoyalangan papkalar") }
    static var sharedHelp: String { tr("Bir neça nusxa uçun umumiy joy. Barça nusxalar öçirilganda böşaydi") }
    static var closed: String { tr("Barça papkalarni köriş uçun töliq disk ruxsati kerak") }
    static func cleanIn(_ section: String) -> String { tr("“\(section)” bölimida tozalanadi") }
    static func cleanIn(_ section: String, part: Int64) -> String { tr("\(Format.size(part)) qismi “\(section)” bölimida tozalanadi") }
    static func cleanIn(_ section: String, part: Int64, byHand: Int64) -> String {
        part >= MapModel.worth ? tr("“\(section)” bölimida \(Format.size(part)) tozalanadi, \(Format.size(byHand)) qölda tanlanadi") : tr("“\(section)” bölimida \(Format.size(byHand)) qölda tanlanadi")
    }
    static func spare(_ size: Int64) -> String { tr("Yana \(Format.size(size)) böşatiş mumkin") }
    static func byHand(_ size: Int64) -> String { tr("\(Format.size(size)) qölda tanlanadi") }
    static func share(_ part: Double) -> String {
        part < 0.01 ? "<1%" : "\(Int((part * 100).rounded()))%"
    }

    static func name(_ thing: DiskThing) -> String {
        guard thing.gathered.isEmpty else { return thing.name.text.isEmpty ? more(thing.gathered.count) : thing.name.text }
        return switch thing.kind {
        case .disk: disk
        case .home: home
        case .system: system
        case .macOS: macOS
        case .swap: swap
        case .guarded: guarded
        case .shared: shared
        case .free: free
        case .small: small(thing.count)
        case .snapshots, .folder, .file: thing.name.text
        }
    }
    /// The same words, and where the thing lies: its name is not that of its folder, so whoever looks for it needs this.
    static func placed(_ words: String, _ thing: DiskThing, home: String) -> String {
        let all = thing.paths
        guard let first = all.first else { return words }
        return all.count > 1 ? tr("\(words), \(all.count) ta joyda") : words + ", " + (first == home ? "~" : first.hasPrefix(home + "/") ? "~" + first.dropFirst(home.count) : first)
    }
    /// The same in the few words a row has room for, where a path would say nothing.
    static func line(_ thing: DiskThing) -> String? {
        switch thing.kind {
        case .macOS: tr("tizim va uning yuklamalari")
        case .swap: tr("xotiradan köçirilgan")
        case .guarded: tr("macOS yopib qöygan")
        case .folder where thing.paths.first?.hasPrefix("/System/") == true: thing.about.map { $0.text.prefix(1) == "X" ? $0.text : $0.text.prefix(1).lowercased() + $0.text.dropFirst() }
        default: nil
        }
    }
    /// What it is and where it goes, for what is not opened. nil where nobody knows for certain.
    static func about(_ thing: DiskThing) -> String? {
        switch thing.kind {
        case .system: systemHelp
        case .macOS: tr("Tizimning özi va u yuklab olgan qismlar")
        case .swap: tr("Xotiradan diskka köçirilgan qism")
        case .guarded: tr("Qidiruv indeksi, xizmat bazalari va ruxsat berilmagan papkalar")
        case .shared: sharedHelp
        default: thing.about?.text
        }
    }
}

extension DiskThing {
    /// Of one with many places the largest ones: a dozen windows help nobody.
    @MainActor func reveal() { NSWorkspace.shared.activateFileViewerSelecting(places.prefix(3).compactMap(\.url)) }
}

/// Brings what the reading threads tell to the page. Only the newest: a busy page does not get a pile of old ones.
private final class RiseLetters: Sendable {
    private let newest = Mutex<(now: Rising?, seen: Int)>((nil, -1))
    private let tell: @MainActor @Sendable (RiseLetters, Rising) -> Void
    init(_ tell: @escaping @MainActor @Sendable (RiseLetters, Rising) -> Void) { self.tell = tell }
    func put(_ r: Rising) {
        let isFirst = newest.withLock { n in
            guard r.entries >= n.seen else { return false }
            defer { (n.now, n.seen) = (r, r.entries) }
            return n.now == nil
        }
        guard isFirst else { return }
        DispatchQueue.main.async { MainActor.assumeIsolated { if let r = self.newest.withLock({ n in defer { n.now = nil }; return n.now }) { self.tell(self, r) } } }
    }
}

@MainActor @Observable
final class MapModel {
    private(set) var map: DiskMap?
    /// From the disk down to what is open.
    private(set) var path: [DiskThing] = [] { didSet { look() } }
    /// Everything in what is open, the largest first. Named once for every step and not with every picture.
    private(set) var things: [DiskThing] = []
    /// Where those lie that have the name of another one in the same folder.
    private(set) var twins: [Int: Phrase] = [:]
    /// What is spoken of below the list: it is one thing, and there is no way into it.
    private(set) var picked: DiskThing?
    /// Something was cleaned since the disk was read.
    var isStale = false
    /// What the sections have found that can surely go. Nothing while none of them has looked.
    private(set) var spare = SpareRoom.none
    /// What they have found and leave to the person, without anything that is counted above.
    private(set) var byHand = SpareRoom.none
    /// The same for each of them.
    private struct Find: Equatable { var section: Section, room: SpareRoom, byHand: SpareRoom }
    private var finds: [Find] = []
    /// Less is not worth a word.
    nonisolated static let worth: Int64 = 100_000_000
    func know(_ all: [(section: Section, items: [CleanItem])]) {
        let items = all.flatMap { $0.items }, sure = SpareRoom(items)
        let now = all.map { Find(section: $0.section, room: SpareRoom($0.items), byHand: SpareRoom($0.items, byHand: true).without(sure)) }
        guard now != finds else { return }
        finds = now
        (spare, byHand) = (sure, SpareRoom(items, byHand: true).without(sure))
        // Some of what is shown there may be gone now.
        if isSpare { showSpare(isByHand: isByHand) }
    }
    /// The section that has found what can go in a thing, how much, and where most of it lies. Where only one of the two sorts is shown, the other is not spoken of.
    func found(in thing: DiskThing) -> Cleaner? {
        func size(_ f: Find, _ measure: (SpareRoom) -> Int64) -> (sure: Int64, byHand: Int64) { (isByHand ? 0 : measure(f.room), isSpare && !isByHand ? 0 : measure(f.byHand)) }
        func sum(_ s: (sure: Int64, byHand: Int64)) -> Int64 { s.sure + s.byHand }
        guard let best = finds.map({ f in (find: f, size: size(f) { $0.size(in: thing) }) }).max(by: { sum($0.size) < sum($1.size) }), sum(best.size) > 0,
              let place = thing.places.max(by: { a, b in sum(size(best.find) { $0.size(in: a.path, of: a.size) }) < sum(size(best.find) { $0.size(in: b.path, of: b.size) }) }) else { return nil }
        return Cleaner(section: best.find.section, size: best.size.sure, path: place.path, isAll: Double(best.size.sure) >= 0.9 * Double(thing.size), byHand: best.size.byHand)
    }
    /// Among what can be freed nothing is left to look into: a thing leads on to the section that can clean it.
    func way(on thing: DiskThing) -> Cleaner? { isSpare && !thing.canOpen ? found(in: thing) : nil }
    /// The cubes of this moment, made anew only when something in them has changed.
    @ObservationIgnored private var kept: (key: OrbitKey, facts: OrbitFacts)?
    func readKept(_ key: OrbitKey) -> OrbitFacts? { kept?.key == key ? kept?.facts : nil }
    func keep(_ key: OrbitKey, _ facts: OrbitFacts) { kept = (key, facts) }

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
    /// The free room of the disk, also inside a folder.
    var room: Int64? { free ?? path.first.flatMap { disk in map?.names.things(in: disk).first { $0.kind == .free }?.size } }
    var focus: DiskThing? { path.last }
    var isAtTop: Bool { path.count < 2 }

    // MARK: While the disk is read

    /// What is counted by now. nil while nobody reads it.
    private(set) var rise: Rising? { didSet { if let rise { risen = rise } } }
    /// The last of it stays for the page while it goes away.
    private(set) var risen = Rising()
    /// All there is on the disk.
    private(set) var whole: Int64 = 0
    @ObservationIgnored private var letters: RiseLetters?
    /// How many files and folders there are, so that a share of them is no guess.
    @ObservationIgnored private var entries: Int?
    /// How much of the disk is read. nil when nobody can tell.
    var riseShare: Double? { entries.map { min(1, Double(risen.entries) / Double(max(1, $0))) } }
    /// The page changes together with the press, before the first folder is read.
    func begin(whole: Int64, entries: Int?) { (letters, rise, self.whole, self.entries) = (nil, Rising(), whole, entries) }
    func follow() -> @Sendable (Rising) -> Void {
        let own = RiseLetters { [weak self] letters, now in if let self, self.letters === letters { rise = now } }
        letters = own
        return { own.put($0) }
    }
    func stopFollowing() { (letters, rise) = (nil, nil) }

    /// How often the disk was read.
    private(set) var reading = 0
    func show(_ map: DiskMap) {
        self.map = map
        reading += 1
        isStale = false
        path = [map.names.disk(map)]
    }
    private func look() {
        things = if let map, let focus { map.names.things(in: focus) } else { [] }
        // The small ones stand in a cube of their own, but in the same folder as the large.
        let folder = path.last { $0.gathered.isEmpty || $0.isSpare }, all = folder?.id == focus?.id ? things : folder.flatMap { map?.names.things(in: $0) } ?? []
        twins = map?.names.twins(all) ?? [:]
        picked = nil
    }

    /// Opens what can be opened. Anything else is told about, until it is pressed again.
    func press(_ thing: DiskThing) {
        guard things.contains(where: { $0.id == thing.id }) else { return }
        if thing.canOpen { path.append(thing) } else if thing.kind != .small, thing.kind != .free { picked = picked?.id == thing.id ? nil : thing }
    }
    /// All from this place in the order of sizes on, which stand in one cube, opened like a folder.
    func gather(from first: Int) {
        let all = cubes
        guard first > 0, first < all.count - 1 else { return }
        path.append(DiskThing(gathering: Array(all[first...])))
    }
    /// Only what can be freed, out of all folders: what surely can go, or what the person chooses.
    func showSpare(isByHand: Bool = false) {
        guard let map, let disk = path.first else { return }
        let room = isByHand ? byHand : spare, all = map.names.loose(in: disk, room)
        showsByHand = isByHand
        if !all.isEmpty { path = [disk, DiskThing(gathering: all, name: isByHand ? "Qölda tanlanadi" : "Böşatiş mumkin", size: room.total)] } else if isSpare { path = [disk] }
    }
    /// Nothing but that is shown now.
    var isSpare: Bool { path.contains(where: \.isSpare) }
    /// And of the two sorts it is the one that waits for the person.
    var isByHand: Bool { showsByHand && isSpare }
    private var showsByHand = false
    func drop() { if picked != nil { picked = nil } }
    /// One step back: first the thing that is told about is let go, and only then the way leads up.
    func climb() { if picked != nil { picked = nil } else if path.count > 1 { path.removeLast() } }
    func go(to thing: DiskThing) {
        guard let i = path.firstIndex(where: { $0.id == thing.id }) else { return }
        path = Array(path[...i])
    }

    /// A section that can clean a thing safely, and how much of it lies where that section looks. The map itself never removes anything.
    struct Cleaner: Equatable { var section: Section, size: Int64, path: String, isAll: Bool, byHand: Int64 = 0 }
    /// The app whose passing files these are. Where its page was read already, only what stands in its list counts.
    func keeper(of thing: DiskThing, among apps: [InstalledApp]?) -> Cleaner? {
        guard let own = map?.names.app(keeping: thing) else { return nil }
        if let apps, apps.first(where: { $0.app.url.path == own.path })?.keepsPassing(in: thing.paths) != true { return nil }
        return Cleaner(section: .apps, size: own.size, path: own.path, isAll: Double(own.size) >= 0.9 * Double(thing.size))
    }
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
