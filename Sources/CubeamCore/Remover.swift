import Foundation

public struct Removed: Sendable, Equatable {
    /// One file or folder: where it was and where it is in the Trash.
    public struct Move: Sendable, Equatable {
        public let from: URL, to: URL
        /// Which file that is. nil when macOS does not let the app look into the Trash.
        let mark: FileMark?
        /// The person has stopped the erasing in the middle of it: half of a cache, which is of no use in its place.
        var isCut = false
        init(from: URL, to: URL, mark: FileMark?, isCut: Bool = false) { self.from = from; self.to = to; self.mark = mark; self.isCut = isCut }
        init(from: URL, to: URL) { self.init(from: from, to: to, mark: FileMark(to)) }
        /// By path: the same folder may be written with a slash at the end or without.
        public static func == (a: Self, b: Self) -> Bool { a.from.path == b.from.path && a.to.path == b.to.path && a.mark == b.mark }

        /// Not there any more, or something else stands there under its name.
        var isGone: Bool { Remover.isGone(to) || isAnother }
        var isAnother: Bool { if let mark, let now = FileMark(to) { mark != now } else { false } }
        /// A folder that still belongs to the administrator: only Finder moves or erases it, after the password.
        var isOfAdministrator: Bool { var st = stat(); return lstat(to.path, &st) == 0 && st.st_mode & S_IFMT == S_IFDIR && st.st_uid != getuid() }
        /// Surely there, and the same.
        var isThere: Bool { mark != nil && FileMark(to) == mark }
        /// Nobody knows where it was: it was found in the Trash (`Asking.unlisted`), and its place there stands for the other.
        var hasNoPlace: Bool { from.path == to.path }
        /// Cubeam cannot erase it: a folder of somebody else that is closed to the person, or one with such a folder right in it.
        var isClosed: Bool { isClosed(to: getuid()) }
        func isClosed(to person: uid_t) -> Bool {
            if Self.isClosed(to, to: person) { return true }
            // The person's own folders are not looked into, for there may be thousands of files. A box of `Asking.whole` is their own, and what it holds is not.
            guard hasNoPlace || isOfAdministrator else { return false }
            return ((try? FileManager.default.contentsOfDirectory(atPath: to.path)) ?? []).contains { Self.isClosed(to.appending(path: $0), to: person) }
        }
        static func isClosed(_ url: URL, to person: uid_t) -> Bool {
            var st = stat()
            return lstat(url.path, &st) == 0 && st.st_mode & S_IFMT == S_IFDIR && st.st_uid != person && access(url.path, W_OK) != 0
        }
    }
    public let item: CleanItem
    /// Empty when the item's own program deleted it at once. More than one for an item made of many files.
    public let moves: [Move]
    /// Of what a program left in many places, those that could not go, and why. The rest has gone.
    public let refused: RemovalFailure?
    public let why: Why
    /// A service of it has not ended. Its launch file is gone, so it does with the next start of the Mac.
    public internal(set) var stillRuns = false
    /// One that lies inside the app runs on out of the Trash (`InnerService`).
    public internal(set) var innerRuns = false
    /// A launch file for all of the Mac is among it.
    public var hasService: Bool { moves.contains { $0.from.path.hasPrefix("/Library/LaunchDaemons/") || $0.from.path.hasPrefix("/Library/LaunchAgents/") } }
    /// Why it went, and whether the person ticked it themselves. Kept beside the thing: one that is read back from the list of the Trash knows neither any more.
    public struct Why: Sendable, Equatable {
        public let reason: Reason?, isByHand: Bool
        init(reason: Reason?, isByHand: Bool) { self.reason = reason; self.isByHand = isByHand }
        init(_ item: CleanItem) {
            reason = Reason.of(item)
            // Nobody has to be reminded of having taken an app away. Of a copy one more is there, and of a spent installer its app.
            isByHand = switch item.kind { case .application, .trace, .copy: false; default: item.verdict == .review && reason != .installers }
        }
    }

    init(item: CleanItem, moves: [Move], refused: RemovalFailure? = nil, why: Why? = nil) { self.item = item; self.moves = moves; self.refused = refused; self.why = why ?? Why(item) }
    init(item: CleanItem, trashed: URL?) { self.init(item: item, moves: trashed.map { [Move(from: item.url, to: $0)] } ?? []) }

