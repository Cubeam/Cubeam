import Darwin
import Foundation
import Synchronization

/// One place on the disk map. Never changes after the scan, so views and the renderer share it freely.
public final class DiskNode: Identifiable, Sendable {
    public enum Kind: Sendable, Equatable {
        case disk, home, folder
        /// A file, or a bundle that Finder shows as one file.
        case file
        /// Things too small to draw on their own, folded together.
        case small
        /// Blocks that several copies of a file share (APFS clones). They belong to no single folder.
        case shared
        /// What the disk uses beyond the places the map opens. What is known of it lies inside.
        case system
        /// Of that: macOS with the parts it has downloaded, what did not fit in memory, and what nobody may look into.
        case macOS, swap, guarded
        /// Snapshots of the disk. macOS keeps their size to itself: they are part of `.system`, and this has a size of 0.
        case snapshots
        case free
    }
    /// Unique within one scan.
    public let id: Int
    public let kind: Kind
    public let name: String
    /// Empty when there is no single place to show in Finder.
    public let path: String
    public let size: Int64
    /// Files inside, or how many things `.small` folds together.
    public let count: Int
    /// Biggest first, except on the disk itself, where the system and the free space close the circle.
    public let children: [DiskNode]

    public var url: URL? { path.isEmpty ? nil : URL(filePath: path) }
    public var canOpen: Bool { !children.isEmpty }

    public init(id: Int, kind: Kind, name: String = "", path: String = "", size: Int64, count: Int = 0, children: [DiskNode] = []) {
        self.id = id
        self.kind = kind
        self.name = name
        self.path = path
        self.size = size
        self.count = count
        self.children = children
    }
}

public struct DiskMap: Sendable {
    public let root: DiskNode
    /// Folders macOS did not let us open. Their space is part of `.system`.
    public let closed: Int
    /// What its folders are called by people.
    public let names: DiskNames
    public init(root: DiskNode, closed: Int, names: DiskNames) { self.root = root; self.closed = closed; self.names = names }
}

/// Reads the size of every folder once and keeps those big enough to see.
/// Sizes follow the same rule as the other sections (`BulkMeasure`), so one folder never shows two numbers.
public struct DiskMapScanner: Sendable {
    let workspace: Workspace
    /// Without Full Disk Access some folders only open after a question from macOS, so they are left alone.
    let fullAccess: Bool
    /// Opens a folder. A test puts another one here, which does not answer.
    var list: Census.Lister = Census.lister
    /// Most entries one folder shows; the rest is folded into `.small`.
    static let most = 48
    /// Simulators and other parts macOS downloads. The history must know who asked for them, and on the map they lie in "macOS and the rest".
    static let assets = "/System/Library/AssetsV2"
    /// Where programs put what they need only for a while. macOS keeps these apart from the home folder, and nobody ever looks there.
    static let passing = ["/private/tmp", "/private/var/tmp", "/private/var/folders"]
    /// macOS's own files on the volume of the person: its databases, the picture of the memory for sleep, an update that waits.
    static let own = ["/private/var/db", "/private/var/vm", "/System/Volumes/Data/macOS Install Data"]

    public init(_ workspace: Workspace, fullAccess: Bool) {
        self.workspace = workspace
        self.fullAccess = fullAccess
        #if DEBUG
        if let p = PretendDisk.now { list = p.lister }
        #endif
    }

    var places: [URL] {
        let shared = workspace.trashOverride == nil ? ["/Library", "/opt", "/usr/local", "/Users/Shared"].map { URL(filePath: $0) } : []
        let all = [workspace.home] + workspace.applicationFolders + shared
        // "~/Applications" is already part of the home folder.
        return all.filter { url in !all.contains { $0 != url && SafetyGuard.isInside(url, $0) } }
    }

    /// Other apps' data. Opening these without Full Disk Access makes macOS ask the person each time.
    private var guarded: Set<String> {
        fullAccess ? [] : Set(["Library/Containers", "Library/Group Containers", "Library/Daemon Containers"].map { workspace.home.appending(path: $0).path })
    }

