import Foundation

/// What can be offered when space is short.
public struct RoomOffer: Sendable, Equatable, Codable {
    /// Finished worktrees, those to begin with first.
    public var works: [FinishedWork] = []
    public var sizes = TogetherSize()
    public var chosen: Set<String> = []
    /// Only when the worktrees do not bring enough: what its own programs fill again by themselves.
    public var caches: [CleanItem] = []
    /// The largest of those whose work is not finished. Only shown, never touched.
    public var unfinished: [FinishedWork] = []
    public init() {}

    public var cacheBytes: Int64 { caches.reduce(0) { $0 + $1.size } }
    public func freed(_ paths: Set<String>, withCaches: Bool) -> Int64 { sizes.freed(paths) + (withCaches ? cacheBytes : 0) }
    /// Too little to trouble anybody with.
    public var isWorthIt: Bool { freed(chosen, withCaches: true) >= 300_000_000 }
}

/// What the person has said yes to.
public struct FinishedOrder: Sendable, Equatable, Codable {
    public var works: [FinishedWork], way: FinishedWay, evenOnlyHere: Bool, caches: [CleanItem]
    public init(_ works: [FinishedWork], _ way: FinishedWay, evenOnlyHere: Bool = false, caches: [CleanItem] = []) { self.works = works; self.way = way; self.evenOnlyHere = evenOnlyHere; self.caches = caches }
}

/// What became of it. The free space is measured before and after, never calculated.
public struct FinishedOutcome: Sendable, Equatable, Codable {
    public var gone: [GoneWorktree] = []
    public var caches = 0
    /// Those that stayed because something in them is nowhere else.
    public var onlyHere: [FinishedWork] = []
    /// By name, with the reason.
    public var failed: [String: String] = [:]
    /// What was erased, by the sizes, and what the disk says of it.
    public var erased: Int64 = 0
    public var before: Int64 = 0, after: Int64 = 0
    /// Time Machine keeps a picture of the disk with the erased files still in it.
    public var isHeld = false
    public init() {}

    /// Others free space and fill it at the same time. No more is claimed than what was erased.
    public var gained: Int64 { min(max(0, after - before), erased) }
    /// macOS may hold on to the blocks for the sake of a backup, and then nothing has become free yet.
    public var hasMadeRoom: Bool { erased > 0 && gained >= erased / 2 }
}

/// The whole work with finished worktrees without a window: looking, judging, erasing, bringing back.
public struct FinishedDesk: Sendable {
    let workspace: Workspace, git: Git
    public let github: GitHub?, shelf: WorktreeShelf
    let runningApps: @Sendable () -> Set<String>

    /// nil without git.
    public init?(_ w: Workspace, id: String, runningApps: @escaping @Sendable () -> Set<String>) {
        guard let git = Git.locate() else { return nil }
        workspace = w; self.git = git; self.runningApps = runningApps
        shelf = WorktreeShelf(in: w, id: id)
        github = GitHub.link(in: w) == .ready ? GitHub.locate(in: w) : nil
    }
    private var remover: Remover { Remover(workspace, git: git, runningApps: runningApps) }
    private var judge: FinishedJudge { FinishedJudge(workspace, git: git, github: github) }

    public struct Look: Sendable, Codable {
        public var works: [FinishedWork] = []
        /// GitHub's answers by project, for the next time.
        public var pulls: [String: [Pull]] = [:]
        /// Projects GitHub did not answer about.
        public var silent: [String] = []
        /// Projects that could not be read at all. What was known of them still counts.
        public var unread: [String] = []
        public init() {}
    }

    /// Quick, and only at commits. A project GitHub did not answer about is judged by what was known and by git.
    public func look(_ repositories: [URL], known: [String: [Pull]] = [:]) async -> Look {
        let judge = judge
        let all = (try? await concurrentMap(repositories, limit: 3) { repo -> (String, [FinishedWork]?, Bool) in
            let known = known[repo.path] ?? []
            if let w = try? judge.stages(in: repo, known: known) { return (repo.path, w, judge.github != nil) }
            return (repo.path, try? judge.stages(in: repo, known: known, asks: false), false)
        }) ?? []
        var out = Look()
        for (repo, works, isAnswered) in all {
            guard let works else { out.unread.append(repo); continue }
            if works.isEmpty { continue }
            out.works += works
            out.pulls[repo] = works.compactMap(\.pull)
            if !isAnswered, github != nil { out.silent.append(repo) }
        }
        return out
    }

    /// Goes through the files of each, two at a time.
    public func judged(_ works: [FinishedWork]) async -> [FinishedWork] {
        let judge = judge
        return (try? await concurrentMap(works, limit: 2) { judge.judge($0) }) ?? []
    }

