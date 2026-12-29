import Darwin
import Foundation

/// Finished worktrees do not wait in the Trash: what is in them is on GitHub, and the Trash would keep the very space that is missing.
/// This is the only way past it for a worktree, and it believes nobody: everything is looked at once more, right before.
extension Remover {
    public enum FinishedError: Error, Equatable, LocalizedError {
        /// Files that are nowhere else. Nothing was touched.
        case onlyHere([FinishedWork.OnlyHere])
        case notFinished
        case notOpened, filesLeft
        public var errorDescription: String? {
            switch self {
            case .onlyHere(let f): tr("Faqat şu yerda bor: \(f.first?.path ?? "")")
            case .notFinished: tr("Işi hali tugamagan")
            case .notOpened: tr("Git uni yana oça olmadi")
            case .filesLeft: tr("Worktree qaytdi, lekin saqlangan fayllarining hammasi joyiga tuşmadi")
            }
        }
    }

    /// Erases one worktree for good and says what is left of it on the shelf. `evenOnlyHere` is the answer to a question about the very files that `work` names.
    ///
    /// Its folder first leaves its place, all at once. Nobody can save into it by its name any more, and only then is it looked at for the last time.
    /// Up to that moment everything can be put back, and whoever finds it cut in two does just that.
    public func eraseFinished(_ work: FinishedWork, _ way: FinishedWay, evenOnlyHere: Bool = false, shelf: WorktreeShelf, meter: EraseMeter? = nil) throws -> GoneWorktree {
        var deed = Deed(.erased, work.name, kind: "worktree", size: work.size ?? 0, places: [work.path], in: workspace)
        deed.details = ["way \(way.rawValue)"]
        return try noting(deed) { try eraseNow(work, way, evenOnlyHere: evenOnlyHere, shelf: shelf, meter: meter) }
    }
    private func noting<T>(_ deed: Deed, _ work: () throws -> T) throws -> T {
        do {
            let out = try work()
            workspace.journal?.end(deed)
            return out
        } catch {
            workspace.journal?.end(deed, error)
            throw error
        }
    }
    private func eraseNow(_ work: FinishedWork, _ way: FinishedWay, evenOnlyHere: Bool, shelf: WorktreeShelf, meter: EraseMeter?) throws -> GoneWorktree {
        guard let git, let stage = work.stage else { throw FinishedError.notFinished }
        try SafetyGuard(workspace).check(finished: work)
        let gone = try shelf.alone { () throws -> GoneWorktree in
            OpenFiles.anew()
            let began = Date.now.timeIntervalSince1970
            let (now, own) = FinishedJudge(workspace, git: git, github: nil).read(work)
            // A yes to one film is no yes to another that has come since, nor to what was written into it since.
            let isMeant = evenOnlyHere && way == .asked && now.onlyHere.allSatisfy { $0.isMeant(by: work.onlyHere) }
            if now.isFinished, !now.onlyHere.isEmpty, !isMeant { throw FinishedError.onlyHere(now.onlyHere) }
            guard now.isFinished, now.stage == stage, way.allows(now, evenOnlyHere: isMeant) else { throw FinishedError.notFinished }
            // Somebody wanted it back. Without a question it does not go a second time until something new was done in it.
            if way == .merged || way == .always, !now.hasBegun, shelf.all().contains(where: { $0.path == work.path && $0.state != .gone }) { throw FinishedError.notFinished }
            var gone = try shelf.keep(now, own, way: way)
            guard rename(work.url.path, gone.aside.path) == 0 else { let why = SafetyError.of(errno: errno); shelf.drop(gone.id); throw why }
            do {
                guard isAsItWas(gone, since: began), isLeftAlone(gone, way, quiet: now.quiet()) else { throw SafetyError.changedSinceScan("Yana özgarmoqda") }
                (gone.state, gone.isLeft, gone.at) = (.gone, true, .now)
                try shelf.save(gone)
            } catch { putBack(gone, shelf); throw error }
            unregister(gone)
            // What would not go is tried again with every tidying. The worktree has left its place and can come back either way.
            try? clear(&gone, shelf, meter)
            return gone
        }
        guard let gone else { throw SafetyError.inUse }
        return gone
    }

    /// Not a single file or folder was written, made, renamed or taken away since. What cannot be read cannot be vouched for.
    private func isAsItWas(_ g: GoneWorktree, since: TimeInterval) -> Bool {
        guard g.mark != nil, FileMark(g.aside) == g.mark, let top = strdup(g.aside.path) else { return false }
        defer { free(top) }
        var words: [UnsafeMutablePointer<CChar>?] = [top, nil]
        guard let walk = fts_open(&words, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return false }
        defer { fts_close(walk) }
        func seconds(_ t: timespec) -> TimeInterval { TimeInterval(t.tv_sec) + TimeInterval(t.tv_nsec) / 1e9 }
        while let e = fts_read(walk) {
            let kind = Int32(e.pointee.fts_info)
            if kind == FTS_DP { continue }
            guard ![FTS_DNR, FTS_ERR, FTS_NS, FTS_DC].contains(kind), let st = e.pointee.fts_statp?.pointee else { return false }
            // Moving it has touched the folder itself, though not its list of names.
            if e.pointee.fts_level == 0 { if kind != FTS_D || seconds(st.st_mtimespec) >= since { return false } }
            else if seconds(st.st_ctimespec) >= since { return false }
        }
        // It ends with nothing to say, or because something went wrong.
        return errno == 0
    }