    public func scan(disk: DiskSpace?, progress: @escaping ProgressHandler) async throws -> DiskMap {
        try walk(progress: progress).map(DiskOwners(workspace), disk: disk)
    }

    /// The same walk also tells whose each part is and what has appeared since that moment.
    /// `isQuiet` works with one thread, for when nobody is waiting.
    /// `rising` hears about ten times a second how much of each folder has been counted by then.
    public func read(since: Date, disk: DiskSpace, isQuiet: Bool = false, rising: (@Sendable (Rising) -> Void)? = nil, progress: @escaping ProgressHandler) async throws -> (map: DiskMap, reading: DiskReading, arrivals: [Arrival]) {
        let owners = DiskOwners(workspace), follower = rising.map { Follower(names: DiskNames(owners), tell: $0) }
        let census = begin(DayFinder(since: since, now: .now), ProgressMeter(progress), follower: follower), swap = swap, beyond = isLive ? Kernel.otherVolumes(beside: workspace.home.path) : nil
        // Read with the rest: afterwards the page would have to wait for it.
        if beyond != nil { for path in Self.own { census.addOwn(path) } }
        try census.run(helpers: isQuiet ? 0 : Readers.most - 1)
        census.tellAll()
        let read = census.reading(owners, places: looked, disk: disk, swap: swap)
        try Task.checkCancellation()
        let map = census.map(owners, disk: disk, beyond: beyond.map { Beyond(swap: swap, macOS: max(0, $0 - swap) + census.own) })
        // Whoever has stopped it by now keeps the map that was there.
        try Task.checkCancellation()
        return (map, read.reading, read.arrivals)
    }

    private func walk(progress: @escaping ProgressHandler) throws -> Census {
        let census = begin(nil, ProgressMeter(progress))
        try census.run(helpers: Readers.most - 1)
        return census
    }

    private var isLive: Bool { workspace.trashOverride == nil }
    private var swap: Int64 { isLive ? Kernel.swapFiles() : 0 }
    /// Read together with the history. The map keeps them apart from the person's own folders.
    private var unseen: [String] { isLive ? [Self.assets] + Self.passing : [] }
    /// Every place the history looks at, also one that does not exist yet: when it appears one day, that is growth.
    private var looked: Set<String> {
        let home = workspace.home.path
        return Set((places.map(\.path) + unseen).map { DiskOwners.short($0, home: home) })
    }

    private func begin(_ days: DayFinder?, _ meter: ProgressMeter, keepsFiles: Bool = true, follower: Follower? = nil) -> Census {
        let census = Census(skipping: guarded, days: days, meter: meter, keepsFiles: keepsFiles, follower: follower, list: list)
        for place in places { census.add(place) }
        if days != nil { for path in unseen { census.add(URL(filePath: path), isHidden: true) } }
        return census
    }
}

/// What lies outside every folder of the census and can still be told: the files of moved-out memory, and all that is macOS's own.
struct Beyond: Sendable { var swap: Int64, macOS: Int64 }

// MARK: In several goes

/// How far one go at the disk came.
public enum DiskGo: Sendable {
    case whole(DiskReading, [Arrival])
    /// Kept on the disk. The next go takes up from there.
    case part(folders: Int, waiting: Int)
}

extension DiskMapScanner {
    /// What was begun longer ago than this says too little about one moment.
    static let freshness: Double = 24 * 3600
    /// A Mac that is switched off in the middle loses no more than this many seconds of reading.
    static let pause: Double = 240

