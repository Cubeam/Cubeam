import Darwin
import Foundation

/// The disk while it is being read: what has been counted of each thing on it by now. No size here is a guess, and nothing is told that only the end can tell:
/// what macOS takes and what copies share is found by taking away.
public struct Rising: Sendable {
    public struct Item: Sendable, Identifiable {
        /// Its places in the order they were found, so that its number stays the same. Nothing is known of what lies in it.
        public let thing: DiskThing
        /// All of it is read, and its size is the one it will have on the map.
        public let isDone: Bool
        /// Stays the same while the disk is read, also when more places of it are found.
        public let id: Int
    }
    /// Which rows of a list have to pass others to come into a new order: the fewest there can be, and all that are new. The rest keep their order, so none of them crosses another.
    public static func passing(from old: [Int], to new: [Int]) -> Set<Int> {
        let at = Dictionary(uniqueKeysWithValues: old.enumerated().map { ($1, $0) }), known = new.compactMap { id in at[id].map { (id: id, at: $0) } }
        // The longest run of rows that stand below each other before and after.
        var long = [Int](repeating: 1, count: known.count), from = [Int?](repeating: nil, count: known.count)
        for i in known.indices { for j in 0..<i where known[j].at < known[i].at && long[j] + 1 > long[i] { (long[i], from[i]) = (long[j] + 1, j) } }
        var stays: Set<Int> = [], i = long.indices.max { long[$0] < long[$1] }
        while let now = i { stays.insert(known[now].id); i = from[now] }
        return Set(new).subtracting(stays)
    }
    /// The largest first.
    public var items: [Item]
    /// All that lies in the folders of the map, also what is too small for an item.
    public var sum: Int64
    /// How many files and folders were seen.
    public var entries: Int
    /// The folder that was read last.
    public var path: String

    /// Every folder a cube could be made of is read. What is left is macOS's own part and the map itself.
    public var isCounted: Bool
    public init(items: [Item] = [], sum: Int64 = 0, entries: Int = 0, path: String = "", isCounted: Bool = false) { (self.items, self.sum, self.entries, self.path, self.isCounted) = (items, sum, entries, path, isCounted) }

    /// Smaller things have no line of their own on the map either.
    static let least: Int64 = 1_000_000

    /// How many files and folders the volume of this folder holds. Known from the beginning, so a share of it is no guess.
    public static func entries(beside path: String) -> Int? {
        #if DEBUG
        if let p = PretendDisk.now { return p.entries }
        #endif
        var s = statfs()
        guard statfs(path, &s) == 0, s.f_files > s.f_ffree else { return nil }
        return Int(s.f_files - s.f_ffree)
    }
}

/// Who wants to know how far each thing has come.
struct Follower: Sendable {
    /// A folder that is no thing of its own: the home folder, `~/.cache`. What lies in it is.
    final class Step: Sendable {
        let spot: DiskNames.Spot
        init(_ spot: DiskNames.Spot) { self.spot = spot }
    }
    enum Child { case step(Step), top(DiskThing, DiskOwner?) }
    struct Inside { var folders: [Child], files: [DiskThing] }

    let names: DiskNames
    let tell: @Sendable (Rising) -> Void

    func child(_ path: String, _ name: String, in around: DiskNames.Spot?, kind: DiskNode.Kind = .folder, size: Int64 = 0) -> Child {
        switch names.early(DiskNode(id: 0, kind: path == names.owners.home ? .home : kind, name: name, path: path, size: size), in: around) {
        case .step(let spot): .step(Step(spot))
        case .thing(let thing, let key): .top(thing, key)
        }
    }
    func look(into step: Step, at path: String, folders: [String], big: [Census.Big]) -> Inside {
        Inside(folders: folders.map { child(path + "/" + $0, $0, in: step.spot) },
               files: big.filter { $0.size >= Rising.least }.compactMap { if case .top(let t, _) = child(path + "/" + $0.name, $0.name, in: step.spot, kind: .file, size: $0.size) { t } else { nil } })
    }
}