    /// No commit was made meanwhile, and nobody has begun to work in it.
    private func isLeftAlone(_ g: GoneWorktree, _ way: FinishedWay, quiet: TimeInterval) -> Bool {
        func real(_ path: String) -> String { SafetyGuard.canonical(URL(filePath: path)).path }
        guard let listed = try? git?.linkedWorktrees(of: URL(filePath: g.repository)).first(where: { real($0.path) == real(g.path) }), listed.head == g.head, !listed.locked else { return false }
        let inside = Programs.now().inside(g.aside)
        if way != .asked, !inside.isEmpty { return false }
        let talk = Elsewhere(home: workspace.home).talk(about: URL(filePath: g.path), of: URL(filePath: g.repository))
        if talk == .working || way != .asked && talk != .nobody { return false }
        // The agent that has said its last word may still sit there.
        return Programs.presence(inside, isOver: LastWord.isOver(in: URL(filePath: g.path), home: workspace.home), quiet: quiet) != .working && !OpenFiles.now().workOn(g.aside)
    }

    /// Only into an empty place. If somebody has taken it, the folder waits beside it, and the next tidying tries again.
    private func putBack(_ g: GoneWorktree, _ shelf: WorktreeShelf) {
        if Self.isGone(g.aside) || rename(g.aside.path, g.path) == 0 { return shelf.drop(g.id) }
        var g = g
        (g.state, g.isLeft) = (.keeping, false)
        try? shelf.save(g)
    }
    /// Git forgets it, the branch stays. Git would delete what stands there, so there must be nothing.
    private func unregister(_ g: GoneWorktree) {
        if Self.isGone(URL(filePath: g.path)) { _ = try? git?.run(["worktree", "remove", g.path], in: URL(filePath: g.repository)) }
    }
    private func clear(_ g: inout GoneWorktree, _ shelf: WorktreeShelf, _ meter: EraseMeter?) throws {
        let url = g.aside
        if !Self.isGone(url) {
            guard g.mark != nil, FileMark(url) == g.mark, SafetyGuard.isInside(SafetyGuard.canonical(url), workspace.home) else { throw SafetyError.protectedPlace }
            do { try Eraser.remove(url, meter) } catch {
                Freezer.unlock(url)
                do { try Eraser.remove(url, meter) } catch { if !Self.isGone(url) { throw SafetyError.of(error) } }
            }
        }
        g.isLeft = false
        try shelf.save(g)
    }

    /// What a crash or a lost battery has cut in two. Before the last look it goes back to its place, after it the rest is erased. One that was being opened is opened.
    public func finishLeft(_ shelf: WorktreeShelf) {
        guard FileManager.default.fileExists(atPath: shelf.folder.path) else { return }
        _ = try? shelf.alone(waits: false) {
            for var g in shelf.all() {
                if g.state == .keeping {
                    // Somebody has taken it away themselves. Then its files here may be the last ones.
                    if Self.isGone(g.aside), Self.isGone(URL(filePath: g.path)), !g.files.isEmpty { g.state = .gone; try? shelf.save(g) } else { putBack(g, shelf) }
                } else if g.state == .opening {
                    try? raise(&g, shelf)
                } else if g.isLeft {
                    if g.state == .gone { unregister(g) }
                    try? clear(&g, shelf, nil)
                }
            }
        }
    }