    /// The reading for the diary, made with one quiet thread in goes of so many seconds. Whatever ends a go, what has been read by then stays in `file`,
    /// and the next go carries on from there. Whoever has put the reading into the diary takes the file away.
    public func readOn(_ file: URL, for diary: DiskDiary, disk: DiskSpace, seconds: Double, isStopped: @escaping @Sendable () -> Bool = { false }) throws -> DiskGo {
        let meter = ProgressMeter { _ in }, now = Date.now, clock = ProcessInfo.processInfo, end = clock.systemUptime + seconds
        let census: Census, head: CensusPart.Head
        if let part = CensusPart.load(file), part.head.fits(diary, looked, fullAccess, now), let kept = Census(part, skipping: guarded, meter: meter, list: list) {
            (census, head) = (kept, part.head)
        } else {
            head = CensusPart.Head(since: diary.since(now), began: now, disk: disk, swap: swap, places: looked, fullAccess: fullAccess)
            census = begin(DayFinder(since: head.since, now: now), meter, keepsFiles: false)
        }
        while true {
            // The time the Mac sleeps does not count.
            let stop = min(end, clock.systemUptime + Self.pause)
            let isWhole = try census.run(helpers: 0) { clock.systemUptime < stop && !isStopped() }
            guard !isWhole else { break }
            try census.part(head).save(file)
            if isStopped() || clock.systemUptime >= end { return .part(folders: census.count.read, waiting: census.count.waiting) }
        }
        let read = census.reading(DiskOwners(workspace), places: looked, disk: DiskSpace(total: head.total, free: head.free), swap: head.swap)
        return .whole(read.reading, read.arrivals)
    }
}

/// Walks the places with several threads and remembers every folder in flat arrays: a home folder can hold a million of them.
final class Census: Sendable {
    struct Folder {
        var name: String
        var parent: Int32
        var first: Int32 = 0
        var folders: Int32 = 0
        var files: Int32 = 0
        var size: Int64 = 0
        /// Holds a `.git`, so it is a project of its own.
        var isRepository = false
        /// Lies outside the folders a person knows.
        var isHidden = false
    }
    struct Fresh { var folder: Int32; var day: Int32; var bytes: Int64 }
    /// Blocks several files share, and the one file they are put down to: the first of them, but a worktree's only when no other has them.
    /// So nobody grows when a copy goes, and nobody shrinks when one is made.
    struct Clone {
        var inode: UInt64
        var bytes: Int64
        var folder: Int32
        /// When that file arrived, or -1.
        var day: Int32
        var isCopy: Bool
        func comes(before other: Clone) -> Bool { isCopy == other.isCopy ? inode < other.inode : !isCopy }
    }
    struct Big { var folder: Int32; var name: String; var size: Int64 }
    struct Job {
        var index: Int32
        var path: String
        var device: dev_t
        /// macOS gave no answer about it the first time.
        var isSecond = false
        /// While somebody follows: the thing on the disk this folder belongs to, or the step whose folders are things themselves.
        var top: Int32 = -1
        var step: Follower.Step?
        /// Only its size is wanted: it is no folder of the map, nor of the history.
        var isOwn = false
    }
    typealias Lister = @Sendable (String, dev_t, UnsafeMutableRawPointer, Int, Bool, (BulkMeasure.Entry) -> Void) -> BulkMeasure.Listing
    static let lister: Lister = { BulkMeasure.ask($0, $1, $2, $3, arrivals: $4, each: $5) }
    /// After so many second questions in a row without an answer nobody is asked twice any more: each of them costs five seconds.
    static let silence = 3
    struct State {
        var folders: [Folder] = []
        var big: [Big] = []
        var pending: [Job] = []
        var links = Set<UInt64>()
        var clones: [UInt64: Clone] = [:]
        var shared: Int64 { clones.values.reduce(0) { $0 + $1.bytes } }
        var active = 0
        var closed: [Int32] = []
        /// Those of the closed ones nobody refused.
        var unanswered: [Int32] = []
        /// Second questions in a row that got no answer.
        var silent = 0
        var fresh: [Fresh] = []
        var cancelled = false
        /// What macOS keeps for itself, and its files with several names.
        var own: Int64 = 0, ownLinks = Set<UInt64>()
        /// How far each thing on the disk has come. Empty while nobody follows.
        var rise = Rise()