    /// Which to offer so that `goal` bytes become free.
    public func room(_ works: [FinishedWork], goal: Int64) async -> RoomOffer {
        let judged = await judged(works.filter { $0.stage != nil }), ready = judged.filter { FinishedWay.listed.allows($0) }
        var out = RoomOffer()
        out.sizes = (try? await TogetherSize.measure(ready.map(\.url))) ?? .init()
        let plan = RoomPlan(ready, sizes: out.sizes, goal: goal)
        out.works = plan.all.map { w in var w = w; w.size = plan.sizes.own[w.path]; return w }
        out.chosen = plan.chosen
        guard plan.missing > 0 else { return out }
        // As few as will do, and only what `eraseAtOnce` would let go as well.
        var missing = plan.missing
        let remover = remover, found = (try? await DeveloperScanner(workspace, runningApps: runningApps()).scan { _ in }) ?? []
        for c in found.filter({ $0.verdict == .safe && remover.comesBack($0) }).sorted(by: { $0.size > $1.size }) where missing > 0 && c.size > 50_000_000 {
            out.caches.append(c)
            missing -= c.size
        }
        let isReady = Set(ready.map(\.path)), other = works.filter { !isReady.contains($0.path) }
        let sized = (try? await concurrentMap(Array(other.prefix(12)), limit: 2) { w -> FinishedWork in
            var w = judged.first { $0.path == w.path } ?? judge.judge(w)
            w.size = try TreeWalker.measure(w.url).size
            return w
        }) ?? []
        out.unfinished = Array(sized.filter { ($0.size ?? 0) > 500_000_000 }.sorted { ($0.size ?? 0) > ($1.size ?? 0) }.prefix(3))
        return out
    }

    /// One after the other. What does not go is told, and does not hold back the rest. `began` hears which one is next.
    public func erase(_ order: FinishedOrder, began: (Int) -> Void = { _ in }) async -> FinishedOutcome {
        var out = FinishedOutcome()
        let sizes = (try? await TogetherSize.measure(order.works.map(\.url))) ?? .init()
        func free() -> Int64 { DiskSpace.current(at: workspace.home)?.free ?? 0 }
        out.before = free()
        remover.finishLeft(shelf)
        for (i, w) in order.works.enumerated() {
            // Somebody is leaving the app. The one under way was finished, the others stay.
            if Task.isCancelled { break }
            began(i + 1)
            do {
                // Only so that the journal can say how much room it took.
                var sized = w
                sized.size = sizes.own[w.path] ?? w.size
                var g = try remover.eraseFinished(sized, order.way, evenOnlyHere: order.evenOnlyHere, shelf: shelf)
                if let size = sizes.own[w.path] { g.size = size; shelf.note(g.id, size: size) }
                out.gone.append(g)
            } catch Remover.FinishedError.onlyHere(let files) {
                var w = w
                w.onlyHere = files
                out.onlyHere.append(w)
            } catch { out.failed[w.name] = SafetyError.words(error) }
        }
        out.erased = sizes.freed(out.gone.map(\.path))
        for (i, c) in order.caches.enumerated() where !Task.isCancelled && remover.comesBack(c) {
            began(order.works.count + i + 1)
            do {
                if try remover.eraseAtOnce(await remover.moveToTrash(c)) { out.caches += 1; out.erased += c.size }
            } catch { out.failed[c.name] = SafetyError.words(error) }
        }
        // The disk counts up a little later.
        out.after = free()
        for _ in 0..<12 where !Task.isCancelled && out.erased > 0 && out.after - out.before < out.erased * 9 / 10 {
            try? await Task.sleep(for: .milliseconds(300))
            out.after = free()
        }
        if out.erased > 0, !out.hasMadeRoom {
            let said = try? Command.run(URL(filePath: "/usr/bin/tmutil"), ["listlocalsnapshots", "/"], timeout: 20)
            out.isHeld = said.map { String(decoding: $0, as: UTF8.self).contains("com.apple.TimeMachine") } ?? false
        }
        return out
    }

    public struct Returned: Sendable, Codable {
        /// Those that stand in their place again, even if a file of theirs is still missing.
        public var back: [UUID] = []
        public var failed: [UUID: String] = [:]
    }
    public func bringBack(_ ids: [UUID]) -> Returned {
        var out = Returned()
        for id in ids {
            guard let g = shelf.load(id) else { out.failed[id] = SafetyError.missing.localizedDescription; continue }
            do { try remover.bringBack(g, shelf: shelf) } catch { out.failed[id] = SafetyError.words(error) }
            if shelf.load(id)?.state == .back { out.back.append(id) }
        }
        return out
    }

    /// Finishes what was cut in two, and forgets what is older than thirty days.
    public func tidy() {
        remover.finishLeft(shelf)
        shelf.forgetOld()
    }

    /// `quietly` looks only where macOS does not ask the person. What was known of the other places is not in the answer.
    public func repositories(quietly: Bool = false) async -> [URL] { (try? await WorktreeScanner(workspace, git: git).repositories(quietly: quietly) { _ in }) ?? [] }
}
