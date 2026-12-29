import Darwin
import Foundation

/// A program somebody has opened from a terminal or an agent and that goes on without them: a database, a server.
/// Several of one program in one place, as a server has its helpers, are one.
public struct LeftOpen: Sendable, Equatable, Identifiable {
    public let id: String
    /// All that has to end, helpers too.
    public let processes: [Running.ID]
    public let name: String
    public let ports: [Int]
    /// The project, or the folder it works in.
    public let place: String
    public let folder: String?
    public let since: Date
    public let memory: Int64
    public let isDatabase: Bool
    /// It has got from Claude Code what that gives to all it opens.
    public let isOfClaude: Bool
    public init(id: String, processes: [Running.ID], name: String, ports: [Int] = [], place: String, folder: String?, since: Date, memory: Int64, isDatabase: Bool = false, isOfClaude: Bool = false) {
        self.id = id; self.processes = processes; self.name = name; self.ports = ports; self.place = place; self.folder = folder
        self.since = since; self.memory = memory; self.isDatabase = isDatabase; self.isOfClaude = isOfClaude
    }

    /// What was opened a while ago may still be waited for.
    static let least: TimeInterval = 3 * 3600
    /// They live on by themselves because they are meant to.
    private static let silent: Set<String> = ["ssh", "ssh-agent", "gpg-agent", "scdaemon", "dirmngr", "keyboxd", "tmux", "screen", "zellij", "mosh-server", "limactl", "colima", "adb", "watchman", "git", "login"]

    /// What has to be asked of a process, so that tests can answer for it.
    struct Eyes {
        var words: (pid_t) -> [String] = ProcessTable.words
        var folder: (pid_t) -> String? = ProcessTable.folder
        var isOfClaude: (pid_t) -> Bool = { ProcessTable.wasGiven($0, namesFrom: ["CLAUDECODE", "CLAUDE_CODE"]) }
        /// Signed by a company: a helper of some app that lies outside of it.
        var isOfVendor: (String) -> Bool
    }