        func path(_ i: Int) -> String {
            var names: [String] = [], at = i
            while true {
                names.append(folders[at].name)
                if folders[at].parent < 0 { break }
                at = Int(folders[at].parent)
            }
            return names.reversed().joined(separator: "/")
        }

        /// The deepest folder that still holds most of these bytes, stopping at what Finder shows as one file.
        func heart(of parts: [(folder: Int32, bytes: Int64)], _ all: Int64) -> Int? {
            var sums: [Int32: Int64] = [:]
            for p in parts {
                var at = p.folder
                while at >= 0 { sums[at, default: 0] += p.bytes; at = folders[Int(at)].parent }
            }
            var best: Int32?
            for (folder, bytes) in sums where bytes * 10 >= all * 6 {
                // Those that hold most of it lie on one line, and a child always comes after its parent.
                if best.map({ folder > $0 }) ?? true { best = folder }
            }
            var at = best ?? -1, out = best
            while at >= 0 {
                if folders[Int(at)].name.hasSuffix(".app") || folders[Int(at)].name.hasSuffix(".photoslibrary") { out = at }
                at = folders[Int(at)].parent
            }
            return out.map(Int.init)
        }
    }
    let state: Mutex<State>
    private let skipping: Set<String>
    private let list: Lister
    private let unread = Unread.now
    private let days: DayFinder?
    private let began: Date
    private let meter: ProgressMeter
    /// Big files are remembered one by one, for the map.
    private let keepsFiles: Bool
    private let follower: Follower?
    /// Smaller files are counted but not remembered one by one.
    private static let bigFile: Int64 = 256_000

    init(skipping: Set<String>, days: DayFinder?, meter: ProgressMeter, keepsFiles: Bool = true, began: Date = .now, follower: Follower? = nil, list: @escaping Lister = Census.lister, state: State = State()) {
        self.list = list
        self.follower = follower
        self.skipping = skipping
        self.days = days
        self.meter = meter
        self.keepsFiles = keepsFiles
        self.began = began
        self.state = Mutex(state)
    }

    var count: (read: Int, waiting: Int) { state.withLock { ($0.folders.count - $0.pending.count, $0.pending.count) } }

    func add(_ url: URL, isHidden: Bool = false) {
        var st = stat()
        guard lstat(url.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFDIR else { return }
        state.withLock { s in
            var job = Job(index: Int32(s.folders.count), path: url.path, device: st.st_dev)
            if let follower {
                // What no cube is made of is read last, or for a while there would be nothing to see.
                if isHidden { s.pending.insert(job, at: 0) } else { s.rise.begin(&job, follower); s.pending.append(job) }
            } else { s.pending.append(job) }
            s.folders.append(Folder(name: url.path, parent: -1, isHidden: isHidden))
        }
    }

    /// macOS's own folder, read after all others and only added up. Much of these is closed to everybody, always: nobody is told, or in the journal it would hide the folders that should have opened.
    func addOwn(_ path: String) {
        var st = stat()
        guard lstat(path, &st) == 0, (st.st_mode & S_IFMT) == S_IFDIR else { return }
        state.withLock { $0.pending.insert(Job(index: -1, path: path, device: st.st_dev, isOwn: true), at: 0) }
    }
    var own: Int64 { state.withLock { $0.own } }
    private func readOwn(_ job: Job, _ buffer: UnsafeMutableRawPointer, _ capacity: Int) {
        var names: [String] = [], linked: [(UInt64, Int64)] = [], size: Int64 = 0, files = 0
        _ = list(job.path, job.device, buffer, capacity, false) { e in
            if e.type == VDIR.rawValue { return names.append(e.name) }
            files += 1
            if e.links > 1 { linked.append((e.inode, e.bytes)) } else { size += e.bytes }
        }
        let told: Rise.Told? = state.withLock { s in
            s.active -= 1
            for (inode, bytes) in linked where s.ownLinks.insert(inode).inserted { size += bytes }
            s.own += size
            for name in names { s.pending.append(Job(index: -1, path: job.path + "/" + name, device: job.device, isOwn: true)) }
            guard follower != nil else { return nil }
            s.rise.pass(files + names.count)
            return s.rise.isDue() ? s.rise.told(job.path) : nil
        }
        if let told { follower?.tell(told.rising) }
    }

    /// True when nothing is left to read. `hasTime` is asked before every folder, and works only without helpers.
    @discardableResult func run(helpers count: Int, while hasTime: (() -> Bool)? = nil) throws -> Bool {
        Readers.sit()
        let helpers = DispatchGroup()
        for _ in 0..<count { _ = Readers.help(.userInitiated, helpers) { self.work(ownsTask: false) } }
        work(ownsTask: true, while: hasTime)
        Readers.leave()
        helpers.wait()
        try Task.checkCancellation()
        return state.withLock { $0.pending.isEmpty }
    }

    private func work(ownsTask: Bool, while hasTime: (() -> Bool)? = nil) {
        let capacity = 128 * 1024
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 16)
        defer { buffer.deallocate() }
        enum Next { case job(Job), wait, stop }
        while true {
            if ownsTask, Task.isCancelled { state.withLock { $0.cancelled = true } }
            if let hasTime, !hasTime() { return }
            let next: Next = state.withLock { s in
                if s.cancelled { return .stop }
                if let job = s.pending.popLast() { s.active += 1; return .job(job) }
                return s.active == 0 ? .stop : .wait
            }
            switch next {
            case .stop: return
            case .wait: usleep(300)
            case .job(let job): read(job, buffer, capacity)
            }
        }
    }

