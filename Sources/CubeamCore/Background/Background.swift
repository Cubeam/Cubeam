import Foundation

/// One thing macOS starts by itself for this person.
public struct Launcher: Sendable, Equatable, Identifiable {
    public enum Sign: Sendable { case script, server, database }
    public var id: String { file.path }
    public let file: LaunchFile
    public let name: String
    /// The project, or the folder. "Homebrew" for what came with that.
    public internal(set) var place: String
    /// Where it works, and where its script lies.
    public let folder: String?
    public let isRunning: Bool
    /// The number it keeps ending with.
    public internal(set) var failure: Int?
    /// The disk it lies on is not connected.
    public internal(set) var disk: String?
    /// Its script is not there any more.
    public internal(set) var isLost = false
    public var sign: Sign { file.words.isDatabase ? .database : !isLost && (isRunning || file.rhythm == .always) ? .server : .script }
    /// The way through `Remover`. Nothing is ever ticked by it: the person presses each, or the one button of those without a script.
    public var item: CleanItem {
        CleanItem(url: URL(filePath: file.path), kind: .launcher(file.proof), name: name, group: "Orqa fonda", size: 0, verdict: isLost ? .safe : .review)
    }
}

/// Several of one project.
public struct LaunchGroup: Sendable, Equatable, Identifiable {
    public let id: String, name: String
    public let members: [Launcher]
    public var running: Int { members.count(where: \.isRunning) }
    public var added: Date? { members.compactMap(\.file.added).min() }
}
public enum LaunchRow: Sendable, Equatable, Identifiable {
    case one(Launcher), many(LaunchGroup)
    public var id: String { switch self { case .one(let l): l.id; case .many(let g): g.id } }
}

/// What goes on or comes back without being asked, as far as it is this person's own and not some app's.
public struct Background: Sendable, Equatable {
    public var lost: [Launcher] = [], failing: [Launcher] = [], open: [LeftOpen] = [], own: [LaunchRow] = []
    /// Since when the script of a launch file has not been seen, by that file. Kept from one start of the program to the next.
    public var missed: [String: Date] = [:]
    public init() {}
    public var isEmpty: Bool { lost.isEmpty && failing.isEmpty && open.isEmpty && own.isEmpty }
    /// A failure that has been looked at is no news, and another number is another failure.
    public var failures: Set<String> { Set(failing.map { "\($0.file.label) \($0.failure ?? 0)" }) }

    /// The same without some launch files, until the next look.
    public func without(_ files: Set<String>) -> Background {
        var out = self
        out.lost.removeAll { files.contains($0.id) }
        out.failing.removeAll { files.contains($0.id) }
        out.own = own.compactMap { row in
            switch row {
            case .one(let l): return files.contains(l.id) ? nil : row
            case .many(let g):
                let left = g.members.filter { !files.contains($0.id) }
                return left.count > 1 ? .many(LaunchGroup(id: g.id, name: g.name, members: left)) : left.first.map { .one($0) }
            }
        }
        return out
    }

    static func launchers(_ files: [LaunchFile], jobs: [String: Launchd.Job], off: Set<String>, failures: FailureWatch, missed: [String: Date], finder: LostFinder, isOfVendor: (String) -> Bool, now: Date) -> Background {
        var out = Background(), all: [Launcher] = []
        for f in files where !f.isForeign && !off.contains(f.label) && !(f.isOff && jobs[f.label] == nil) {
            let home = finder.home, thing = f.thing, folder = f.folder ?? thing.map { ($0 as NSString).deletingLastPathComponent }
            // A program signed by a company and put anywhere but among the person's own work came with an app.
            if let thing, !f.words.isInterpreted, !Workshop.isWork(thing, home: home), isOfVendor(thing) { continue }
            let place = f.isOfHomebrew ? "Homebrew" : LeftOpen.site(of: folder, home: home)
            var l = Launcher(file: f, name: f.name, place: place, folder: folder, isRunning: jobs[f.label]?.pid != nil)
            switch finding(of: f, finder) {
            case .missing(let since):
                let first = min(since, missed[f.path] ?? now)
                out.missed[f.path] = first
                l.isLost = !l.isRunning && now.timeIntervalSince(first) >= LostFinder.patience
            case .away(let disk): l.disk = disk
            case .here, .unknown: break
            }
            if !l.isLost, l.disk == nil { l.failure = l.isRunning ? nil : failures.failure(of: f.label, at: now) }
            all.append(l)
        }
        out.lost = all.filter(\.isLost)
        let groups = projects(of: all.filter { !$0.isLost }, home: finder.home)
        for i in all.indices { if let g = groups[all[i].id] { all[i].place = g.name } }
        out.failing = all.filter { $0.failure != nil }
        let rest = all.filter { !$0.isLost && $0.failure == nil }
        var rows: [LaunchRow] = [], done: Set<String> = []
        for l in rest {
            guard let g = groups[l.id] else { rows.append(.one(l)); continue }
            guard done.insert(g.key).inserted else { continue }
            let members = rest.filter { groups[$0.id]?.key == g.key }.sorted { ($0.isRunning ? 0 : 1, $0.id) < ($1.isRunning ? 0 : 1, $1.id) }
            rows.append(members.count > 1 ? .many(LaunchGroup(id: "group-" + g.key, name: g.name, members: members)) : .one(l))
        }
        /// Projects first, the largest of them at the top, and what came with Homebrew last.
        func rank(_ r: LaunchRow) -> (Int, Int, String) {
            switch r { case .many(let g): (0, -g.members.count, g.name.lowercased()); case .one(let l): (l.file.isOfHomebrew ? 2 : 1, 0, l.name.lowercased()) }
        }
        out.own = rows.sorted { rank($0) < rank($1) }
        return out
    }

