import Foundation

public enum ModuleKind: String, CaseIterable, Sendable, Identifiable {
    case worktrees, junk, large, apps
    public var id: String { rawValue }
}

/// How sure we are that removing an item loses nothing.
public enum Verdict: Int, Sendable, Comparable, Codable {
    /// Can be rebuilt or already lives elsewhere. May be preselected.
    case safe
    /// The person has to look first. Never preselected.
    case review
    /// Cannot be selected at all.
    case blocked
    public static func < (a: Verdict, b: Verdict) -> Bool { a.rawValue < b.rawValue }
}

public struct CleanItem: Identifiable, Sendable, Equatable, Codable {
    public enum Kind: Sendable, Equatable, Codable {
        case junk
        case largeFile
        case application(bundleID: String)
        /// What a program left in many places, as far as it is proven to come back by itself. Each is looked through again before it goes.
        case trace(Trace)
        case worktree(repository: URL)
        /// A rebuildable folder inside a worktree that itself has to stay.
        case buildCache(worktree: URL)
        /// A cache or build product of a developer tool, from the fixed list in `DeveloperScanner`.
        case developer
        case simulator(id: String)
        /// One folder an AI agent left, from the fixed list in `AgentScanner`.
        case agent
        /// Many files of one sort, such as the old chats of one project. Each is checked on its own.
        case pieces(Pieces)
        /// Saved more than once. Goes only while the same contents still lie somewhere else.
        case copy(Twin)
        /// Has no file to move: its own program deletes it at once, past the Trash.
        case tool(ToolJob)
        /// The original of a project whose frozen copy has just been proven.
        case project(Frozen)
        /// A frozen copy whose project is back in its place.
        case thawed(Freezer.Proof)
        /// A file by which macOS starts something. What it starts stays.
        case launcher(LaunchProof)
    }

    public var id: String { switch kind { case .pieces(let p): p.id; case .trace(let t): t.id; default: url.path } }
    public let url: URL
    public let kind: Kind
    public var name: String
    /// Section the item is listed under.
    public var group: Phrase
    /// Short plain-language explanation of the verdict.
    public var note: Phrase
    public var size: Int64
    public var lastUsed: Date?
    public var verdict: Verdict
    public var preselected: Bool
    /// What the look into a build folder found that no build brings back. The person is told, and nobody proposes it.
    public internal(set) var inside: BuildInside?
    /// There while a program uses it: how it stands as soon as that one is closed.
    public internal(set) var whenFree: Standing?

    /// The worktree a build cache sits in, so its space is not counted twice.
    public var parentID: String? { if case .buildCache(let w) = kind { w.path } else { nil } }
    /// On its own, "node_modules" does not say which worktree it is from.
    public var fullName: String {
        // In the language of the moment, whenever the list was read.
        if case .trace(let t) = kind, t.sort != .all { return t.sort.title.text }
        return parentID.map { "\(($0 as NSString).lastPathComponent)/\(name)" } ?? name
    }

    /// Gone the moment it is cleaned, with nothing left in the Trash to take back.
    public var skipsTrash: Bool { if case .tool = kind { true } else { false } }

    public init(url: URL, kind: Kind, name: String, group: Phrase, note: Phrase = "",
                size: Int64, lastUsed: Date? = nil, verdict: Verdict, preselected: Bool = false) {
        self.url = url
        self.kind = kind
        self.name = name
        self.group = group
        self.note = note
        self.size = size
        self.lastUsed = lastUsed
        self.verdict = verdict
        self.preselected = preselected && verdict == .safe
    }
}

extension CleanItem {
    /// Where its files lie. What only its own program can delete lies nowhere.
    var places: [String] { switch kind { case .pieces(let p): p.parts.map(\.path); case .trace(let t): t.parts.map(\.path); case .tool: []; default: [url.path] } }

    /// All of it is inside one of these folders, so it goes and comes back with them.
    public func lies(in folders: Set<String>) -> Bool {
        let places = places
        return !places.isEmpty && !folders.isEmpty && places.allSatisfy { Self.lies($0, in: folders) }
    }
    private static func lies(_ path: String, in folders: Set<String>) -> Bool {
        var up = path[...]
        while let cut = up.lastIndex(of: "/"), cut > up.startIndex {
            up = up[..<cut]
            if folders.contains(String(up)) { return true }
        }
        return false
    }

    /// The app this may only go together with: its sign-ins, settings and parts. nil for what an app that stays does not miss.
    public var goesOnlyWith: String? { if case .trace(let t) = kind, !t.isGone, !t.sort.goesAlone { t.bundleID.lowercased() } else { nil } }

    /// The memory of an app that is not here any more. Whoever puts the app in again finds everything as it was, so nothing ticks this row but the person's own hand on it.
    public var needsOwnTick: Bool { if case .trace(let t) = kind { t.isGone && t.sort == .inner || t.sort == .yours } else { false } }
    /// May be the person's own work in the folder of an app.
    public var mayBeYours: Bool { if case .trace(let t) = kind { t.sort == .yours } else { false } }

    /// Only an administrator may take it from its folder, so macOS asks for the password.
    public var asksPassword: Bool { switch kind { case .application: OriginLeaving.isLocked(url.path); case .trace(let t): t.sort == .guarded; default: false } }