    private func read(_ job: Job, _ buffer: UnsafeMutableRawPointer, _ capacity: Int) {
        if job.isOwn { return readOwn(job, buffer, capacity) }
        var names: [String] = [], big: [Big] = [], linked: [(UInt64, Int64)] = [], cloned: [(UInt64, Clone)] = []
        var files: Int32 = 0, size: Int64 = 0, fresh: [Int: Int64] = [:], isRepository = false
        let until = Int(began.timeIntervalSince1970) + 1
        let isGivenUp = job.isSecond && state.withLock { $0.silent >= Self.silence }
        let listing: BulkMeasure.Listing = isGivenUp ? .unanswered : skipping.contains(job.path) ? .closed : list(job.path, job.device, buffer, capacity, days != nil) { e in
            if days != nil, e.name == ".git" { isRepository = true }
            if e.type == VDIR.rawValue { return names.append(e.name) }
            files += 1
            let day = days?.day(e.arrived, until: until)
            if e.bytes > 0, e.links == 1, let day { fresh[day, default: 0] += e.bytes }
            if e.shared > 0 { cloned.append((e.clone, Clone(inode: e.inode, bytes: e.shared, folder: job.index, day: Int32(day ?? -1), isCopy: false))) }
            if e.links > 1 { linked.append((e.inode, e.bytes)) } else { size += e.bytes }
            if keepsFiles, e.bytes >= Self.bigFile, e.links == 1 { big.append(Big(folder: job.index, name: e.name, size: e.bytes)) }
        }
        let number = errno
        if listing == .unanswered, !job.isSecond, putOff(job) { return }
        let opened = listing == .whole
        // A folder that has gone since its name was read is not a closed one.
        var st = stat()
        let isGone = !opened && lstat(job.path, &st) != 0 && errno == ENOENT, isCopy = !cloned.isEmpty && DiskOwners.isCopy(job.path)
        if !opened, !isGone, !skipping.contains(job.path) { unread?.note(job.path, listing == .unanswered ? Unread.silence : number) }
        // Whose the folders in it are is found out before anybody has to wait for it.
        let inside = job.step.flatMap { step in follower.map { $0.look(into: step, at: job.path, folders: names, big: big) } }
        let told: Rise.Told? = state.withLock { s in
            s.active -= 1
            if !opened, !isGone { s.closed.append(job.index) }
            if listing == .unanswered, !isGone { s.unanswered.append(job.index) }
            if job.isSecond, !isGivenUp { s.silent = listing == .unanswered ? s.silent + 1 : 0 }
            for (day, bytes) in fresh { s.fresh.append(Fresh(folder: job.index, day: Int32(day), bytes: bytes)) }
            for (inode, bytes) in linked where s.links.insert(inode).inserted { size += bytes }
            for var (id, clone) in cloned {
                clone.isCopy = isCopy
                if s.clones[id].map({ clone.comes(before: $0) }) ?? true { s.clones[id] = clone }
            }
            let first = Int32(s.folders.count), me = Int(job.index)
            s.folders[me].first = first
            s.folders[me].folders = Int32(names.count)
            s.folders[me].files = files
            s.folders[me].size = size
            s.folders[me].isRepository = isRepository
            s.big += big
            let base = job.path == "/" ? "" : job.path, from = s.pending.count
            for (i, name) in names.enumerated() {
                s.folders.append(Folder(name: name, parent: job.index))
                s.pending.append(Job(index: first + Int32(i), path: base + "/" + name, device: job.device, top: job.top))
            }
            guard follower != nil else { return nil }
            s.rise.add(job, inside, bytes: size, files: Int(files), to: &s.pending, from: from)
            return s.rise.isDue() ? s.rise.told(job.path) : nil
        }
        if let told { follower?.tell(told.rising) }
        meter.note(path: job.path, bytes: size)
    }

