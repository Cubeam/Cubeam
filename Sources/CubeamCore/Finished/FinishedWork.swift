import Foundation

/// A worktree an agent opened, and how far its work has come. Measured by what is on GitHub, never by days.
public struct FinishedWork: Sendable, Equatable, Codable, Identifiable {
    public enum Stage: Int, Sendable, Codable, Comparable {
        /// Every commit is on GitHub, with a pull request.
        case sent
        case merged
        public static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
    }
    /// Why it stays. Whatever is not known for sure is a reason too.
    public enum Stay: Sendable, Equatable, Codable {
        case working, locked, unsaved(Int), onlyCommits(Int), unfinishedMerge, nested, noPull, unreadable
        /// macOS starts something in it from this launch file.
        case launched(String)
    }
    /// A file or a folder that is nowhere else and too large to be laid aside in passing.
    public struct OnlyHere: Sendable, Equatable, Codable {
        public let path: String, size: Int64, isFolder: Bool
        /// What was in it when it was found. Not in questions of older versions.
        let stamp: String?
        public init(path: String, size: Int64, isFolder: Bool = false) { self.init(path: path, size: size, isFolder: isFolder, stamp: nil) }
        init(path: String, size: Int64, isFolder: Bool, stamp: String?) { self.path = path; self.size = size; self.isFolder = isFolder; self.stamp = stamp }

        /// Named in the question, and nothing was written into it since. How much room it takes says nothing about that.
        func isMeant(by asked: [OnlyHere]) -> Bool { stamp != nil && asked.contains { $0.path == path && $0.stamp == stamp } }
    }

    public var id: String { path }
    public let path: String, repository: String
    public let branch: String?, head: String
    public var pull: Pull?
    public var stage: Stage?
    public var stay: Stay?
    /// Something was committed in this very folder. Not so in one that was opened only to look, or brought back.
    public var hasBegun = true
    public var presence = Presence.nobody
    public var lastTouched = Date.distantPast
    public var onlyHere: [OnlyHere] = []
    /// How many small files will be laid aside.
    public var small = 0
    /// What comes back when it alone goes. nil until measured.
    public var size: Int64?

    public var url: URL { URL(filePath: path) }
    public var name: String { Self.name(path, repository, branch ?? pull?.branch) }
    /// Codex calls every folder after the project and only the one above it differs.
    static func name(_ path: String, _ repository: String, _ branch: String?) -> String {
        let last = (path as NSString).lastPathComponent
        return last != (repository as NSString).lastPathComponent ? last : branch ?? ((path as NSString).deletingLastPathComponent as NSString).lastPathComponent
    }
    public var project: String { (repository as NSString).lastPathComponent }
    /// Nothing of it would be lost, as far as this Mac and GitHub can say.
    public var isFinished: Bool { stage != nil && stay == nil }
    /// Merged, or sent with a pull request. Of the rest git knows only that the server has it.
    var hasEnded: Bool { stage == .merged || stage == .sent && pull != nil }
    public func quiet(at now: Date = .now) -> TimeInterval { now.timeIntervalSince(lastTouched) }

    public init(path: String, repository: String, branch: String?, head: String, pull: Pull? = nil, stage: Stage? = nil, stay: Stay? = nil, size: Int64? = nil) {
        self.path = path; self.repository = repository; self.branch = branch; self.head = head
        self.pull = pull; self.stage = stage; self.stay = stay; self.size = size
    }
}

/// On whose word a worktree goes. Each asks for something else before it lets go.
public enum FinishedWay: String, Sendable, Codable {
    /// The person said yes to a question about this very one.
    case asked
    /// One of several in a list the person has seen.
    case listed
    /// Nobody is asked: merged, or a project that may always go.
    case merged, always

    /// For how long nobody may have touched it. An hour where no person looks.
    public var quietTime: TimeInterval { switch self { case .asked: 0; case .listed: 120; case .always: 600; case .merged: 3600 } }