    /// macOS asks once for all that needs the password. Before those go the apps that need none, as the parts of an app follow it, and after them the rest.
    public static func inOrder(_ items: [CleanItem]) -> [CleanItem] {
        let asking = Set(items.lazy.filter(\.asksPassword).map(\.id))
        func isApp(_ i: CleanItem) -> Bool { if case .application = i.kind { true } else { false } }
        guard !asking.isEmpty else { return items }
        return items.filter { isApp($0) && !asking.contains($0.id) } + items.filter { asking.contains($0.id) } + items.filter { !isApp($0) && !asking.contains($0.id) }
    }

    /// What an app left lies in many places, and some of them may go by another way, as a cache does. nil when nothing is left of it.
    public func without(_ gone: Set<String>, lyingIn folders: Set<String>) -> CleanItem? {
        guard case .trace(let t) = kind else { return self }
        let parts = t.parts.filter { !gone.contains($0.path) && !Self.lies($0.path, in: folders) }
        guard parts.count < t.count else { return self }
        return parts.isEmpty ? nil : with(parts, of: t)
    }
    /// How macOS had it at the moment it went.
    func launched(_ proof: LaunchProof) -> CleanItem { CleanItem(url: url, kind: .launcher(proof), name: name, group: group, note: note, size: size, lastUsed: lastUsed, verdict: verdict) }
    func named(_ name: String) -> CleanItem { CleanItem(url: url, kind: kind, name: name, group: group, note: note, size: size, lastUsed: lastUsed, verdict: verdict) }
    func with(_ parts: [Trace.Part], of t: Trace) -> CleanItem {
        CleanItem(url: URL(filePath: parts.first?.path ?? url.path), kind: .trace(t.with(parts)), name: name, group: group, note: "\(parts.count) ta joyda", size: parts.reduce(0) { $0 + $1.size }, lastUsed: lastUsed, verdict: verdict, preselected: preselected)
    }

    /// Each thing once, where it was named first. One folder can stand in two lists, as a cache and as what an app left,
    /// and a large file can lie in a worktree that goes whole.
    public static func once(_ items: [CleanItem]) -> [CleanItem] {
        let folders = Set(items.lazy.flatMap(\.places))
        var named: Set<String> = []
        return items.compactMap { i in
            let places = i.places.isEmpty ? [i.id] : i.places
            defer { named.formUnion(places) }
            return named.isSuperset(of: places) || i.lies(in: folders) ? nil : i.without(named, lyingIn: folders)
        }
    }
}

public struct ScanProgress: Sendable, Equatable {
    public var path: String
    public var bytesFound: Int64
    public var itemsFound: Int
    public init(path: String = "", bytesFound: Int64 = 0, itemsFound: Int = 0) {
        self.path = path
        self.bytesFound = bytesFound
        self.itemsFound = itemsFound
    }
}

public typealias ProgressHandler = @Sendable (ScanProgress) -> Void

/// Everything that points at the Mac being cleaned. Tests swap it for a scratch folder.
public struct Workspace: Sendable {
    public var home: URL
    public var applicationFolders: [URL]
    /// nil means the system Trash.
    public var trashOverride: URL?
    /// Where programs put temporary files. Only the real Mac and the sandbox name one.
    public var temporary: URL
    public var tools = DeveloperTools()
    /// Moves to the Trash what only an administrator may move.
    public var asking: Asking = .administrator
    /// What macOS starts by launch files. Only the real Mac and the sandbox have one.
    var launchd = Launchd.none
    /// Where all that is done here is written down.
    var journal: Journal?

    public init(home: URL, applicationFolders: [URL], trashOverride: URL? = nil, tools: DeveloperTools = DeveloperTools()) {
        self.tools = tools
        self.home = Self.real(home)
        temporary = self.home.appending(path: "tmp")
        self.applicationFolders = applicationFolders.map(Self.real)
        self.trashOverride = trashOverride.map(Self.real)
    }

    /// `resolvingSymlinksInPath` hides `/private`, which breaks path comparisons with realpath results.
    static func real(_ url: URL) -> URL {
        guard let p = realpath(url.path, nil) else { return url }
        defer { free(p) }
        return URL(filePath: String(cString: p))
    }

    public static var live: Workspace {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var w = Workspace(home: home, applicationFolders: [
            URL(filePath: "/Applications"), home.appending(path: "Applications"),
        ], tools: .locate(home: home))
        w.temporary = URL(filePath: "/private/tmp")
        w.launchd = .live
        w.journal = .here
        return w
    }

    /// A pretend Mac rooted at `root`, used by tests and by `CUBEAM_SANDBOX`.
    public static func sandbox(_ root: URL) -> Workspace {
        var w = Workspace(home: root.appending(path: "home"),
                          applicationFolders: [root.appending(path: "Applications")],
                          trashOverride: root.appending(path: "Trash"), tools: .pretend(in: root))
        w.asking = .pretend(in: real(root).appending(path: "Trash"))
        w.temporary = real(root).appending(path: "tmp")
        w.launchd = .pretend(in: real(root))
        w.journal = .here
        return w
    }

    public var library: URL { home.appending(path: "Library") }
}

public struct DiskSpace: Sendable, Equatable {
    public var total: Int64
    public var free: Int64
    public var used: Int64 { max(0, total - free) }
    public init(total: Int64, free: Int64) { self.total = total; self.free = free }

    public static func current(at url: URL) -> DiskSpace? {
        #if DEBUG
        if let p = PretendDisk.now { return p.space }
        #endif
        guard let a = try? FileManager.default.attributesOfFileSystem(forPath: url.path),
              let total = a[.systemSize] as? Int64, let free = a[.systemFreeSize] as? Int64 else { return nil }
        return DiskSpace(total: total, free: free)
    }
}