    /// Once more when all is read, for whoever follows.
    func tellAll() { if let follower { follower.tell(state.withLock { $0.rise.told("") }.rising) } }

    /// The folder is read last, when macOS may have time for an answer.
    private func putOff(_ job: Job) -> Bool {
        state.withLock { s in
            guard s.silent < Self.silence else { return false }
            s.active -= 1
            var again = job
            again.isSecond = true
            s.pending.insert(again, at: 0)
            return true
        }
    }

    // MARK: From flat lists to a tree

    func map(_ owners: DiskOwners, disk: DiskSpace?, beyond: Beyond? = nil) -> DiskMap {
        state.withLock { s in Self.tree(&s, owners, disk: disk, beyond: beyond) }
    }

    /// Which of the folders that can be seen Finder shows as one file, and which lie in such a one and are no part of the map. Most names tell it. macOS is asked about the others, by several threads at once:
    /// one after the other these questions took two seconds of a large disk, while the page stood and waited.
    private static func onePieces(_ s: State, _ total: [Int64], _ least: Int64) -> (whole: [Bool], inner: [Bool]) {
        var whole = [Bool](repeating: false, count: s.folders.count), inner = whole, asked: [(folder: Int, url: URL)] = []
        for i in s.folders.indices where total[i] >= least && s.folders[i].parent >= 0 {
            let up = Int(s.folders[i].parent)
            if whole[up] || inner[up] { inner[i] = true; continue }
            if let known = LargeFileScanner.isOneFile(named: s.folders[i].name) { whole[i] = known } else { asked.append((i, URL(filePath: s.path(i)))) }
        }
        let list = asked, parts = 32
        let found = Mutex<[Int]>([])
        DispatchQueue.concurrentPerform(iterations: parts) { n in
            let own = stride(from: n, to: list.count, by: parts).filter { LargeFileScanner.isOneFile(list[$0].url) }.map { list[$0].folder }
            if !own.isEmpty { found.withLock { $0 += own } }
        }
        for i in found.withLock({ $0 }) { whole[i] = true }
        return (whole, inner)
    }