    public func allows(_ w: FinishedWork, evenOnlyHere: Bool = false, at now: Date = .now) -> Bool {
        guard w.isFinished, w.onlyHere.isEmpty || evenOnlyHere && self == .asked else { return false }
        // Judged by git alone, it may stand in a list somebody reads, and no more.
        guard w.pull != nil || self == .listed else { return false }
        // An agent that waits for the person may sit there when the person is asked, and at no other time.
        guard w.presence == .nobody || self == .asked && w.presence < .working else { return false }
        return w.quiet(at: now) >= quietTime && (self != .merged || w.stage == .merged)
    }
    /// The moment to put the question: the agent has said its last word, or has been silent for two minutes.
    public static func mayAsk(_ w: FinishedWork, at now: Date = .now) -> Bool {
        w.isFinished && w.pull != nil && (w.presence == .resting || w.presence < .resting && w.quiet(at: now) >= 120)
    }
}

/// Finds out which worktrees are finished. The first look is quick and only at commits; the second goes through the files of one worktree.
public struct FinishedJudge: Sendable {
    let workspace: Workspace, git: Git, github: GitHub?
    public init(_ workspace: Workspace, git: Git, github: GitHub?) { self.workspace = workspace; self.git = git; self.github = github }

    /// The worktrees of agents in one project, each with its pull request when there is one. Reads no files, only what git keeps.
    /// `known` are answers GitHub gave earlier: a merged one never changes, so it is not asked about again while the commit is the same.
    /// Without GitHub, `asks` false or no `gh`, git says what it can: what the main branch on the server holds is merged, what the server has is sent.
    /// `ofAgentsOnly` false takes in those the person has opened.
    public func stages(in repository: URL, known: [Pull] = [], asks: Bool = true, ofAgentsOnly: Bool = true) throws -> [FinishedWork] {
        guard FileManager.default.fileExists(atPath: repository.path + "/.git/worktrees") else { return [] }
        let listed = try git.linkedWorktrees(of: repository).filter { w in
            let url = SafetyGuard.canonical(URL(filePath: w.path))
            return (!ofAgentsOnly || WorktreeScanner.isAgentMade(url)) && SafetyGuard.isInside(url, workspace.home) && FileManager.default.fileExists(atPath: w.path)
        }
        guard !listed.isEmpty else { return [] }
        let sent = Sent(repository, git: git), names = listed.map { branches(of: $0, sent, in: repository) }
        let trunks = trunks(of: repository), known = known.filter { !trunks.contains($0.branch) }, settled = known.filter { $0.state == .merged }
        let begun = Set(listed.filter(Self.hasBegun).map(\.path))
        var pulls = known, missing = Set(names.indices.filter { i in !settled.contains { $0.head == listed[i].head } }.flatMap { names[$0] })
        // The branch it went out under was deleted on the server, and only its commit is left to know it by.
        let nameless = Set(names.indices.filter { i in names[i].isEmpty && begun.contains(listed[i].path) && !settled.contains { $0.head == listed[i].head } }.map { listed[$0].head })
        if asks, let github, !missing.isEmpty || !nameless.isEmpty {
            missing.subtract(settled.filter { p in listed.contains { $0.head == p.head } }.map(\.branch))
            // Most of them were never sent anywhere, and GitHub is not asked about each of those by name.
            let new = try github.pulls(of: missing, sent: sent.names.union(known.map(\.branch)), heads: Set(listed.map(\.head)), nameless: nameless, in: repository, git: git).filter { !trunks.contains($0.branch) }
            pulls = known.filter { !missing.contains($0.branch) } + new
        }
        let isAlone = !asks || github == nil, trunk = isAlone ? self.trunk(of: repository) : nil
        return listed.enumerated().map { i, w in
            var out = FinishedWork(path: w.path, repository: repository.path, branch: w.branch, head: w.head)
            out.hasBegun = begun.contains(w.path)
            (out.pull, out.stage) = stage(w, pulls.filter { names[i].contains($0.branch) || $0.head == w.head && out.hasBegun }, hasBegun: out.hasBegun, in: repository, asks: asks)
            // What was a draft or was turned down when GitHub last spoke of it is no finished work because GitHub is silent now.
            if out.stage == nil, isAlone, out.hasBegun, out.pull?.state != .draft, out.pull?.state != .closed {
                if let trunk, (try? git.run(["merge-base", "--is-ancestor", w.head, trunk], in: repository)) != nil { out.stage = .merged }
                else if (try? git.count([w.head, "--not", "--remotes"], in: repository)) == 0 { out.stage = .sent }
                if out.stage != nil { out.pull = nil }
            }
            if out.stage == nil { out.stay = .noPull }
            if w.locked { out.stay = .locked }
            return out
        }
    }

