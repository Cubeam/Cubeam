import Foundation
import Testing
@testable import ChinniCore

/// What one yes may erase for good. Everything here lies in a temporary folder with a Trash of its own.
@Suite struct AtOnceTests {
    /// What an app has in its folder for caches.
    private func cache(_ s: Sandbox, _ extra: String? = nil, _ text: String = "x") async throws -> CleanItem {
        try s.file("Library/Caches/net.sinov.app/Cache_Data/data_1", bytes: 2_000_000)
        try s.file("Library/Caches/net.sinov.app/pictures/0a1b2c3d.jpg", bytes: 500_000)
        if let extra {
            try s.file("Library/Caches/net.sinov.app/\(extra)")
            try Data(text.utf8).write(to: s.workspace.home.appending(path: "Library/Caches/net.sinov.app/\(extra)"))
        }
        // Tests run side by side in one process, and another may start a program just while these files are written. Until that program begins, it holds
        // whatever this process had open (seen on a busy Mac: for some milliseconds), and a cache somebody writes to is rightly not called safe.
        let folder = s.workspace.home.appending(path: "Library/Caches/net.sinov.app")
        for _ in 0..<100 where OpenFiles.now().workOn(folder) { try await Task.sleep(for: .milliseconds(50)) }
        return try #require(try await JunkScanner(s.workspace, runningApps: []).scan { _ in }.first { $0.url.lastPathComponent == "net.sinov.app" })
    }

    @Test func aCacheGoesAtOnce() async throws {
        let s = try Sandbox(), item = try await cache(s), r = try await s.remover().moveToTrash(item)
        #expect(item.comesBack && s.exists(r.trashed))
        #expect(try s.remover().eraseAtOnce(r))
        #expect(!s.exists(r.trashed) && !s.exists(item.url))
    }

    /// Such a folder is not ticked. Whoever ticks it, or has an older list that calls it a cache, gets it to the Trash only, whole, and back from there.
    @Test(arguments: ["Cookies", "Browser/Cookies-journal", "Default/Login Data", "Default/Local State", "Default/Local Storage/leveldb/000003.log", "IndexedDB/https_x_0.indexeddb.leveldb/000003.log", "Cookies.binarycookies", "login.keychain-db", "credentials.json",
                      ".env", "Hisobot 2026.docx", "Smeta.xlsx", "Logo.psd", "repo/.git/HEAD", "Autosave/Kitob", "Drafts backup/bir"])
    func signInsAndDocumentsStayInTheTrash(_ extra: String) async throws {
        let s = try Sandbox(), item = try await cache(s, extra), r = try await s.remover().moveToTrash(item)
        #expect(item.verdict == .review && !item.preselected && !item.comesBack)
        let older = CleanItem(url: item.url, kind: .junk, name: item.name, group: item.group, size: item.size, verdict: .safe, preselected: true)
        #expect(try older.comesBack && !s.remover().eraseAtOnce(r) && !s.remover().eraseAtOnce(Removed(item: older, trashed: r.trashed)))
        #expect(s.exists(r.trashed?.appending(path: extra)))
        try s.remover().putBack(r)
        #expect(s.exists(item.url.appending(path: extra)))
    }
    @Test func aPrivateKeyStaysInTheTrash() async throws {
        let s = try Sandbox(), item = try await cache(s, "server.pem", "-----BEGIN PRIVATE KEY-----\nx"), r = try await s.remover().moveToTrash(item)
        #expect(try !s.remover().eraseAtOnce(r))
        #expect(s.exists(r.trashed))
    }

    /// Whatever a list may call it by mistake: the place it was taken from decides.
    @Test(arguments: ["Documents/kitob", "Library/Logs/net.sinov.app", "Library/Application Support/net.sinov.app", "Library/Cookies", "Library/Developer/Xcode/Archives/a", ".claude/todos", ".claude/logs", "Library/Application Support/Cursor/logs", "Library/Application Support/Cursor/User", "tmp/claude-501/x/y"])
    func aWrongNameHelpsNobody(_ path: String) throws {
        let s = try Sandbox(), from = s.workspace.home.appending(path: path)
        let trashed = try s.file("\(UUID().uuidString)-x/data", bytes: 100, in: s.workspace.trashOverride!).deletingLastPathComponent()
        for kind in [CleanItem.Kind.junk, .developer, .pieces(Pieces(.cache, id: "/agents/cache/Cursor", [.init(path: from.path, size: 100)]))] {
            let item = CleanItem(url: from, kind: kind, name: "x", group: JunkScanner.appCaches, size: 100, verdict: .safe)
            #expect(try !s.remover().eraseAtOnce(Removed(item: item, trashed: trashed)), "\(kind)")
            #expect(s.exists(trashed))
        }
    }

    /// Every other kind waits in the Trash, however sure its list is, and so does a cache somebody had to tick.
    @Test func onlyCachesAreMeant() throws {
        let s = try Sandbox(), w = s.workspace.home, at = w.appending(path: "Library/Caches/net.sinov.app")
        let trace = Trace(bundleID: "net.sinov.app", sort: .files, isGone: true, team: nil, ids: [], packages: [], parts: [.init(path: at.path, size: 1)])
        let kinds: [CleanItem.Kind] = [.largeFile, .application(bundleID: "net.sinov.app"), .trace(trace), .worktree(repository: w), .buildCache(worktree: w), .simulator(id: "x"), .agent, .tool(.dockerBuildCache)]
            + [Pieces.Sort.chats, .helpers, .scratch, .ollama, .machine].map { .pieces(Pieces($0, id: "x", [.init(path: at.path, size: 1)])) }
        let trashed = try s.file("\(UUID().uuidString)-x/data", in: s.workspace.trashOverride!).deletingLastPathComponent()
        func item(_ kind: CleanItem.Kind, _ verdict: Verdict = .safe, _ group: Phrase = JunkScanner.appCaches) -> CleanItem { CleanItem(url: at, kind: kind, name: "x", group: group, size: 1, verdict: verdict) }
        for i in kinds.map({ item($0) }) + [item(.junk, .review), item(.junk, .safe, JunkScanner.logs)] {
            #expect(!i.comesBack, "\(i.kind)")
            #expect(try !s.remover().eraseAtOnce(Removed(item: i, trashed: trashed)), "\(i.kind)")
        }
        #expect(s.exists(trashed))
    }

    /// What a tool fetches again goes, what it cannot does not.
    @Test func aToolsOwnFolders() async throws {
        let s = try Sandbox()
        try s.file(".npm/_cacache/content-v2/sha512/00/aa", bytes: 1_500_000)
        try s.file("Library/Developer/Xcode/Archives/2026-01-01/App.xcarchive/App", bytes: 1_500_000)
        let all = try await DeveloperScanner(s.workspace, runningApps: []).scan { _ in }
        let npm = try #require(all.first { $0.name == "npm" }), archive = try #require(all.first { $0.url.path.contains("Archives") })
        let a = try await s.remover().moveToTrash(npm), b = try await s.remover().moveToTrash(archive)
        #expect(try s.remover().eraseAtOnce(a))
        #expect(try !s.remover().eraseAtOnce(b))
        #expect(!s.exists(a.trashed) && s.exists(b.trashed))
    }
}