    /// nil when the item's own program deleted it at once.
    public var trashed: URL? { moves.first?.to }
    /// Something of it is kept only for the way back.
    public var needsSettling: Bool { if case .worktree = item.kind { item.verdict == .safe && !moves.isEmpty } else { false } }
    /// Nothing of it is in the Trash any more. Only macOS's plain "no such file" counts: without the access to the disk everything there looks missing.
    public var isGone: Bool {
        // Another folder in the place of a frozen project is worth a word, so that one is left to the freezer's own check.
        if case .project = item.kind { return !moves.isEmpty && moves.allSatisfy { Remover.isGone($0.to) } }
        return !moves.isEmpty && moves.allSatisfy(\.isGone)
    }
    /// Trying once more does not help, and Finder does.
    public var needsFinder: Bool { moves.contains { $0.isOfAdministrator || $0.isClosed } }
    /// Told beforehand: only Finder erases it, after the password.
    public var isForFinder: Bool { moves.contains(where: \.isClosed) }
    public var hasNoPlace: Bool { moves.contains(where: \.hasNoPlace) }
    /// Nothing but what is left of a cache whose erasing was stopped.
    var isCut: Bool { !moves.isEmpty && moves.allSatisfy(\.isCut) }
    /// Seen in the Trash with its own eyes, so there is really something to erase.
    public var isThere: Bool { moves.contains(where: \.isThere) }
}

public struct RemovalFailure: Sendable, Equatable {
    public let item: CleanItem
    public let reason: String
    /// Trying once more can help: an app gets closed, a permission given. What has changed needs another look first.
    public let canRetry: Bool
    /// The reason in one word that is the same in every language.
    public var code = "other"
    /// The same for the journal, with the numbers of macOS.
    var trouble: Deed.Trouble?
    public init(item: CleanItem, reason: String, canRetry: Bool = false) { self.item = item; self.reason = reason; self.canRetry = canRetry }
    public init(item: CleanItem, _ error: any Error) {
        let isForeign = SafetyError.isForeign(error), known = isForeign ? SafetyError.of(error) : error as? SafetyError
        let canRetry = switch known {
        case .changedSinceScan, .protectedPlace, .outsideAllowedArea, .notAWorktree, .missing, .placeTaken, .lockedPlace, .readOnly, .noTrash, .halfErased: false
        case .appIsRunning, .notClosed, .noPermission, .fileLocked, .noPassword, .toolFailed, .inUse, .noRoom, .macOSFailed, nil: true
        }
        self.init(item: item, reason: (known ?? error).localizedDescription, canRetry: canRetry)
        code = known?.code ?? "other"
        trouble = .init(error)
    }
}

/// Moves items to the Trash, and can then put back or erase exactly those items and nothing else in it.
public struct Remover: Sendable {
    let workspace: Workspace
    let git: Git?
    let runningApps: @Sendable () -> Set<String>
    /// Where the programs of this Mac run from.
    var programs: @Sendable () -> [String] = InnerService.programs

    public init(_ workspace: Workspace, git: Git?, runningApps: @escaping @Sendable () -> Set<String>) {
        self.workspace = workspace
        self.git = git
        self.runningApps = runningApps
    }

    /// Whatever comes of it, the journal knows.
    public func moveToTrash(_ item: CleanItem) async throws -> Removed {
        if item.asksPassword { return try await moveToTrash(asking: [item])[0].get() }
        guard let journal = workspace.journal else { return try await move(item) }
        let heard = Undertone()
        do {
            let r = try await Undertone.$now.withValue(heard) { try await move(item) }
            // The original of a project goes only because its frozen copy stands for it, and the freezer writes both down as one.
            if case .project = item.kind {} else { journal.went(r, in: workspace) }
            return r
        } catch {
            if case .project = item.kind {} else { journal.failed(.trashed, item, error, heard: heard.numbers, in: workspace) }
            throw error
        }
    }
    /// The list may be days old. Whoever was told what lies in a build folder and ticked it has decided; of anything else they do not know.
    private func confirmInside(_ item: CleanItem) throws {
        if let now = try BuildInside.look(in: item.url, home: workspace.home, git: git), now != item.inside { throw SafetyError.changedSinceScan(now.words) }
    }