    /// Branches that live on after every merge. A pull request from one of them, a release perhaps, says nothing of the work somebody began there.
    private func trunks(of repository: URL) -> Set<String> {
        let main = (try? git.run(["symbolic-ref", "-q", "refs/remotes/origin/HEAD"], in: repository))?.trimmingCharacters(in: .whitespacesAndNewlines)
        return Self.trunks.union(main.map { [String($0.dropFirst(20))] } ?? [])
    }
    private static let trunks: Set<String> = ["HEAD", "main", "master", "develop", "development", "dev", "trunk", "staging", "production"]

    /// The main branch as the server had it at the last fetch.
    private func trunk(of repository: URL) -> String? {
        ["refs/remotes/origin/HEAD", "refs/remotes/origin/main", "refs/remotes/origin/master"].first { (try? git.run(["rev-parse", "-q", "--verify", $0], in: repository)) != nil }
    }

    /// What git remembers of the branches that were sent: those the server had at the last look, and under which name each goes there.
    private struct Sent {
        var names: Set<String>, targets: [String: String] = [:]
        init(_ repository: URL, git: Git) {
            names = Set(((try? git.run(["for-each-ref", "--format=%(refname:lstrip=3)", "refs/remotes"], in: repository)) ?? "").split(separator: "\n").map(String.init))
            for line in ((try? git.run(["config", "--get-regexp", "^branch\\..*\\.merge$"], in: repository)) ?? "").split(separator: "\n") {
                let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
                guard parts.count == 2, parts[1].hasPrefix("refs/heads/") else { continue }
                targets[String(parts[0].dropFirst(7).dropLast(6))] = String(parts[1].dropFirst(11))
            }
            names.formUnion(targets.values)
        }
    }
    /// The names its commits may have on GitHub. An agent may push under another one, or work without any.
    private func branches(of w: Git.Listed, _ sent: Sent, in repository: URL) -> Set<String> {
        var out = Set<String>()
        if let b = w.branch {
            out.insert(b)
            if let target = sent.targets[b] { out.insert(target) }
        } else {
            let there = (try? git.run(["for-each-ref", "--points-at", w.head, "--format=%(refname:lstrip=3)", "refs/remotes"], in: repository)) ?? ""
            out.formUnion(there.split(separator: "\n").map(String.init))
        }
        return out.subtracting(trunks(of: repository))
    }

