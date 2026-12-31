import Foundation
import Testing
@testable import CubeamCore

/// What comes back out of the Trash when not all is as it was: git's record, two of one place, parts that are gone, and an erasing that was stopped.
@Suite struct ComesBackTests {
    private func junk(_ url: URL, _ size: Int64 = 1) -> CleanItem { CleanItem(url: url, kind: .junk, name: url.lastPathComponent, group: JunkScanner.appCaches, size: size, verdict: .safe) }
    private func text(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }

    // MARK: Git's record of a worktree

    /// In the Trash, its page closed, and remembered only by the list of the Trash, as after a new start.
    private func settled(_ s: Sandbox) async throws -> (repo: URL, place: URL, removed: Removed) {
        let repo = try s.repository(), w = try s.merged("clean", in: repo)
        let item = try #require(try await s.scanWorktrees()["clean"]), removed = try await s.remover().moveToTrash(item)
        s.remover().settle(removed)
        let file = TrashLedger.file(in: s.workspace, id: "sinov")
        TrashLedger.save([removed], to: file)
        return (repo, w, try #require(TrashLedger.load(file).first))
    }
    private func kept(_ s: Sandbox) -> [String] { (try? s.fm.contentsOfDirectory(atPath: GitRecords(in: s.workspace).folder.path)) ?? [] }
    private func head(_ s: Sandbox, _ w: URL) throws -> String { try s.git.run(["status", "--porcelain", "--branch"], in: w).trimmingCharacters(in: .newlines) }

    @Test func aWorktreeWorksAfterItsPageIsClosed() async throws {
        let s = try Sandbox(), (repo, w, removed) = try await settled(s)
        #expect(try s.git.linkedWorktrees(of: repo).isEmpty && kept(s).count == 1)
        #expect(try s.remover().putBack(removed) == .init())
        #expect(try head(s, w) == "## clean" && s.git.linkedWorktrees(of: repo).map(\.branch) == ["clean"])
        #expect(kept(s).isEmpty)
    }

    /// While it lies in the Trash nothing holds its branch or its place.
    @Test func theBranchAndThePlaceAreFree() async throws {
        let s = try Sandbox(), (repo, w, removed) = try await settled(s)
        try s.git.run(["worktree", "add", "-q", w.path, "clean"], in: repo)
        #expect(throws: SafetyError.placeTaken) { try s.remover().putBack(removed) }
        #expect(kept(s).count == 1)
        try s.git.run(["worktree", "remove", w.path], in: repo)
        try s.git.run(["branch", "-D", "clean"], in: repo)
        // The branch is gone, so the commit alone is opened, and nothing in it looks changed.
        #expect(try s.remover().putBack(removed) == .init())
        #expect(try head(s, w) == "## HEAD (no branch)")
    }

    /// Opened elsewhere, under the same name even: neither of the two is disturbed.
    @Test func theBranchIsOpenElsewhere() async throws {
        let s = try Sandbox(), (repo, w, removed) = try await settled(s), other = s.workspace.home.appending(path: "boshqa/clean")
        try s.git.run(["worktree", "add", "-q", other.path, "clean"], in: repo)
        #expect(try s.remover().putBack(removed) == .init())
        #expect(try head(s, w) == "## HEAD (no branch)" && head(s, other) == "## clean")
        #expect(try s.git.linkedWorktrees(of: repo).count == 2)
    }

    @Test func withoutTheRepositoryTheFilesComeBackAndItIsSaid() async throws {
        let s = try Sandbox(), (repo, w, removed) = try await settled(s)
        try s.fm.moveItem(at: repo.appending(path: ".git"), to: s.root.appending(path: "ketgan"))
        #expect(try s.remover().putBack(removed).hasNoGit)
        #expect(s.exists(w.appending(path: "a.txt")) && kept(s).isEmpty)
    }

    @Test func theRecordGoesWithTheTrash() async throws {
        let s = try Sandbox(), (_, w, removed) = try await settled(s)
        s.remover().tidyRecords()
        #expect(kept(s).count == 1)
        try s.remover().erase(removed)
        #expect(kept(s).isEmpty && !s.exists(w))
    }
    /// Emptied in Finder, or put back there.
    @Test func finderWasFirst() async throws {
        let s = try Sandbox(), (_, _, gone) = try await settled(s)
        try s.fm.removeItem(at: try #require(gone.trashed))
        s.remover().tidyRecords()
        #expect(kept(s).isEmpty)
        let t = try Sandbox(), (_, w, back) = try await settled(t)
        try t.fm.moveItem(at: try #require(back.trashed), to: w)
        t.remover().tidyRecords()
        #expect(try head(t, w) == "## clean" && kept(t).isEmpty)
    }

    // MARK: Two of one place

    @Test func theNewestComesBackAndTheOlderStays() async throws {
        let s = try Sandbox(), file = try s.file("Library/Caches/dastur/a.txt"), folder = file.deletingLastPathComponent()
        func clean(_ words: String) async throws -> Removed {
            try s.fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(words.utf8).write(to: file)
            let r = try await s.remover().moveToTrash(junk(folder))
            try await Task.sleep(for: .milliseconds(1100))
            return r
        }
        let old = try await clean("eski"), new = try await clean("yangi")
        // In whatever order they were written down.
        for list in [[old, new], [new, old]] {
            let both = TrashLedger.merged(list)
            #expect(both.count == 1)
            let came = try s.remover().putBack(both[0]), left = try #require(came.left)
            #expect(text(file) == "yangi" && came.lost.isEmpty)
            #expect(left.moves == old.moves && left.item.id == both[0].item.id && left.item.size > 0 && s.exists(old.trashed))
            // And later the older, into an empty place only.
            #expect(throws: SafetyError.placeTaken) { try s.remover().putBack(left) }
            try s.fm.moveItem(at: folder, to: try #require(new.trashed))
        }
        try s.remover().putBack(old)
        #expect(text(file) == "eski")
    }

    // MARK: Parts that are gone

    @Test func whatIsLeftComesBackAndTheRestIsNamed() async throws {
        let s = try Sandbox(), project = s.workspace.home.path + "/Projects/dokon"
        let first = try s.chat("11111111-1111-4111-8111-111111111111", in: project, days: 40), second = try s.chat("22222222-2222-4222-8222-222222222222", in: project, days: 50)
        let chats = try #require(try await s.scanAgents().first { $0.group == AgentScanner.chats }), removed = try await s.remover().moveToTrash(chats)
        let gone = try #require(removed.moves.first { $0.from.lastPathComponent == first.lastPathComponent })
        try s.fm.removeItem(at: gone.to)
        let came = try s.remover().putBack(removed)
        #expect(came.lost == [gone.from.path] && came.left == nil && s.exists(second) && !s.exists(first))
        #expect(throws: SafetyError.missing) { try s.remover().putBack(removed) }
    }

    /// The panel says it too, and keeps on its list what lies there still.
    @Test func thePanelNamesWhatIsLost() async throws {
        let s = try Sandbox(), project = s.workspace.home.path + "/Projects/dokon", q = QuickClean(s.workspace, id: "sinov", version: "1", git: s.git, runningApps: { [] })
        for (n, id) in ["11111111-1111-4111-8111-111111111111", "22222222-2222-4222-8222-222222222222"].enumerated() { try s.chat(id, in: project, days: 40 + Double(n)) }
        var chats = try #require(try await s.scanAgents().first { $0.group == AgentScanner.chats })
        chats.verdict = .safe
        q.leave([chats], at: .now)
        #expect(await q.clean([chats], EraseMeter([chats], at: 0)).failed == 0)
        try s.fm.removeItem(at: try #require(q.waiting.first?.moves.first).to)
        let end = q.putBack()
        #expect(end.count == 1 && end.failed == 0 && end.why.contains(".jsonl") && q.waiting.isEmpty)
    }

    // MARK: Stopped

    /// Thousands of small files, and a stop as soon as the first of them have gone.
    private func stopped(_ s: Sandbox, _ kind: (URL) -> CleanItem, _ erase: @escaping @Sendable (Removed, EraseMeter) throws -> Void) async throws -> (removed: Removed, meter: EraseMeter, error: (any Error)?) {
        let folder = s.workspace.home.appending(path: "Library/Caches/net.sinov.app")
        for d in 0..<100 {
            let sub = folder.appending(path: "Cache_Data/\(d)")
            try s.fm.createDirectory(at: sub, withIntermediateDirectories: true)
            for f in 0..<100 { try Data(count: 4096).write(to: sub.appending(path: "data_\(f)")) }
        }
        let removed = try await s.remover().moveToTrash(kind(folder)), meter = EraseMeter([removed], at: 0)
        meter.begin(removed.item)
        let watch = Thread { while meter.current == 0 { usleep(50) }; meter.stop() }
        watch.start()
        do { try erase(removed, meter); return (removed, meter, nil) } catch { return (removed, meter, error) }
    }
    private func files(_ url: URL) -> Int { FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)?.reduce(0) { n, _ in n + 1 } ?? 0 }

    @Test func aCacheIsLeftAtOnce() async throws {
        let s = try Sandbox(), remover = s.remover(), size: Int64 = 100 * 100 * 4096
        let (removed, _, error) = try await stopped(s, { junk($0, size) }) { _ = try remover.eraseAtOnce($0, $1) }
        let stop = try #require(error as? Remover.Stopped), trashed = try #require(removed.trashed)
        #expect(stop.erased > 0 && stop.erased + stop.left.item.size == size && files(trashed) > 100)
        // Half of a cache is of no use in its place, also after a new start. It can only be erased.
        let file = TrashLedger.file(in: s.workspace, id: "sinov")
        TrashLedger.save([stop.left], to: file)
        let left = try #require(TrashLedger.load(file).first)
        #expect(throws: SafetyError.halfErased) { try remover.putBack(left) }
        #expect(!s.exists(removed.item.url) && s.exists(trashed))
        try remover.erase(left)
        #expect(!s.exists(trashed))
    }

    /// Something the person had to tick is never left half erased, whoever asks for a stop.
    @Test func whatIsNoCacheIsFinished() async throws {
        let s = try Sandbox(), remover = s.remover()
        let (removed, meter, error) = try await stopped(s, { CleanItem(url: $0, kind: .junk, name: "", group: JunkScanner.appCaches, size: 100 * 100 * 4096, verdict: .review) }) { try remover.erase($0, $1, stops: true) }
        #expect(error == nil && meter.wasStopped && !s.exists(removed.trashed))
    }
}