    /// Only what the launch file is there for counts. When a program that opens the script has gone, the script itself is still somebody's.
    private static func finding(of f: LaunchFile, _ finder: LostFinder) -> LostFinder.Finding {
        guard let thing = f.thing else {
            guard let folder = f.folder, case .away(let disk) = finder.look(folder) else { return .unknown }
            return .away(disk: disk)
        }
        let found = finder.look(thing)
        if found == .here, let folder = f.folder, case .away(let disk) = finder.look(folder) { return .away(disk: disk) }
        return found
    }

    /// A copy of a project that somebody has made and named by hand is known by its own name. The names Claude gives say nothing.
    private static func project(of folder: String, home: String) -> String {
        guard let p = Workshop.place(folder, home: home) else { return folder }
        return p.worktree.flatMap { $0.contains("/.claude/worktrees/") ? nil : $0 } ?? p.repository
    }

    /// Labels of one project begin alike ("uz.sayt.front", "uz.sayt.queue"), and so do those of one person. What makes them a project is a folder they share deep enough.
    private static func projects(of all: [Launcher], home: String) -> [String: (key: String, name: String)] {
        var out: [String: (key: String, name: String)] = [:]
        let alike = Dictionary(grouping: all.filter { !$0.file.isOfHomebrew }) { $0.file.label.split(separator: ".").dropLast().joined(separator: ".") }
        for (key, members) in alike where !key.isEmpty && members.count > 1 {
            let folders = members.compactMap { l in l.folder.flatMap { Workshop.isWork($0, home: home) ? project(of: $0, home: home) : nil } }
            guard folders.count > 1, var shared = folders.first?.split(separator: "/") else { continue }
            for f in folders.dropFirst() { shared = zip(shared, f.split(separator: "/")).prefix { $0 == $1 }.map(\.0) }
            let path = "/" + shared.joined(separator: "/")
            // "~/Projects" is where projects lie, and "~/Projects/shop" is one. So is any folder that is a repository.
            let depth = path.hasPrefix(home + "/") ? path.dropFirst(home.count + 1).split(separator: "/").count : path.hasPrefix("/Volumes/") ? shared.count - 2 : 0
            guard depth >= 2 || depth == 1 && FileManager.default.fileExists(atPath: path + "/.git"), let name = shared.last else { continue }
            for l in members { out[l.id] = (key, String(name)) }
        }
        return out
    }
}

/// Looks at it now and then, on a quiet queue of its own, and remembers what failed before.
public final class BackgroundWatch: @unchecked Sendable {
    private let queue = DispatchQueue(label: "uz.cubeam.background", qos: .utility)
    private let workspace: Workspace, table = ProcessTable()
    private var failures = FailureWatch(), missed: [String: Date], vendors: [String: Bool] = [:]

    public init(_ workspace: Workspace, missed: [String: Date] = [:]) { self.workspace = workspace; self.missed = missed }

    /// `listeners` tell which of the programs answers on which port.
    public func look(_ listeners: [Listener] = []) async -> Background {
        await withCheckedContinuation { c in queue.async { [self] in c.resume(returning: read(listeners)) } }
    }

    private func read(_ listeners: [Listener]) -> Background {
        let now = Date.now, jobs = workspace.launchd.jobs(), files = LaunchFile.all(in: workspace)
        failures.look(jobs, at: now)
        var out = Background.launchers(files, jobs: jobs, off: files.isEmpty ? [] : workspace.launchd.off(), failures: failures, missed: missed,
                                       finder: LostFinder(home: workspace.home.path), isOfVendor: isOfVendor, now: now)
        missed = out.missed
        // A pretend Mac has no programs, and those of the real one are not to be touched from it.
        guard workspace.trashOverride == nil else { return out }
        let ports = Dictionary(listeners.map { ($0.process, [$0.port]) }, uniquingKeysWith: +)
        out.open = LeftOpen.find(table.read(withOthers: false), kept: Set(jobs.values.compactMap(\.pid)), ports: ports, home: workspace.home.path, now: now, .init(isOfVendor: isOfVendor))
        return out
    }
    private func isOfVendor(_ path: String) -> Bool {
        if let known = vendors[path] { return known }
        let found = Signature.read(URL(filePath: path))?.team != nil
        vendors[path] = found
        return found
    }
}