    /// The best that can be said of it. A pull request that was closed says nothing: the work may go on elsewhere.
    /// What comes back carries the commit of the worktree itself, so that the same answer serves the next time.
    private func stage(_ w: Git.Listed, _ pulls: [Pull], hasBegun: Bool, in repository: URL, asks: Bool) -> (Pull?, FinishedWork.Stage?) {
        let new = pulls.sorted { $0.number > $1.number }
        for p in new where p.state == .open || p.state == .merged {
            // One where nothing was done yet has not finished anything: opened to look at somebody's pull request, or to begin where another work has ended.
            // Only its very own branch, merged, needs no more proof.
            guard hasBegun ? p.head == w.head || isPart(w.head, of: p, in: repository, asks: asks) : p.head == w.head && p.state == .merged && p.branch == w.branch else { continue }
            return (Pull(number: p.number, state: p.state, head: w.head, branch: p.branch), p.state == .merged ? .merged : .sent)
        }
        return (new.first, nil)
    }
    /// One commit more than was sent, and it is unfinished. One less is as good, when the rest was added on GitHub.
    private func isPart(_ head: String, of p: Pull, in repository: URL, asks: Bool) -> Bool {
        if (try? git.run(["cat-file", "-e", p.head + "^{commit}"], in: repository)) != nil {
            return (try? git.run(["merge-base", "--is-ancestor", head, p.head], in: repository)) != nil
        }
        // The commit GitHub speaks of was never fetched.
        return asks && github?.commits(of: p.number, in: repository, git: git).contains(head) == true
    }
    /// Something was committed right here, which git notes for each worktree by itself.
    static func hasBegun(_ w: Git.Listed) -> Bool {
        guard let link = try? String(contentsOfFile: w.path + "/.git", encoding: .utf8), link.hasPrefix("gitdir: ") else { return false }
        return steps(in: URL(filePath: link.dropFirst(8).trimmingCharacters(in: .whitespacesAndNewlines), relativeTo: URL(filePath: w.path, directoryHint: .isDirectory))).contains(where: \.isMadeHere)
    }
    /// Every move of `HEAD` git has noted in one place: from which commit, to which, and by what.
    private struct Step {
        let old: String, new: String, what: Substring
        /// A commit came into being. Catching up with others makes none, and neither does the beginning or the end of a rebase.
        var isMadeHere: Bool {
            let action = what.prefix { $0 != ":" }
            guard let word = action.split(separator: " ").first, ["commit", "cherry-pick", "merge", "rebase", "pull", "am", "revert"].contains(String(word)) else { return false }
            if ["(start)", "(finish)", "(abort)", "(skip)", "(reset)"].contains(where: action.contains) { return false }
            return !(["merge", "pull"].contains(String(word)) && what.hasSuffix("Fast-forward"))
        }
    }
    private static func steps(in gitFolder: URL) -> [Step] {
        guard let data = try? Data(contentsOf: gitFolder.appending(path: "logs/HEAD")) else { return [] }
        return String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { line in
            let ids = line.split(separator: " ", maxSplits: 2), parts = line.split(separator: "\t", maxSplits: 1)
            return ids.count == 3 && parts.count == 2 ? Step(old: String(ids[0]), new: String(ids[1]), what: parts[1]) : nil
        }
    }
    /// Commits made here without a branch and then left for another place. Only the notes of this very folder still know them, and those go with it.
    /// One that was changed or put into another afterwards lives on in its successor and is not meant, and neither is one whose branch somebody has deleted.
    private func leftBehind(_ folder: URL, _ gitFolder: URL, keptBy refs: [String]) throws -> Int {
        let steps = Self.steps(in: gitFolder), made = Set(steps.filter(\.isMadeHere).map(\.new)), from = "checkout: moving from "
        let left = made.intersection(steps.filter { s in s.what.hasPrefix(from) && s.old == s.what.dropFirst(from.count).prefix { $0 != " " } }.map(\.old))
        return left.isEmpty ? 0 : try git.count(["--ignore-missing"] + left.sorted() + ["--not"] + refs, in: folder)
    }

    /// Goes through one worktree and says whether anything in it would be lost. The stage is taken from the quick look, everything else is read anew.
    public func judge(_ work: FinishedWork) -> FinishedWork { read(work).work }