    /// Opens it again where it was, with its own files. What tools make, `node_modules` and the like, they make anew.
    public func bringBack(_ gone: GoneWorktree, shelf: WorktreeShelf) throws {
        try noting(Deed(.returned, gone.name, kind: "worktree", size: gone.size, places: [gone.path], in: workspace)) { try bringNow(gone, shelf) }
    }
    private func bringNow(_ gone: GoneWorktree, _ shelf: WorktreeShelf) throws {
        let isDone: Bool? = try shelf.alone {
            guard var g = shelf.load(gone.id), g.state == .gone || g.state == .opening || g.owesFiles else { throw SafetyError.missing }
            try raise(&g, shelf)
            return true
        }
        if isDone == nil { throw SafetyError.inUse }
    }
    /// `opening` is written before git begins. Whoever finds that later goes on from there, and does not take the folder for somebody else's.
    private func raise(_ g: inout GoneWorktree, _ shelf: WorktreeShelf) throws {
        guard let git else { throw FinishedError.notOpened }
        let url = URL(filePath: g.path), repository = URL(filePath: g.repository)
        guard SafetyGuard.isInside(url, workspace.home), !url.pathComponents.contains(".."), WorktreeScanner.isAgentMade(url) else { throw SafetyError.outsideAllowedArea }
        guard FileManager.default.fileExists(atPath: repository.path + "/.git") else { throw SafetyError.missing }
        // Git had only made the folder. This takes away nothing but an empty one.
        if g.state == .opening { rmdir(url.path) }
        if Self.isGone(url) {
            if g.state == .opening { _ = try? git.run(["worktree", "unlock", url.path], in: repository) }
            unregister(g)
            g.state = .opening
            try shelf.save(g)
            do { try reopen(g, at: url, of: repository, git) } catch {
                if Self.isGone(url) { g.state = .gone; try? shelf.save(g) }
                throw error
            }
        } else if g.state == .opening { try goOnOpening(url, of: repository, git) } else if g.state == .gone { throw SafetyError.placeTaken }
        // It is there again, also when one of its files cannot be put back. Those stay laid aside and can be asked for once more.
        (g.state, g.owesFiles) = (.back, true)
        try shelf.save(g)
        fetchModules(of: g, git)
        do { try shelf.putFiles(of: g) } catch { throw FinishedError.filesLeft }
        g.owesFiles = false
        try shelf.save(g)
    }
    /// Git was cut off while it wrote the files. The missing ones are written now, and nothing that is there is written over.
    private func goOnOpening(_ url: URL, of repository: URL, _ git: Git) throws {
        func real(_ path: String) -> String { SafetyGuard.canonical(URL(filePath: path)).path }
        guard let listed = try? git.linkedWorktrees(of: repository).first(where: { real($0.path) == real(url.path) }) else { throw SafetyError.placeTaken }
        guard listed.locked, let own = try? git.run(["rev-parse", "--absolute-git-dir"], in: url).trimmingCharacters(in: .newlines) else { return }
        // Git holds it by this word until it has finished. Any other word is somebody's own.
        guard let word = try? String(contentsOfFile: own + "/locked", encoding: .utf8), word.hasPrefix("initializing") else { return }
        // The git we had started may have outlived us.
        guard let since = try? FileManager.default.attributesOfItem(atPath: own + "/locked")[.modificationDate] as? Date, Date.now.timeIntervalSince(since) > 900 else { throw SafetyError.inUse }
        unlink(own + "/index.lock")
        do {
            try git.run(["worktree", "unlock", url.path], in: repository)
            try git.run(["reset", "-q"], in: url, timeout: 900)
        } catch { throw FinishedError.notOpened }
        _ = try? git.run(["checkout-index", "-a", "-q"], in: url, timeout: 900)
    }
    /// Git fills a submodule only while its folder is empty, so it goes before the files that were kept from there.
    private func fetchModules(of g: GoneWorktree, _ git: Git) {
        let url = URL(filePath: g.path), kept = g.files.map(\.path) + g.same, filled = Set(g.modules ?? [])
        guard !filled.isEmpty || kept.contains(where: { $0.contains("/") }), let list = try? git.run(["ls-files", "-s", "-z"], in: url) else { return }
        for line in list.split(separator: "\0") where line.hasPrefix("160000 ") {
            guard let path = line.split(separator: "\t", maxSplits: 1).last.map(String.init), filled.contains(path) || kept.contains(where: { $0.hasPrefix(path + "/") }) else { continue }
            _ = try? git.run(["submodule", "--quiet", "update", "--init", "--recursive", "--", path], in: url, timeout: 300)
        }
    }
    private func reopen(_ g: GoneWorktree, at url: URL, of repository: URL, _ git: Git) throws {
        func has(_ what: String) -> Bool { (try? git.run(["rev-parse", "-q", "--verify", what], in: repository)) != nil }
        func add(_ words: [String]) throws { try git.run(["worktree", "add", "-q"] + words, in: repository, timeout: 900) }
        if !has(g.head + "^{commit}"), let n = g.pull {
            // The branch was deleted and git has tidied up. GitHub keeps the commits of every pull request.
            for remote in ((try? git.run(["remote"], in: repository)) ?? "").split(separator: "\n") where !has(g.head + "^{commit}") {
                _ = try? git.run(["fetch", "-q", "--no-tags", String(remote), "refs/pull/\(n)/head"], in: repository, timeout: 300)
            }
        }
        do {
            if let b = g.branch {
                if has("refs/heads/" + b) {
                    // It may be open somewhere else by now. Then the commit alone is opened.
                    do { try add([url.path, b]) } catch { try add(["--detach", url.path, g.head]) }
                } else { try add(["-b", b, url.path, g.head]) }
            } else { try add(["--detach", url.path, g.head]) }
        } catch { throw FinishedError.notOpened }
    }
}

extension SafetyGuard {
    /// A linked worktree in the home folder, in a place where agents make theirs. Those a person has made are not touched, finished or not.
    func check(finished w: FinishedWork) throws {
        try check(CleanItem(url: w.url, kind: .worktree(repository: URL(filePath: w.repository)), name: w.name, group: "", size: 0, verdict: .safe))
        guard WorktreeScanner.isAgentMade(Self.canonical(w.url)) else { throw SafetyError.protectedPlace }
    }
}
