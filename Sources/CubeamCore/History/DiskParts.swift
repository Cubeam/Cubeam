import Foundation

/// What the disk is full of, in five words. Every part is measured: what is not known stays in `rest`.
public struct DiskParts: Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable, Codable { case junk, projects, apps, media, rest }
    /// The largest first, but what can go stands before all and the rest after them.
    public var all: [(kind: Kind, bytes: Int64)]
    public static func == (a: Self, b: Self) -> Bool { a.all.elementsEqual(b.all) { $0.kind == $1.kind && $0.bytes == $1.bytes } }

    /// `junk` says in which part each byte that can go lies, so that none is counted twice. nil leaves junk out.
    public init(used: Int64, owners: [(owner: DiskOwner, size: Int64)], junk: [Kind: Int64]?, isRepository: (String) -> Bool) {
        var sums: [Kind: Int64] = [:]
        for (owner, size) in owners { sums[Self.kind(owner, isRepository), default: 0] += size }
        for k in [Kind.projects, .apps, .media] { sums[k] = max(0, (sums[k] ?? 0) - (junk?[k] ?? 0)) }
        let can = junk?.values.reduce(0, +) ?? 0, named = [Kind.projects, .apps, .media].reduce(can) { $0 + (sums[$1] ?? 0) }
        // The reading is some hours old and the disk has moved on since. What does not fit any more is not shown as if it did.
        let middle = [Kind.projects, .apps, .media].map { (kind: $0, bytes: sums[$0] ?? 0) }.filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
        all = (can > 0 ? [(.junk, can)] : []) + middle + (used > named ? [(.rest, used - named)] : [])
    }

    static func kind(_ o: DiskOwner, _ isRepository: (String) -> Bool) -> Kind {
        switch o {
        case .program: return .apps
        case .worktrees: return .projects
        case .photos: return .media
        case .place(let path):
            if ["~/Movies", "~/Pictures"].contains(where: { path == $0 || path.hasPrefix($0 + "/") }) { return .media }
            guard path.hasPrefix("~/"), !path.hasPrefix("~/."), path != "~/Library", !path.hasPrefix("~/Library/") else { return .rest }
            // A folder deeper down has a line of its own only because it is a repository.
            if path.dropFirst(2).contains("/") { return .projects }
            return !["~/Desktop", "~/Documents", "~/Downloads", "~/Music", "~/Public", "~/Applications"].contains(path) && isRepository(path) ? .projects : .rest
        default: return .rest
        }
    }

    /// The part a thing that can be cleaned lies in.
    public static func kind(of item: CleanItem, home: String) -> Kind {
        switch item.kind {
        case .worktree, .buildCache, .project: return .projects
        case .agent, .simulator, .trace, .tool, .application: return .apps
        default: break
        }
        let path = item.url.path
        guard path.hasPrefix(home + "/") else { return .rest }
        let steps = path.dropFirst(home.count + 1).split(separator: "/")
        guard let first = steps.first else { return .rest }
        if first == "Movies" || first == "Pictures" { return .media }
        if first == ".Trash" { return .rest }
        if first == "Library" { return steps.count > 2 && steps[2].hasPrefix("com.apple.") ? .rest : .apps }
        if first.hasPrefix(".") { return .apps }
        return item.kind == .developer ? .projects : .rest
    }
}