    private func move(_ item: CleanItem) async throws -> Removed {
        try SafetyGuard(workspace).check(item)
        switch item.kind {
        case .worktree(let repository):
            guard let git else { throw SafetyError.notAWorktree }
            let now = try WorktreeScanner(workspace, git: git).inspectAgain(item.url, repository: repository)
            // Anything new since the person looked at the list stops the removal.
            guard now.verdict <= item.verdict, now.verdict == .safe || now.note == item.note
            else { throw SafetyError.changedSinceScan(now.note) }
        case .buildCache(let worktree):
            guard let git else { throw SafetyError.notAWorktree }
            try WorktreeScanner(workspace, git: git).confirmCache(item.url, in: worktree)
            try confirmInside(item)
        case .application(let id):
            if runningApps().contains(id) { throw SafetyError.appIsRunning }
            return await telling(Removed(item: item, trashed: try await trash(item.url)))
        case .trace(let trace):
            return try await trash(item, trace, isAlone: try staysAlone(trace))
        case .developer:
            let owners = DeveloperScanner.place(of: item.url, in: workspace)?.owners ?? []
            if !runningApps().isDisjoint(with: owners) { throw SafetyError.appIsRunning }
            if OpenFiles.now().touch(item.url) { throw SafetyError.inUse }
        case .simulator(let id):
            guard let now = workspace.tools.simulators()?.first(where: { $0.id == id }) else { throw SafetyError.toolFailed }
            if now.isBooted { throw SafetyError.appIsRunning }
        case .agent: try AgentScanner(workspace, runningApps: runningApps()).confirm(item.url)
        case .pieces(let pieces): return try await trash(item, try await AgentScanner(workspace, runningApps: runningApps()).confirm(pieces))
        case .copy(let twin): try CopyScanner.confirm(item.url, twin)
        case .tool(let job):
            try workspace.tools.run(job)
            return Removed(item: item, trashed: nil)
        case .project(let frozen):
            let freezer = Freezer(workspace)
            try freezer.confirm(frozen, standsFor: item.url)
            // Pressing takes minutes, and somebody may have opened the project meanwhile.
            try freezer.waitUntilFree(item.url)
            guard try TreeFacts.read(item.url).print == frozen.record?.tree else { throw FreezeError.changed }
            let trashed = try await trash(item.url)
            // Opened or written to while it moved: a program would go on working in the Trash, so the folder goes back.
            do { try freezer.confirm(original: trashed, of: frozen) } catch {
                do { try FileManager.default.moveItem(at: trashed, to: item.url) } catch { throw FreezeError.leftInTrash }
                throw error
            }
            return Removed(item: item, trashed: trashed)
        case .thawed(let proof): try Freezer(workspace).confirm(proof, of: item.url)
        case .launcher(let proof):
            let now = try rest(item, proof)
            do { return Removed(item: item.launched(now), trashed: try await trash(item.url)) } catch {
                if now.wasLoaded { _ = workspace.launchd.take(item.url) }
                throw error
            }
        // The list may be some days old, and the app open by now.
        case .junk:
            if JunkScanner.isOpen(item.url, runningApps()) { throw SafetyError.appIsRunning }
            // A look at every open file of the Mac takes far longer than the move itself, and there may be thousands of these.
            // Only half a second old: inside a folder somebody may begin to write without the folder itself changing.
            if OpenFiles.recent(for: item.url, within: 0.5).workOn(item.url), await OpenFiles.isWorkedOn(item.url) { throw SafetyError.inUse }
            // Something has come in since, or the list was made before anybody looked inside. Whoever was told of it and ticked it has decided.
            if item.verdict == .safe, let stranger = JunkScanner.stranger(in: item.url) { throw SafetyError.changedSinceScan(stranger) }
        case .largeFile:
            if OpenFiles.recent(for: item.url).workOn(item.url) { throw SafetyError.inUse }
            try confirmInside(item)
        }

        return Removed(item: item, trashed: try await trash(item.url))
    }