/// The running sums, kept under the lock of the census.
struct Rise {
    struct Top {
        let thing: DiskThing, key: DiskOwner?
        var bytes: Int64 = 0
        /// Folders of it that are still to be read.
        var waiting: Int32 = 0
    }
    struct Told: Sendable { let rising: Rising }
    /// One for every place.
    var tops: [Top] = []
    /// Steps still to be read: what is found in them may belong to a thing that seems to be whole.
    private var steps = 0
    private var loose: Int64 = 0, entries = 0, last: UInt64 = 0

    /// About ten times a second.
    mutating func isDue() -> Bool {
        let now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        guard now &- last >= 100_000_000 else { return false }
        last = now
        return true
    }

    private mutating func open(_ child: Follower.Child, _ job: inout Census.Job) {
        switch child {
        case .step(let step):
            steps += 1
            (job.step, job.top) = (step, -1)
        case .top(let thing, let key):
            job.top = Int32(tops.count)
            tops.append(Top(thing: thing, key: key, waiting: 1))
        }
    }
    /// A place where the reading begins.
    mutating func begin(_ job: inout Census.Job, _ follower: Follower) { open(follower.child(job.path, (job.path as NSString).lastPathComponent, in: nil), &job) }

    /// One folder is read. Its own folders wait at the end of the list, from `from` on.
    mutating func add(_ job: Census.Job, _ inside: Follower.Inside?, bytes: Int64, files: Int, to pending: inout [Census.Job], from: Int) {
        entries += files + pending.count - from
        if job.top >= 0 {
            tops[Int(job.top)].bytes += bytes
            tops[Int(job.top)].waiting += Int32(pending.count - from) - 1
            return
        }
        guard let inside else { return }
        steps -= 1
        loose += bytes
        for file in inside.files {
            loose -= file.size
            tops.append(Top(thing: file, key: nil, bytes: file.size))
        }
        for (i, child) in inside.folders.enumerated() { open(child, &pending[from + i]) }
        // Steps are read first of all: then it is soon known what belongs together.
        let steps = pending[from...].filter { $0.step != nil }
        if !steps.isEmpty { pending[from...] = ArraySlice(pending[from...].filter { $0.step == nil } + steps) }
    }

    /// Seen, and part of no thing.
    mutating func pass(_ n: Int) { entries += n }

    func told(_ path: String) -> Told {
        var items: [(places: [Int], key: DiskOwner?)] = [], known: [DiskOwner: Int] = [:]
        for (i, t) in tops.enumerated() {
            if let key = t.key, let at = known[key] { items[at].places.append(i) } else {
                if let key = t.key { known[key] = items.count }
                items.append(([i], t.key))
            }
        }
        let out = items.compactMap { one -> Rising.Item? in
            // The map leaves out what is too small beside the other places of a thing.
            let all = one.places.filter { tops[$0].bytes >= Rising.least }
            guard let first = all.first else { return nil }
            let nodes = all.map { i in let n = tops[i].thing.places[0]; return DiskNode(id: i + 1, kind: n.kind, name: n.name, path: n.path, size: tops[i].bytes) }
            let thing = tops[first].thing
            return .init(thing: DiskThing(places: nodes, name: thing.name, size: nodes.reduce(0) { $0 + $1.size }, count: 0, isWhole: true, about: nil, spots: all.map { tops[$0].thing.spots[0] }),
                         isDone: one.places.allSatisfy { tops[$0].waiting == 0 } && (one.key == nil || steps == 0), id: one.places[0] + 1)
        }
        return Told(rising: Rising(items: out.sorted { ($0.thing.size, $1.id) > ($1.thing.size, $0.id) }, sum: tops.reduce(loose) { $0 + $1.bytes }, entries: entries, path: path, isCounted: steps == 0 && !tops.isEmpty && tops.allSatisfy { $0.waiting == 0 }))
    }
}