    /// `kept` are the processes macOS itself looks after.
    static func find(_ all: [Running], kept: Set<pid_t>, ports: [Running.ID: [Int]], home: String, now: Date = .now, _ ask: Eyes) -> [LeftOpen] {
        let mine = all.filter(\.isMine), below = Dictionary(grouping: mine, by: \.parent)
        struct Pile { var name: String, place: String, folder: String?, all: [Running], isDatabase = false, isOfClaude = false }
        var piles: [String: Pile] = [:]
        for head in mine where head.parent == 1 && !head.hasTerminal && !kept.contains(head.pid) && now.timeIntervalSince(head.started) >= least {
            guard !Program.isSystem(head), !isInBundle(head.path), !silent.contains(head.name) else { continue }
            let words = ask.words(head.pid), tool = Tool.of(name: head.name, path: head.path, words: words)
            switch tool {
            // Sessions of agents are on the page of projects, and the others look after themselves.
            case .claude, .codex, .cursor, .docker, .gradle, .xcode: continue
            case .java: if words.contains(where: { $0.contains("KotlinCompileDaemon") }) { continue }
            case .other: if head.path.hasPrefix(home + "/Library/") || ask.isOfVendor(head.path) { continue }
            default: break
            }
            var tree = [head], i = 0, isAwaited = false
            var known: Set = [head.id]
            while i < tree.count, tree.count < 400, !isAwaited {
                for c in below[tree[i].pid] ?? [] {
                    // To stop the head is to stop these too: a session of an agent, a window somebody types in, what macOS looks after.
                    isAwaited = isAwaited || c.hasTerminal || kept.contains(c.pid) || [.claude, .codex, .cursor].contains(Tool.of(name: c.name, path: c.path, words: ask.words(c.pid)))
                    if !isInBundle(c.path), known.insert(c.id).inserted { tree.append(c) }
                }
                i += 1
            }
            if isAwaited { continue }
            // A shell with its work written in the command is called after what it has started.
            var said = LaunchWords(words), face = head
            if said.name == nil || words.isEmpty, let child = tree.dropFirst().first(where: { Tool.of(name: $0.name, path: $0.path, words: []) != .shell }) { (said, face) = (LaunchWords(ask.words(child.pid)), child) }
            // The script that watches over a database stands where it was opened, and the database itself in its own folder.
            if let p = tree.first(where: { LaunchWords.database($0.name) != nil }) { face = p }
            let database = LaunchWords.database(face.name), name = database ?? said.name ?? face.name
            let folder = ask.folder(face.pid) ?? ask.folder(head.pid), place = Self.site(of: folder, home: home)
            // Two parts of one project may be called alike, and each is stopped by itself.
            let key = name + "\n" + place + "\n" + Self.place(of: folder, home: home)
            var pile = piles[key] ?? Pile(name: name, place: place, folder: folder, all: [])
            pile.all += tree
            pile.isDatabase = pile.isDatabase || database != nil
            pile.isOfClaude = pile.isOfClaude || tree.prefix(12).contains { ask.isOfClaude($0.pid) }
            piles[key] = pile
        }
        return piles.map { key, p in
            LeftOpen(id: key, processes: p.all.map(\.id).sorted { $0.pid < $1.pid }, name: p.name, ports: p.isDatabase ? [] : Set(p.all.flatMap { ports[$0.id] ?? [] }).sorted(), place: p.place,
                     folder: p.folder.flatMap { $0 == "/" ? nil : $0 }, since: p.all.map(\.started).min() ?? now, memory: p.all.reduce(0) { $0 + $1.memory }, isDatabase: p.isDatabase, isOfClaude: p.isOfClaude)
        }
        // Rows of one place stand together.
        .sorted { ($0.place.lowercased(), $0.since, $0.name) < ($1.place.lowercased(), $1.since, $1.name) }
    }

    private static func isInBundle(_ path: String) -> Bool { path.contains("/Contents/") || [".app/", ".xpc/", ".framework/", ".appex/"].contains(where: path.contains) }

    /// Folders that say nothing by their own names.
    private static let common: Set<String> = ["data", "public", "bin", "sbin", "src", "current", "dist", "build", "www", "html", "scripts", "tmp"]
    /// The project a folder is in, or else the nearest name that says something. Empty for the home folder itself.
    static func place(of folder: String?, home: String) -> String {
        guard let folder, folder != home, folder != "/" else { return "" }
        if Workshop.isWork(folder, home: home), let p = Workshop.place(folder, home: home) { return (p.repository as NSString).lastPathComponent }
        let parts = (folder.hasPrefix(home + "/") ? String(folder.dropFirst(home.count)) : folder).split(separator: "/").map(String.init)
        return parts.last { !common.contains($0.lowercased()) } ?? parts.last ?? ""
    }

    /// Half of all projects have folders of these names, so they do not say which project it is.
    private static let general: Set<String> = ["api", "app", "backend", "client", "database", "db", "docker", "frontend", "mariadb", "mongodb", "mysql", "postgres", "postgresql", "redis", "server", "web"]
    /// Where people keep all their projects.
    private static let shelves: Set<String> = ["code", "desktop", "dev", "developer", "development", "documents", "downloads", "github", "herd", "projects", "repos", "sites", "src", "work", "www"]
    /// What to call that place: "shop" and not "api" for "~/Projects/shop/api".
    static func site(of folder: String?, home: String) -> String {
        let near = place(of: folder, home: home)
        guard general.contains(near.lowercased()), let folder, folder.hasPrefix(home + "/"), Workshop.isWork(folder, home: home) else { return near }
        let first = folder.dropFirst(home.count + 1).split(separator: "/").map(String.init).first { !shelves.contains($0.lowercased()) }
        return first ?? near
    }
}