    /// Whether the app of these still stands there. Then only what it does not miss may go without it, whatever was ticked.
    /// `going`: apps that leave in the same move.
    private func staysAlone(_ trace: Trace, going: Set<String> = []) throws -> Bool {
        let id = trace.bundleID.lowercased()
        if runningApps().contains(where: { $0.lowercased() == id }) { throw SafetyError.appIsRunning }
        let isHere = AppScanner.bundles(in: workspace).contains { $0.1.lowercased() == id }
        // Somebody who took it away and put it in again wants it as it is.
        if trace.isGone, isHere || trace.was.map(FileManager.default.fileExists) == true { throw SafetyError.changedSinceScan("Ilova qayta örnatilgan") }
        let isAlone = !trace.isGone && isHere && !going.contains(id)
        if isAlone, !trace.sort.goesAlone { throw SafetyError.changedSinceScan(Trace.onlyWithItsApp) }
        return isAlone
    }

    /// Apps and parts of apps that only an administrator may move, in one move, so that macOS asks for the password once. Nobody but macOS sees it.
    /// Without the password all of them stay where they are. One answer for each, in the same order.
    public func moveToTrash(asking items: [CleanItem]) async -> [Result<Removed, any Error>] {
        guard let journal = workspace.journal else { return await move(asking: items) }
        let heard = Undertone(), all = await Undertone.$now.withValue(heard) { await move(asking: items) }
        for (item, answer) in zip(items, all) {
            switch answer {
            case .success(let r): journal.went(r, in: workspace)
            case .failure(let error): journal.failed(.trashed, item, error, heard: heard.numbers, in: workspace)
            }
        }
        return all
    }
    private func move(asking items: [CleanItem]) async -> [Result<Removed, any Error>] {
        var ready: [[Trace.Part]] = [], left: [[Trace.Part]] = [], why: [(any Error)?] = [], going: Set<String> = []
        // First the apps: their parts may only go when they do.
        func isApp(_ i: CleanItem) -> String? { if case .application(let id) = i.kind { id.lowercased() } else { nil } }
        for i in items where isApp(i) != nil { if (try? SafetyGuard(workspace).check(i)) != nil, !runningApps().contains(where: { $0.lowercased() == isApp(i) }) { going.insert(isApp(i)!) } }
        OpenFiles.anew()
        for item in items {
            var go: [Trace.Part] = [], stay: [Trace.Part] = [], reason: (any Error)?
            do {
                try SafetyGuard(workspace).check(item)
                if let id = isApp(item) {
                    guard going.contains(id) else { throw SafetyError.appIsRunning }
                    go = [Trace.Part(path: item.url.path, size: item.size)]
                } else if case .trace(let trace) = item.kind {
                    let isAlone = try staysAlone(trace, going: going), owner = trace.owner()
                    for set in trace.sets {
                        do { go += try await confirmed(set, of: trace, owner, isAlone: isAlone) } catch {
                            stay += set.filter { !Self.isGone(URL(filePath: $0.path)) }
                            if reason == nil || !RemovalFailure(item: item, reason!).canRetry { reason = error }
                        }
                    }
                } else { throw SafetyError.protectedPlace }
            } catch { reason = error }
            ready.append(go); left.append(stay); why.append(reason)
        }
        var moved: [String: URL] = [:], refusal: (any Error)?, running: Set<String> = []
        let all = ready.joined().map { URL(filePath: $0.path) }
        // What goes without a password after all is no reason to ask for one.
        for url in all { if let to = try? await quietly(url) { moved[url.path] = to } }
        let rest = all.filter { moved[$0.path] == nil }
        if !rest.isEmpty {
            let answer = await workspace.asking.move(rest)
            for (from, to) in answer.moved { moved[from.path] = to }
            (refusal, running) = (answer.error, answer.running)
            if let refusal { Undertone.now?.hear(refusal) }
        }
        var out = items.indices.map { n -> Result<Removed, any Error> in
            let item = items[n], went = ready[n].filter { moved[$0.path] != nil }, stayed = left[n] + ready[n].filter { moved[$0.path] == nil && !Self.isGone(URL(filePath: $0.path)) }
            let reason = went.count < ready[n].count ? Asking.why(refusal) : why[n]
            guard !went.isEmpty else { return .failure(reason ?? SafetyError.missing) }
            let moves = went.map { Removed.Move(from: URL(filePath: $0.path), to: moved[$0.path]!) }
            guard case .trace(let trace) = item.kind else { return .success(Removed(item: item, moves: moves)) }
            var r = Removed(item: item.with(went, of: trace), moves: moves, refused: stayed.isEmpty ? nil : reason.map { RemovalFailure(item: item.with(stayed, of: trace), $0) })
            r.stillRuns = went.contains { running.contains($0.path) }
            return .success(r)
        }
        for n in out.indices where isApp(items[n]) != nil { if case .success(let r) = out[n] { out[n] = .success(await telling(r)) } }
        return out
    }
    /// An app that has gone, and whether a service inside it runs on.
    private func telling(_ r: Removed) async -> Removed {
        var r = r
        for m in r.moves where !r.innerRuns { r.innerRuns = await InnerService.runs(in: m.to, programs: programs) }
        return r
    }