    /// The same, with what lies in it and in no commit.
    func read(_ work: FinishedWork) -> (work: FinishedWork, own: OwnFiles) {
        var own = OwnFiles()
        return (judge(work, Programs.now(), OpenFiles.recent(for: work.url), &own), own)
    }
    private func judge(_ work: FinishedWork, _ programs: Programs, _ open: OpenFiles, _ files: inout OwnFiles) -> FinishedWork {
        var w = work
        let url = work.url, repository = URL(filePath: work.repository), scanner = WorktreeScanner(workspace, git: git)
        w.onlyHere = []; w.small = 0
        func stays(_ why: FinishedWork.Stay) -> FinishedWork { w.stay = why; return w }
        let real = SafetyGuard.canonical(url).path
        guard let listed = try? git.linkedWorktrees(of: repository).first(where: { SafetyGuard.canonical(URL(filePath: $0.path)).path == real }) else { return stays(.unreadable) }
        // A commit made since the quick look has a stage of its own to earn.
        guard listed.head == work.head else { w.stage = nil; return stays(.noPull) }
        w.stay = nil
        w.lastTouched = scanner.lastActivity(url)
        if listed.locked { return stays(.locked) }
        if let agent = LaunchNeeds(workspace).agent(needing: url) { return stays(.launched(agent)) }
        guard w.stage != nil else { return stays(.noPull) }
        do {
            let status = try git.run(["status", "--porcelain", "-z", "--untracked-files=normal", "--ignore-submodules=none"], in: url).split(separator: "\0").count
            if status > 0 { return stays(.unsaved(status)) }
            let hidden = try git.editsItWasToldToHide(url)
            if hidden > 0 { return stays(.unsaved(hidden)) }
            // Merged as this very commit, or kept by a branch, a tag or a server.
            if listed.branch == nil, w.pull?.head != listed.head {
                let lost = try git.count(["HEAD", "--not", "--branches", "--tags", "--remotes"], in: url)
                if lost > 0 { return stays(.onlyCommits(lost)) }
            }
            let own = try gitFolder(of: url), left = try leftBehind(url, own, keptBy: ["HEAD", "--branches", "--tags", "--remotes"])
            if left > 0 { return stays(.onlyCommits(left)) }
            if WorktreeScanner.unfinished.contains(where: { FileManager.default.fileExists(atPath: own.appending(path: $0).path) }) { return stays(.unfinishedMerge) }

            // Asked often while an agent is at work, so what costs little comes first.
            w.presence = Programs.presence(programs.inside(url), isOver: LastWord.isOver(in: url, home: workspace.home), quiet: w.quiet())
            if open.workOn(url) { w.presence = .working }
            if w.presence < .working { w.presence = max(w.presence, Elsewhere(home: workspace.home).talk(about: url, of: repository)) }
            if w.presence < .open, open.hold(url) || Elsewhere.isInEditor(url, open.paths) { w.presence = .open }
            // Docker that does not answer may well have one.
            if w.presence < .working, let isIn = Elsewhere.isInContainer(url, docker: workspace.tools.docker) { if isIn { w.presence = .working } } else { w.presence = max(w.presence, .open) }
            if w.presence == .working { return stays(.working) }
            let filtered = try git.editsAFilterHides(url)
            if filtered > 0 { return stays(.unsaved(filtered)) }
            let measure = try TreeWalker.measure(url)
            w.lastTouched = max(w.lastTouched, measure.newest)
            if measure.nestedRepositories.count > 80 || measure.nestedRepositories.contains(where: { !isKeptElsewhere(URL(filePath: $0)) }) { return stays(.nested) }
            files = try OwnFiles.read(url, repository: repository, git: git, nested: measure.nestedRepositories.map { URL(filePath: $0) })
            w.small = files.small.count
            w.onlyHere = files.onlyHere.map { .init(path: $0.path, size: $0.size, isFolder: $0.isFolder, stamp: $0.stamp) }
            w.size = measure.size
            return w
        } catch { return stays(.unreadable) }
    }

    /// A package a tool fetched with git, or a submodule: nothing changed in it and every commit known to a server.
    private func isKeptElsewhere(_ folder: URL) -> Bool {
        guard let changed = try? git.run(["status", "--porcelain", "--untracked-files=normal"], in: folder), changed.isEmpty,
              (try? git.editsItWasToldToHide(folder)) == 0, (try? git.editsAFilterHides(folder)) == 0,
              let place = try? gitFolder(of: folder), (try? leftBehind(folder, place, keptBy: ["--remotes"])) == 0,
              (try? madeHereAndNotSent(folder, place)) == 0,
              (try? git.run(["rev-parse", "-q", "--verify", "refs/stash"], in: folder)) == nil,
              let own = try? git.count(["HEAD", "--branches", "--not", "--tags", "--remotes"], in: folder) else { return false }
        return own == 0
    }

    /// A tag may be the person's own and never have left this Mac. One a tool has fetched holds no commit that was made here.
    private func madeHereAndNotSent(_ folder: URL, _ gitFolder: URL) throws -> Int {
        let made = Set(Self.steps(in: gitFolder).filter(\.isMadeHere).map(\.new))
        guard !made.isEmpty else { return 0 }
        return try git.run(["rev-list", "HEAD", "--branches", "--tags", "--not", "--remotes"], in: folder).split(separator: "\n").count { made.contains(String($0)) }
    }

    private func gitFolder(of folder: URL) throws -> URL { URL(filePath: try git.run(["rev-parse", "--absolute-git-dir"], in: folder).trimmingCharacters(in: .newlines)) }
}