    private static func tree(_ s: inout State, _ owners: DiskOwners, disk: DiskSpace?, beyond: Beyond?) -> DiskMap {
        let home = owners.home
        // A folder always comes after its parent, so one pass backwards adds everything up.
        var total = s.folders.map(\.size), files = s.folders.map { Int($0.files) }
        for i in s.folders.indices.reversed() where s.folders[i].parent >= 0 {
            total[Int(s.folders[i].parent)] += total[i]
            files[Int(s.folders[i].parent)] += files[i]
        }
        let places = s.folders.indices.prefix { s.folders[$0].parent < 0 }.filter { !s.folders[$0].isHidden }
        let read = places.reduce(0) { $0 + total[$1] }
        // Nothing smaller than this could be seen or would be worth opening.
        let least = min(1_000_000, max(1, read / 5_000))

        var bigOnes: [Int32: [Big]] = [:]
        for b in s.big where b.size >= least { bigOnes[b.folder, default: []].append(b) }

        var next = 1
        func make(_ kind: DiskNode.Kind, _ name: String = "", _ path: String = "", _ size: Int64, _ count: Int = 0, _ children: [DiskNode] = []) -> DiskNode {
            defer { next += 1 }
            return DiskNode(id: next, kind: kind, name: name, path: path, size: size, count: count, children: children)
        }
        let (whole, inner) = onePieces(s, total, least)
        var built = [DiskNode?](repeating: nil, count: s.folders.count)
        for i in s.folders.indices.reversed() where total[i] >= least && !inner[i] {
            let f = s.folders[i], here = s.path(i), name = (f.name as NSString).lastPathComponent
            if whole[i] {
                built[i] = make(.file, name, here, total[i], files[i])
                continue
            }
            let inside = Int(f.first)..<Int(f.first + f.folders)
            var children = inside.compactMap { built[$0] }
            for j in inside { built[j] = nil }
            children += (bigOnes[Int32(i)] ?? []).map { make(.file, $0.name, here + "/" + $0.name, $0.size, 1) }
            children.sort { $0.size > $1.size }
            children = Array(children.prefix(DiskMapScanner.most))
            let left = total[i] - children.reduce(0) { $0 + $1.size }
            if !children.isEmpty, left >= least {
                children.append(make(.small, "", "", left, Int(f.folders + f.files) - children.count))
            }
            built[i] = make(here == home ? .home : .folder, name, here, total[i], files[i], children)
        }

        /// The largest first, and last what is left when all that is known has been taken away.
        func parts(of system: Int64, _ beyond: Beyond) -> [DiskNode] {
            var macOS = beyond.macOS, all: [DiskNode] = []
            for node in s.folders.indices.prefix(while: { s.folders[$0].parent < 0 }).filter({ s.folders[$0].isHidden }).compactMap({ built[$0] }) {
                let around = owners.top(node.path)
                guard case .assets = around.zone else { all.append(node); continue }
                // Some of what macOS has downloaded another program asked for.
                let asked = node.children.filter { $0.kind == .folder && owners.part($0.name, at: $0.path, in: around, isRepository: false)?.owner != around.owner }
                all += asked
                macOS += node.size - asked.reduce(0) { $0 + $1.size }
            }
            if beyond.swap >= least { all.append(make(.swap, "", "", beyond.swap)) }
            let left = system - all.reduce(0) { $0 + $1.size }
            // Much can come and go while the disk is read. Parts that are more than the whole say nothing.
            guard left >= 0 else { return [] }
            if macOS >= least { all.append(make(.macOS, "", "", min(macOS, left))) }
            all.sort { $0.size > $1.size }
            if left - macOS >= least { all.append(make(.guarded, "", "", left - macOS)) }
            return all
        }

        var top = places.compactMap { built[$0] }.sorted { $0.size > $1.size }
        var all = read
        if let disk {
            // Purgeable space and APFS clones can make the sum differ either way; never draw a negative slice.
            let rest = max(0, disk.used - read)
            all = read + rest + disk.free
            let shared = min(rest, s.shared)
            if shared >= least { top.append(make(.shared, "", "", shared, s.clones.count)) }
            let system = shared >= least ? rest - shared : rest
            if system > 0 { top.append(make(.system, "", "", system, 0, beyond.map { parts(of: system, $0) } ?? [])) }
            if disk.free > 0 { top.append(make(.free, "", "", disk.free)) }
        }
        let root = DiskNode(id: 0, kind: .disk, size: all, count: places.reduce(0) { $0 + files[$1] }, children: top)
        return DiskMap(root: root, closed: s.closed.count, names: DiskNames(owners))
    }

