import Foundation

/// How much room can come free in a folder: only what a section has found there and ticks by itself. Nothing is counted twice.
public struct SpareRoom: Equatable, Sendable {
    /// Each with a slash at its end, so that whatever lies in a folder follows it in the order.
    private let paths: [String]
    /// All before the one at the same place.
    private let sums: [Int64]
    public var total: Int64 { sums.last ?? 0 }
    public static let none = SpareRoom([(String, Int64)]())

    init(_ all: [(path: String, size: Int64)]) {
        var paths: [String] = [], sums: [Int64] = [0]
        for one in all.lazy.filter({ !$0.path.isEmpty && $0.size > 0 }).map({ (path: $0.path + "/", size: $0.size) }).sorted(by: { ($0.path, $1.size) < ($1.path, $0.size) }) {
            // It goes with the folder around it.
            if let last = paths.last, one.path.hasPrefix(last) { continue }
            paths.append(one.path)
            sums.append(sums[sums.count - 1] + one.size)
        }
        (self.paths, self.sums) = (paths, sums)
    }
    /// What the home page ticks by itself, so that both pages tell one number. All that waits for the person's own tick is no promise and is asked for apart, `byHand`:
    /// a finished copy of a project that was in use lately is safe to remove and still not ticked. What has no place of its own cannot be shown in any.
    public init(_ items: [CleanItem], byHand: Bool = false) {
        self.init(items.filter { !$0.skipsTrash && (byHand ? $0.verdict != .blocked && !$0.preselected : $0.preselected) }.flatMap { i -> [(path: String, size: Int64)] in
            switch i.kind {
            case .pieces(let p): p.parts.map { ($0.path, $0.size) }
            case .trace(let t): t.parts.map { ($0.path, $0.size) }
            default: [(i.url.path, i.size)]
            }
        })
    }

    /// The same places without what the other one counts already, so that the two can stand side by side.
    public func without(_ other: SpareRoom) -> SpareRoom {
        SpareRoom(paths.indices.map { i in
            let path = String(paths[i].dropLast()), size = sums[i + 1] - sums[i]
            return (path, size - other.size(in: path, of: size))
        })
    }

    /// How much of what lies there. `size` is all of it.
    public func size(in path: String, of size: Int64) -> Int64 {
        guard !path.isEmpty, !paths.isEmpty else { return 0 }
        let folder = path == "/" ? "/" : path + "/", from = first { $0 >= folder }
        // It lies itself in something that goes.
        if from > 0, folder.hasPrefix(paths[from - 1]) { return size }
        // "0" follows the slash.
        return min(size, sums[first { $0 >= folder.dropLast() + "0" }] - sums[from])
    }
    public func size(in thing: DiskThing) -> Int64 {
        guard thing.gathered.isEmpty else { return thing.gathered.reduce(0) { $0 + size(in: $1) } }
        return switch thing.kind {
        case .disk: total
        case .home, .folder, .file: thing.places.reduce(0) { $0 + size(in: $1.path, of: $1.size) }
        case .system: thing.places.reduce(0) { $0 + $1.children.reduce(0) { $0 + size(in: $1.path, of: $1.size) } }
        case .small, .shared, .macOS, .swap, .guarded, .snapshots, .free: 0
        }
    }
    private func first(_ isBehind: (String) -> Bool) -> Int {
        var (low, high) = (0, paths.count)
        while low < high { let m = (low + high) / 2; if isBehind(paths[m]) { high = m } else { low = m + 1 } }
        return low
    }
}