    /// The last look at what has to go together: which of it is still there. Throws when any of it may not go now.
    private func confirmed(_ set: [Trace.Part], of trace: Trace, _ owner: OriginContents.Owner, isAlone: Bool) async throws -> [Trace.Part] {
        let there = set.filter { !Self.isGone(URL(filePath: $0.path)) }
        for part in there {
            let url = URL(filePath: part.path)
            try trace.confirm(url, of: owner, in: workspace, isAlone: isAlone)
            if OpenFiles.recent(for: url).workOn(url), await OpenFiles.isWorkedOn(url) { throw SafetyError.inUse }
        }
        return there
    }

    /// What did not come back of a thing that did.
    public struct CameBack: Sendable, Equatable {
        /// Places of parts that somebody has erased from the Trash meanwhile.
        public var lost: [String] = []
        /// What goes on lying in the Trash: older ones from the same place, or a part whose erasing was stopped halfway.
        public var left: Removed?
        /// A worktree whose record git would not take back. Its files are all there.
        public var hasNoGit = false
    }
    /// The same of many that came back, by name.
    public struct CameBackAll: Sendable {
        var lost: [String] = [], strange: [String] = [], older: [String] = []
        /// What goes on lying in the Trash.
        public private(set) var left: [Removed] = []
        public init() {}
        public mutating func add(_ r: Removed, _ came: CameBack) {
            if !came.lost.isEmpty { lost.append(came.lost.count == 1 ? (came.lost[0] as NSString).lastPathComponent : r.item.fullName) }
            if came.hasNoGit { strange.append(r.item.fullName) }
            if let rest = came.left { left.append(rest); older.append(r.item.fullName) }
        }
        /// nil when all of it is as it was. The gravest first: what is lost is told before what only lies elsewhere.
        public var words: Phrase? {
            func names(_ all: [String]) -> String { all.prefix(3).joined(separator: ", ") + (all.count > 3 ? " +\(all.count - 3)" : "") }
            if !lost.isEmpty { return "Savatda yöq edi, qaytmadi: \(names(lost))" }
            if !strange.isEmpty { return "Fayllari joyida, lekin git tanimaydi: \(names(strange))" }
            return older.isEmpty ? nil : "Savatda yana bir nusxasi qoldi: \(names(older))"
        }
    }