    // MARK: From flat lists to owners

    /// Smaller parts are kept together under the owner around them.
    private static let leastRoot: Int64 = 1_000_000
    /// Days with less than this say nothing about where it went.
    private static let leastPlace: Int64 = 100_000_000

    func reading(_ owners: DiskOwners, places: Set<String>, disk: DiskSpace, swap: Int64) -> (reading: DiskReading, arrivals: [Arrival]) {
        state.withLock { s in
            // Which root each folder belongs to. A folder always comes after its parent.
            var root = [Int32](repeating: 0, count: s.folders.count), zones = [DiskOwners.Zone](repeating: .sealed, count: s.folders.count)
            var roots: [(folder: Int, owner: DiskOwner, size: Int64, shared: Int64)] = []
            for i in s.folders.indices {
                let f = s.folders[i]
                if f.parent < 0 {
                    let top = owners.top(f.name)
                    root[i] = Int32(roots.count)
                    zones[i] = top.zone
                    roots.append((i, top.owner, 0, 0))
                } else {
                    let up = Int(f.parent), owner = roots[Int(root[up])].owner
                    root[i] = root[up]
                    zones[i] = zones[up]
                    if let part = owners.part(f.name, at: s.path(i), in: .init(owner: owner, zone: zones[up]), isRepository: f.isRepository) {
                        zones[i] = part.zone
                        if part.owner != owner {
                            root[i] = Int32(roots.count)
                            roots.append((i, part.owner, 0, 0))
                        }
                    }
                }
                roots[Int(root[i])].size += f.size
            }
            var shared: Int64 = 0
            for c in s.clones.values {
                roots[Int(root[Int(c.folder)])].shared += c.bytes
                shared += c.bytes
            }

            var kept: [String: DiskReading.Root] = [:], shares: [String: Int64] = [:]
            for r in roots {
                // What is too small for a line of its own must not vanish from the sum.
                let isKept = r.size + r.shared >= Self.leastRoot || s.folders[r.folder].parent < 0, name = isKept ? owners.short(s.path(r.folder)) : ""
                kept[name, default: .init(owner: isKept ? r.owner : .small, size: 0)].size += r.size
                if r.shared > 0 { shares[name, default: 0] += r.shared }
            }
            if shared > 0 { kept[":shared"] = .init(owner: .shared, size: shared) }
            if swap > 0 { kept[":swap"] = .init(owner: .swap, size: swap) }
            // Deep inside a program's own folders something is always closed; only what opens a part of its own can mislead.
            let closed = Set(s.closed.filter { zones[Int($0)].holdsParts || roots[Int(root[Int($0)])].folder == Int($0) }.map { owners.short(s.path(Int($0))) })
            // Nobody knows how much lies in a folder macOS gave no answer about, so whatever it is a part of has no size to compare.
            let partial = Set(s.unanswered.map { owners.short(s.path(roots[Int(root[Int($0)])].folder)) })
            let reading = DiskReading(at: began, total: disk.total, free: disk.free, roots: kept, closed: closed, shares: shares, places: places, partial: partial.isEmpty ? nil : partial)

            var byDay: [DiskOwner: [Int: [(folder: Int32, bytes: Int64)]]] = [:]
            for f in s.fresh { byDay[roots[Int(root[Int(f.folder)])].owner, default: [:]][Int(f.day), default: []].append((f.folder, f.bytes)) }
            for c in s.clones.values where c.day >= 0 { byDay[roots[Int(root[Int(c.folder)])].owner, default: [:]][Int(c.day), default: []].append((c.folder, c.bytes)) }
            let arrivals = byDay.flatMap { owner, days in
                days.map { day, parts in
                    let bytes = parts.reduce(0) { $0 + $1.bytes }
                    return Arrival(owner: owner, day: day, bytes: bytes, place: bytes < Self.leastPlace ? nil : s.heart(of: parts, bytes).map { owners.short(s.path($0)) })
                }
            }
            return (reading, arrivals)
        }
    }
}