    /// Back to where it was: all of it that still lies in the Trash, or nothing. What stands there now is never replaced.
    /// Of two that were taken from one place the newest comes back, and the older stays in the Trash.
    @discardableResult public func putBack(_ removed: Removed) throws -> CameBack {
        let heard = Undertone()
        do {
            let (came, back) = try Undertone.$now.withValue(heard) { try bring(removed) }
            workspace.journal?.write(Deed(.returned, removed.item, places: came.map(\.from.path), in: workspace))
            return back
        } catch {
            workspace.journal?.failed(.returned, removed.item, error, heard: heard.numbers, in: workspace)
            throw error
        }
    }
    private func bring(_ removed: Removed) throws -> ([Removed.Move], CameBack) {
        // The frozen copy stands for a project; the freezer has its own way back.
        if case .project = removed.item.kind { throw SafetyError.protectedPlace }
        guard !removed.moves.isEmpty else { throw SafetyError.missing }
        Self.erasing.lock()
        defer { Self.erasing.unlock() }
        let fm = FileManager.default
        for m in removed.moves { guard isInTrash(SafetyGuard.canonical(m.to)) else { throw SafetyError.outsideAllowedArea } }
        let there = removed.moves.filter { !$0.isGone }, whole = Self.newest(there.filter { !$0.isCut })
        guard !there.isEmpty else { throw SafetyError.missing }
        guard !whole.isEmpty else { throw SafetyError.halfErased }
        for m in whole {
            guard !m.hasNoPlace else { throw SafetyError.lockedPlace }
            guard Self.isGone(m.from) else { throw SafetyError.placeTaken }
            // Finder can put it back, after the password.
            let folder = m.from.deletingLastPathComponent().path
            if access(folder, F_OK) == 0, access(folder, W_OK) != 0 || m.isOfAdministrator { throw SafetyError.lockedPlace }
        }
        var done: [Removed.Move] = []
        do {
            for m in whole {
                try fm.createDirectory(at: m.from.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.moveItem(at: m.to, to: m.from)
                done.append(m)
            }
        } catch {
            for m in done.reversed() { try? fm.moveItem(at: m.from, to: m.to) }
            Undertone.now?.hear(error)
            throw SafetyError.of(error)
        }
        let records = GitRecords(in: workspace), places = Set(there.map(\.from.path))
        var back = CameBack()
        // Each by its mark: one from an earlier start is not known as a worktree any more.
        for m in whole { if let mark = m.mark, records.bring(mark, to: m.from, git) == false { back.hasNoGit = true } }
        for m in removed.moves where !places.contains(m.from.path) && !back.lost.contains(m.from.path) { back.lost.append(m.from.path) }
        let rest = there.filter { !whole.contains($0) }
        if !rest.isEmpty {
            var item = removed.item
            item.size = rest.reduce(0) { $0 + ((try? TreeWalker.measure($1.to).size) ?? 0) }
            back.left = Removed(item: item, moves: rest, why: removed.why)
        }
        return (whole, back)
    }
    /// One for each place, the one that came to the Trash last. macOS notes when a thing came into the folder it lies in.
    private static func newest(_ moves: [Removed.Move]) -> [Removed.Move] {
        var out: [Removed.Move] = [], at: [String: Int] = [:]
        func came(_ m: Removed.Move) -> Date? { try? URL(filePath: m.to.path).resourceValues(forKeys: [.addedToDirectoryDateKey]).addedToDirectoryDate }
        for m in moves {
            guard let i = at[m.from.path] else { at[m.from.path] = out.count; out.append(m); continue }
            // Where macOS does not say, the one that was written down later.
            if let a = came(out[i]), let b = came(m), a > b { continue }
            out[i] = m
        }
        return out
    }

    /// Once the page with its result is closed. Until then git's record of a worktree stays where it was; from here on it is kept aside (`GitRecords`),
    /// so that the branch and the place are free and the worktree still works as before when it is put back. One in which something was at stake keeps its record in git.
    public func settle(_ removed: Removed) {
        guard removed.needsSettling, case .worktree(let repository) = removed.item.kind, let git else { return }
        for m in removed.moves { _ = GitRecords(in: workspace).take(m, of: repository, git) }
    }
    /// It has left the Trash for good, and git's record of it has no use any more.
    private func forget(_ removed: Removed) {
        var wasKept = false
        for m in removed.moves { if let mark = m.mark, GitRecords(in: workspace).drop(mark) { wasKept = true } }
        // `git worktree remove` deletes what stands at that place, so there must be nothing.
        guard !wasKept, removed.needsSettling, case .worktree(let repository) = removed.item.kind, Self.isGone(removed.item.url) else { return }
        _ = try? git?.run(["worktree", "remove", removed.item.url.path], in: repository)
    }

    /// All of the pieces, or none: when one cannot be moved, those already in the Trash are put back.
    private func trash(_ item: CleanItem, _ pieces: [Pieces.Piece]) async throws -> Removed {
        var moved: [(from: URL, to: URL)] = []
        do {
            for piece in pieces {
                let url = URL(filePath: piece.path)
                moved.append((url, try await trash(url)))
            }
        } catch {
            for m in moved.reversed() { try? FileManager.default.moveItem(at: m.to, to: m.from) }
            throw error
        }
        var item = item
        item.size = pieces.reduce(0) { $0 + $1.size }
        return Removed(item: item, moves: moved.map { .init(from: $0.from, to: $0.to) })
    }

    /// Each place by itself: one where the person has saved something since the list was made stays, and does not hold back the others.
    private func trash(_ item: CleanItem, _ trace: Trace, isAlone: Bool) async throws -> Removed {
        let owner = trace.owner()
        OpenFiles.anew()
        var moves: [Removed.Move] = [], gone: [Trace.Part] = [], left: [Trace.Part] = [], why: (any Error)?
        for set in trace.sets {
            do {
                for part in try await confirmed(set, of: trace, owner, isAlone: isAlone) {
                    let url = URL(filePath: part.path)
                    moves.append(.init(from: url, to: try await trash(url)))
                    gone.append(part)
                }
            } catch {
                left += set.filter { p in !Self.isGone(URL(filePath: p.path)) }
                // What may help at the next try says more than what will not.
                if why == nil || !RemovalFailure(item: item, why!).canRetry { why = error }
            }
        }
        if !isAlone { tidy(above: gone.map(\.path)) }
        guard !gone.isEmpty else { throw why ?? SafetyError.missing }
        return Removed(item: item.with(gone, of: trace), moves: moves, refused: why.map { RemovalFailure(item: item.with(left, of: trace), $0) })
    }

    /// The folders that held what has just gone and hold nothing any more. A way back makes them anew. Never a folder that is not a program's.
    private func tidy(above paths: [String]) {
        for path in paths {
            var up = URL(filePath: path).deletingLastPathComponent()
            while SafetyGuard(workspace).allowsTidying(up), let inside = try? FileManager.default.contentsOfDirectory(atPath: up.path), inside.allSatisfy({ $0 == ".DS_Store" }) {
                if !inside.isEmpty { unlink(up.path + "/.DS_Store") }
                // Takes only what is empty, whatever has come into it meanwhile.
                guard rmdir(up.path) == 0 else { break }
                up.deleteLastPathComponent()
            }
        }
    }

    private func trash(_ item: URL) async throws -> URL {
        do { return try await quietly(item) } catch {
            let why = SafetyError.of(error)
            Undertone.now?.hear(error)
            // Locked in Finder by the person. macOS says "not allowed" of that too, and no permission in the settings would help.
            var st = stat()
            if why == .noPermission, lstat(item.path, &st) == 0, st.st_flags & UInt32(UF_IMMUTABLE) != 0 { throw SafetyError.fileLocked }
            // "No such file" can be said of the Trash too. Only what is really gone counts as gone.
            guard why == .missing, !Self.isGone(item) else { throw why }
            throw SafetyError.macOSFailed((error as NSError).code)
        }
    }
    /// Nobody is asked anything.
    private func quietly(_ item: URL) async throws -> URL {
        let fm = FileManager.default
        if let folder = workspace.trashOverride {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let target = folder.appending(path: "\(UUID().uuidString)-\(item.lastPathComponent)")
            try fm.moveItem(at: item, to: target)
            return target
        }
        var result: NSURL?
        try fm.trashItem(at: item, resultingItemURL: &result)
        guard let url = result as URL? else { throw SafetyError.macOSFailed(0) }
        return url
    }

    /// One of Cubeam's own things, when the person takes it off the Mac (`OwnTraces`). Where the app lies in a folder of the administrator, macOS asks for the password.
    @discardableResult public func moveOwn(_ url: URL, of id: String) async throws -> URL {
        try SafetyGuard(workspace).check(own: url, of: id)
        do { return try await trash(url) } catch {
            guard AppScanner.bundleID(url) == id, SafetyError.of(error) == .noPermission else { throw error }
            let answer = await workspace.asking.move([url])
            guard let to = answer.moved[url] else { throw Asking.why(answer.error) }
            return to
        }
    }

    static func isGone(_ url: URL) -> Bool {
        var st = stat()
        return lstat(url.path, &st) != 0 && errno == ENOENT
    }

    /// The person has stopped the erasing in the middle of a cache.
    public struct Stopped: Error {
        /// What still lies in the Trash of it, and how much has gone.
        public let left: Removed, erased: Int64
    }

    /// Permanently erases things this app itself moved to the Trash. What is gone already, emptied in Finder say, is no failure.
    /// `stops`: a cache may be left half erased when the person stops the meter, and then `Stopped` is thrown. Everything else is finished first, whatever is asked for here.
    public func erase(_ removed: Removed, _ meter: EraseMeter? = nil, stops: Bool = false) throws {
        do {
            // What somebody else has erased is not told as a deed of Cubeam.
            guard try wipe(removed, meter, stops: stops && meter != nil && (removed.isCut || comesBack(moved: removed))) else { return }
        } catch let stop as Stopped {
            var item = removed.item
            item.size = stop.erased
            if stop.erased > 0 { workspace.journal?.write(Deed(.erased, item, places: removed.moves.map(\.from.path), in: workspace, why: removed.why)) }
            throw stop
        } catch {
            workspace.journal?.failed(.erased, removed.item, error, in: workspace)
            throw error
        }
        workspace.journal?.write(Deed(.erased, removed.item, places: removed.moves.map(\.from.path), in: workspace, why: removed.why))
    }
    /// false when nothing of it was there any more.
    private func wipe(_ removed: Removed, _ meter: EraseMeter?, stops: Bool) throws -> Bool {
        // One at a time: a second run would trip over what the first is just taking away.
        Self.erasing.lock()
        defer { Self.erasing.unlock() }
        if removed.isGone {
            if case .simulator(let id) = removed.item.kind { workspace.tools.forget(simulator: id) }
            forget(removed)
            return false
        }
        // From here on the frozen copy is the only one: the folder in the Trash must still be the one that was frozen, and the copy is read through once more.
        if case .project(let frozen) = removed.item.kind {
            guard let trashed = removed.trashed else { throw SafetyError.missing }
            try Freezer(workspace).confirm(frozen, standsFor: removed.item.url)
            try Freezer(workspace).confirm(original: trashed, of: frozen)
        }
        for (n, m) in removed.moves.enumerated() where !m.isAnother {
            do { try erase(m.to, meter, stops: stops) } catch let stop as Eraser.Stopped {
                var rest = Array(removed.moves[n...]), item = removed.item
                if stop.hasBegun { rest[0].isCut = true }
                let erased = min(meter?.current ?? 0, item.size)
                item.size -= erased
                throw Stopped(left: Removed(item: item, moves: rest, why: removed.why), erased: erased)
            }
        }
        // Until now the simulator could be put back, so Xcode kept its record.
        if case .simulator(let id) = removed.item.kind { workspace.tools.forget(simulator: id) }
        forget(removed)
        return true
    }

    static let erasing = NSLock()

    private func isInTrash(_ url: URL) -> Bool {
        if let folder = workspace.trashOverride { return SafetyGuard.isInside(url, folder) }
        return Self.isInRealTrash(url)
    }
    /// Right in the Trash, or in a folder there: what would not go on alone went with the one it stood in (`Asking.whole`).
    static func isInRealTrash(_ url: URL) -> Bool {
        let folder = url.deletingLastPathComponent()
        return [folder, folder.deletingLastPathComponent()].contains { $0.lastPathComponent == ".Trash" } || url.path.contains("/.Trashes/")
    }

    private func erase(_ trashed: URL, _ meter: EraseMeter?, stops: Bool) throws {
        let url = SafetyGuard.canonical(trashed)
        guard isInTrash(url) else { throw SafetyError.outsideAllowedArea }
        do { try Eraser.remove(url, meter, stops: stops) } catch let stop as Eraser.Stopped { throw stop } catch {
            if Self.isGone(url) { return }
            // Folders closed to writing and locked files, as caches and projects have them.
            Freezer.unlock(url)
            do { try Eraser.remove(url, meter, stops: stops) } catch { if !Self.isGone(url) { throw error } }
        }
    }
}
