import Foundation
import Testing
@testable import CubeamCore

/// A pretend Mac in a temporary folder. Nothing here reaches the real home or Trash.
final class Sandbox {
    let root: URL
    let workspace: Workspace
    let git = Git.locate()!
    let fm = FileManager.default

    init() throws {
        root = fm.temporaryDirectory.appending(path: "cubeam-\(UUID().uuidString)").resolvingSymlinksInPath()
        try fm.createDirectory(at: root.appending(path: "home"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appending(path: "Applications"), withIntermediateDirectories: true)
        workspace = .sandbox(root)
    }
    deinit { try? fm.removeItem(at: root) }

    @discardableResult
    func file(_ path: String, bytes: Int = 10, in base: URL? = nil) throws -> URL {
        let url = (base ?? workspace.home).appending(path: path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 7, count: bytes).write(to: url)
        return url
    }
    func exists(_ url: URL?) -> Bool { url.map { fm.fileExists(atPath: $0.path) } ?? false }
    func remover(running: Set<String> = []) -> Remover { Remover(workspace, git: git, runningApps: { running }) }

    /// A made-up launch file in the pretend home folder. macOS never hears of it.
    @discardableResult
    func launch(_ label: String, _ what: [String: Any]) throws -> URL {
        let url = workspace.library.appending(path: "LaunchAgents/\(label).plist")
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: what.merging(["Label": label]) { a, _ in a }, format: .xml, options: 0).write(to: url)
        return url
    }

    /// A repository with a pushed main branch.
    func repository() throws -> URL {
        let server = root.appending(path: "server.git"), repo = workspace.home.appending(path: "Projects/repo")
        try fm.createDirectory(at: server, withIntermediateDirectories: true)
        try fm.createDirectory(at: repo, withIntermediateDirectories: true)
        try git.run(["init", "--bare", "-q"], in: server)
        try git.run(["init", "-q", "-b", "main"], in: repo)
        try git.run(["config", "user.email", "t@example.com"], in: repo)
        try git.run(["config", "user.name", "T"], in: repo)
        try file(".gitignore", in: repo)
        try "node_modules\n.env\nsecrets/\n.claude/\n".write(to: repo.appending(path: ".gitignore"), atomically: true, encoding: .utf8)
        try file("a.txt", in: repo)
        try git.run(["add", "."], in: repo)
        try git.run(["commit", "-qm", "one"], in: repo)
        try git.run(["remote", "add", "origin", server.path], in: repo)
        try git.run(["push", "-q", "origin", "main"], in: repo)
        try git.run(["fetch", "-q", "origin"], in: repo)
        return repo
    }
    func worktree(_ name: String, in repo: URL, detached: Bool = false) throws -> URL {
        let url = repo.appending(path: ".claude/worktrees/\(name)")
        try git.run(["worktree", "add", "-q"] + (detached ? ["--detach"] : ["-b", name]) + [url.path], in: repo)
        return url
    }
    func commit(in url: URL) throws {
        try file("new-\(UUID().uuidString).txt", in: url)
        try git.run(["add", "."], in: url)
        try git.run(["commit", "-qm", "two"], in: url)
    }
    /// One whose work has come to its end: committed, merged and on the server.
    func merged(_ name: String, in repo: URL) throws -> URL {
        let url = try worktree(name, in: repo)
        try commit(in: url)
        try git.run(["merge", "-q", "--no-ff", "--no-edit", name], in: repo)
        try git.run(["push", "-q", "origin", "main"], in: repo)
        return url
    }
    func scanWorktrees(known: [Pull] = []) async throws -> [String: CleanItem] {
        let repo = workspace.home.appending(path: "Projects/repo").path
        let items = try await WorktreeScanner(workspace, git: git).scan(known: [repo: known]) { _ in }
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0) })
    }
    func age(_ url: URL, days: Double) throws {
        let link = try String(contentsOf: url.appending(path: ".git"), encoding: .utf8)
        let folder = URL(filePath: link.dropFirst(8).trimmingCharacters(in: .whitespacesAndNewlines))
        let inside = (fm.subpaths(atPath: url.path) ?? []).map { url.path + "/" + $0 }
        for path in inside + [url.path] + ["HEAD", "index", "logs/HEAD"].map({ folder.appending(path: $0).path }) {
            try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -days * 86_400)], ofItemAtPath: path)
        }
    }
}

@Suite struct WorktreeTests {
    @Test func judgesEveryState() async throws {
        let s = try Sandbox(), repo = try s.repository()
        let clean = try s.merged("clean", in: repo); try s.file("node_modules/x.js", in: clean); try s.age(clean, days: 10)
        _ = try s.merged("fresh", in: repo)
        let dirty = try s.worktree("dirty", in: repo); try s.file("note.txt", in: dirty)
        let unpushed = try s.worktree("unpushed", in: repo); try s.commit(in: unpushed)
        let lost = try s.worktree("lost", in: repo, detached: true); try s.commit(in: lost)
        let env = try s.worktree("env", in: repo); try s.file(".env", in: env)
        let secrets = try s.worktree("secrets", in: repo); try s.file("secrets/key.pem", in: secrets)
        let locked = try s.worktree("locked", in: repo); try s.git.run(["worktree", "lock", locked.path], in: repo)
        let nested = try s.worktree("nested", in: repo); try s.file("node_modules/dep/.git/HEAD", in: nested)

        let r = try await s.scanWorktrees()
        #expect(r.count == 9)
        #expect(r["clean"]?.verdict == .safe && r["clean"]?.preselected == true)
        #expect(r["fresh"]?.verdict == .safe && r["fresh"]?.preselected == false)
        for name in ["dirty", "unpushed", "env", "secrets", "nested"] {
            #expect(r[name]?.verdict == .review && r[name]?.preselected == false, "\(name)")
        }
        for name in ["lost", "locked"] { #expect(r[name]?.verdict == .blocked, "\(name)") }
    }

    /// macOS would go on starting a script that is not there any more, every minute perhaps.
    @Test func whatMacOSStartsStays() async throws {
        let s = try Sandbox(), repo = try s.repository(), site = try s.merged("sayt", in: repo), old = try s.merged("sayt-eski", in: repo)
        try s.age(site, days: 10); try s.age(old, days: 10)
        try s.launch("uz.namuna.sayt", ["ProgramArguments": ["/bin/bash", "-c", "cd ~/Projects/repo/.claude/worktrees/sayt && ./run.sh"]])
        var r = try await s.scanWorktrees()
        #expect(r["sayt"]?.verdict == .blocked && r["sayt"]?.note == "macOS tomonidan işlatiladi: \("uz.namuna.sayt")")
        // Another whose name only begins the same.
        #expect(r["sayt-eski"]?.verdict == .safe && r["sayt-eski"]?.preselected == true)
        // It was set up after the list was made.
        let listed = try #require(r["sayt-eski"])
        try s.launch("uz.namuna.eski", ["ProgramArguments": ["/usr/bin/true"], "WorkingDirectory": old.path])
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(listed) }
        #expect(s.exists(old))
        r = try await s.scanWorktrees()
        #expect(r["sayt-eski"]?.verdict == .blocked)
    }

    /// Finished is what was merged or sent as a pull request, and no number of quiet days makes up for it.
    @Test func onlyOnTheServerIsNotFinished() async throws {
        let s = try Sandbox(), repo = try s.repository(), names = ["yuborilgan", "qoralama", "yopilgan", "ochiq", "siqilgan", "davomi"]
        var heads: [String: String] = [:]
        for n in names {
            let w = try s.worktree(n, in: repo)
            try s.commit(in: w)
            heads[n] = try s.git.run(["rev-parse", "HEAD"], in: w).trimmingCharacters(in: .newlines)
            if n == "davomi" { try s.commit(in: w) }
            try s.git.run(["push", "-q", "origin", n], in: w); try s.age(w, days: 60)
        }
        try s.age(s.worktree("tegilmagan", in: repo), days: 60)
        func pull(_ n: String, _ state: Pull.State) -> Pull { Pull(number: 1 + names.firstIndex(of: n)!, state: state, head: heads[n]!, branch: n) }
        let known = [pull("qoralama", .draft), pull("yopilgan", .closed), pull("ochiq", .open), pull("siqilgan", .merged), pull("davomi", .merged)]
        let r = try await s.scanWorktrees(known: known)
        #expect(r.count == 7)
        for n in ["yuborilgan", "tegilmagan", "qoralama", "yopilgan", "davomi"] {
            let row = try #require(r[n])
            #expect(row.verdict == .review && !row.preselected && !QuickClean.fits(row) && Reason.of(row) == nil, "\(n)")
            #expect(row.note == (["qoralama", "yopilgan"].contains(n) ? WorktreeScanner.goesOn : WorktreeScanner.noPull), "\(n)")
        }
        for n in ["ochiq", "siqilgan"] { #expect(r[n]?.verdict == .safe && r[n]?.preselected == true, "\(n)") }
        // Without a word from GitHub nothing is guessed.
        #expect(try await s.scanWorktrees().values.allSatisfy { $0.verdict == .review && !$0.preselected })
        // The person may still tick it: nothing would be lost, and it comes back as it was.
        let removed = try await s.remover().moveToTrash(r["yuborilgan"]!)
        #expect(!s.exists(r["yuborilgan"]!.url))
        try s.remover().putBack(removed)
        #expect(try s.git.run(["status", "--porcelain", "--branch"], in: r["yuborilgan"]!.url).contains("## yuborilgan"))
    }

    /// Its work goes on and cannot do without them, however long it has been quiet: a site may be served from there by a program that sits elsewhere.
    @Test func whatUnfinishedWorkNeedsIsNeverTicked() async throws {
        let s = try Sandbox(), repo = try s.repository()
        try "vendor/\nnode_modules/\n.claude/\n".write(to: repo.appending(path: ".gitignore"), atomically: true, encoding: .utf8)
        try s.file("composer.json", in: repo)
        try s.git.run(["add", "."], in: repo); try s.git.run(["commit", "-qm", "g"], in: repo); try s.git.run(["push", "-q", "origin", "main"], in: repo)
        let w = try s.worktree("be8", in: repo); try s.commit(in: w)
        for folder in ["vendor", "node_modules"] { try s.file(folder + "/a.bin", bytes: 12_000_000, in: w) }
        try s.age(w, days: 18)
        let r = try await s.scanWorktrees()
        #expect(Set(r.keys) == ["be8", "vendor", "node_modules"] && r["be8"]?.verdict == .review)
        for name in ["vendor", "node_modules"] {
            let row = try #require(r[name])
            #expect(row.verdict == .review && !row.preselected && !QuickClean.fits(row) && !row.comesBack, "\(name)")
            #expect(row.fullName == "be8/" + name && row.note.text.contains(repo.lastPathComponent), "\(row.note.text)")
        }
    }

    /// Nothing at the top changes when somebody works deep inside or a site writes its log there.
    @Test func useDeepInsideCounts() async throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.merged("sayt", in: repo)
        let log = try s.file("storage/logs/laravel.log", in: w)
        try "storage/\n".write(to: repo.appending(path: ".git/info/exclude"), atomically: true, encoding: .utf8)
        try s.age(w, days: 10)
        #expect(try await s.scanWorktrees()["sayt"]?.preselected == true)
        try s.fm.setAttributes([.modificationDate: Date.now], ofItemAtPath: log.path)
        let row = try #require(try await s.scanWorktrees()["sayt"])
        #expect(row.verdict == .safe && !row.preselected && abs(row.lastUsed!.timeIntervalSinceNow) < 60)
    }

    /// `git status` says nothing about a file it was told to leave alone, nor about what a filter takes out of one.
    @Test func whatGitKeepsSilentAboutIsNotSafe() async throws {
        let s = try Sandbox(), repo = try s.repository(), marks = ["skip-worktree", "assume-unchanged"]
        for mark in marks {
            let w = try s.merged(mark, in: repo)
            try s.git.run(["update-index", "--" + mark, "a.txt"], in: w); try s.age(w, days: 10)
        }
        let before = try await s.scanWorktrees()
        #expect(marks.allSatisfy { before[$0]?.verdict == .safe && before[$0]?.preselected == true })
        for mark in marks {
            let w = try #require(before[mark]).url
            try "faqat şu yerda".write(to: w.appending(path: "a.txt"), atomically: true, encoding: .utf8); try s.age(w, days: 10)
            // A list from before the change does not take it away either.
            await #expect(throws: SafetyError.self, "\(mark)") { try await s.remover().moveToTrash(before[mark]!) }
            #expect(s.exists(w.appending(path: "a.txt")))
        }
        try s.git.run(["config", "filter.kalit.clean", "sed s/=.*/=/"], in: repo)
        try "*.sozlama filter=kalit\n".write(to: repo.appending(path: ".gitattributes"), atomically: true, encoding: .utf8)
        try "kalit=\n".write(to: repo.appending(path: "ilova.sozlama"), atomically: true, encoding: .utf8)
        try s.git.run(["add", "."], in: repo); try s.git.run(["commit", "-qm", "filter"], in: repo); try s.git.run(["push", "-q", "origin", "main"], in: repo)
        let f = try s.worktree("filter", in: repo)
        try "kalit=12345\n".write(to: f.appending(path: "ilova.sozlama"), atomically: true, encoding: .utf8)
        try s.git.run(["add", "."], in: f); try s.age(f, days: 10)
        #expect(try s.git.run(["status", "--porcelain"], in: f).isEmpty)
        let after = try await s.scanWorktrees()
        for n in marks + ["filter"] { #expect(after[n]?.verdict == .review && after[n]?.preselected == false, "\(n)") }
    }

    @Test func ignoredFileCopiedFromMainFolderIsFine() async throws {
        let s = try Sandbox(), repo = try s.repository()
        try s.file(".env", in: repo)
        let w = try s.merged("copy", in: repo); try s.file(".env", in: w)
        #expect(try await s.scanWorktrees()["copy"]?.verdict == .safe)
    }

    @Test func unityCacheIsRebuildableButPlainLibraryIsNot() async throws {
        let s = try Sandbox(), repo = try s.repository()
        try "Library/\n.claude/\n".write(to: repo.appending(path: ".gitignore"), atomically: true, encoding: .utf8)
        try s.file("game/ProjectSettings/ProjectVersion.txt", in: repo)
        try s.git.run(["add", "."], in: repo); try s.git.run(["commit", "-qm", "unity"], in: repo); try s.git.run(["push", "-q", "origin", "main"], in: repo)
        try s.file("game/Library/cache.bin", in: s.merged("unity", in: repo))
        try s.file("other/Library/only-here.bin", in: s.worktree("plain", in: repo))
        let r = try await s.scanWorktrees()
        #expect(r["unity"]?.verdict == .safe)
        #expect(r["plain"]?.verdict == .review)
    }

    @Test func offersOnlyCachesOfWorktreesThatStay() async throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.worktree("dirty", in: repo)
        try s.file("note.txt", in: w)
        try s.file("node_modules/big.bin", bytes: 12_000_000, in: w)
        try s.file("secrets/big.bin", bytes: 12_000_000, in: w)
        let r = try await s.scanWorktrees()
        #expect(Set(r.keys) == ["dirty", "node_modules"])
        #expect(r["dirty"]?.verdict == .review)
        let cache = try #require(r["node_modules"])
        #expect(cache.parentID == w.path && cache.verdict == .review)
        _ = try await s.remover().moveToTrash(cache)
        #expect(!s.exists(cache.url) && s.exists(w.appending(path: "note.txt")) && s.exists(w.appending(path: "secrets/big.bin")))
    }

    @Test func outputFolderNeedsItsBuildFile() async throws {
        let s = try Sandbox(), repo = try s.repository()
        try "out/\nbuild/\n.claude/\n".write(to: repo.appending(path: ".gitignore"), atomically: true, encoding: .utf8)
        try s.file("app/build.gradle", in: repo)
        try s.git.run(["add", "."], in: repo); try s.git.run(["commit", "-qm", "g"], in: repo); try s.git.run(["push", "-q", "origin", "main"], in: repo)
        let w = try s.worktree("work", in: repo)
        try s.file("app/build/a.bin", bytes: 12_000_000, in: w)
        try s.file("tts/out/voice.wav", bytes: 12_000_000, in: w)
        let r = try await s.scanWorktrees()
        #expect(Set(r.keys) == ["work", "app/build"])
        #expect(r["work"]?.verdict == .review)
        let fake = CleanItem(url: w.appending(path: "tts/out"), kind: .buildCache(worktree: w), name: "", group: "", size: 1, verdict: .safe)
        await #expect(throws: SafetyError.protectedPlace) { try await s.remover().moveToTrash(fake) }
    }

    @Test func trackedCacheFolderIsRefused() async throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.worktree("tracked", in: repo)
        try s.file("node_modules/patched.js", in: w)
        try s.git.run(["add", "-f", "node_modules"], in: w)
        let fake = CleanItem(url: w.appending(path: "node_modules"), kind: .buildCache(worktree: w), name: "", group: "", size: 1, verdict: .safe)
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(fake) }
        #expect(s.exists(fake.url))
    }

    @Test func processInsideBlocksIt() async throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.worktree("busy", in: repo)
        let sitter = Sitter(in: w)
        try sitter.sit(); defer { sitter.leave() }
        #expect(try await s.scanWorktrees()["busy"]?.verdict == .blocked)
    }

    @Test func removesSafeOneAndKeepsRepositoryHealthy() async throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.merged("clean", in: repo)
        let item = try #require(try await s.scanWorktrees()["clean"])
        let removed = try await s.remover().moveToTrash(item)
        #expect(!s.exists(w) && s.exists(removed.trashed) && s.exists(repo.appending(path: "a.txt")))
        try s.remover().erase(removed)
        #expect(!s.exists(removed.trashed))
        #expect(try s.git.linkedWorktrees(of: repo).isEmpty)
        #expect(try s.git.run(["branch", "--list", "clean"], in: repo).contains("clean"))
    }

    @Test func workAddedAfterScanStopsRemoval() async throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.merged("clean", in: repo)
        let item = try #require(try await s.scanWorktrees()["clean"])
        try s.file("fresh-work.txt", in: w)
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(item) }
        #expect(s.exists(w.appending(path: "fresh-work.txt")))
    }

    @Test func mainRepositoryIsNeverRemoved() async throws {
        let s = try Sandbox(), repo = try s.repository()
        let fake = CleanItem(url: repo, kind: .worktree(repository: repo), name: "repo", group: "", size: 1, verdict: .safe)
        await #expect(throws: SafetyError.notAWorktree) { try await s.remover().moveToTrash(fake) }
        #expect(s.exists(repo))
    }
}

@Suite struct FileTests {
    @Test func junkSkipsAppleAndFlagsOpenApps() async throws {
        let s = try Sandbox()
        for n in ["com.a.app", "com.apple.Safari", "com.open.app"] { try s.file("Library/Caches/\(n)/d", bytes: 2_000_000) }
        try s.file("Library/Caches/tiny/d")
        let items = try await JunkScanner(s.workspace, runningApps: ["com.open.app"]).scan { _ in }
        #expect(Set(items.map(\.url.lastPathComponent)) == ["com.a.app", "com.open.app"])
        #expect(items.first { $0.url.lastPathComponent == "com.open.app" }?.preselected == false)
        let removed = try await s.remover().moveToTrash(try #require(items.first { $0.url.lastPathComponent == "com.a.app" }))
        #expect(s.exists(removed.trashed) && s.exists(s.workspace.library.appending(path: "Caches/com.apple.Safari/d")))
    }

    /// Some programs keep a sign-in or an unsaved document in the folder for caches. It is listed with the reason, and nobody ticks it for the person.
    @Test func whatIsNoCacheAmongTheCachesIsNotTicked() async throws {
        let s = try Sandbox(), caches = "Library/Caches/"
        for n in ["com.engine.app", "com.editor.app", "com.writer.app", "com.plain.app", "com.late.app"] { try s.file(caches + n + "/Cache/a.bin", bytes: 1_200_000) }
        try s.file("Library/Logs/com.plain.app/1.log", bytes: 1_200_000)
        // The name of an app that is installed here says whose the folder is, and nothing against it.
        try s.file(caches + "com.plain.app/org.sparkle-project.Sparkle/Installation/a", bytes: 10); try s.file(caches + "com.plain.app/Cache.db", bytes: 10)
        try s.file(caches + "com.engine.app/EBWebView/Default/Cookies"); try s.file(caches + "com.editor.app/Autosave/film.bin"); try s.file(caches + "com.writer.app/Mening kitobim.docx")
        let items = try await JunkScanner(s.workspace, runningApps: []).scan { _ in }, by = Dictionary(grouping: items, by: \.url.lastPathComponent)
        #expect(items.count == 6 && by["com.plain.app"]?.count == 2)
        for i in by["com.plain.app"]! + by["com.late.app"]! { #expect(i.verdict == .safe && i.preselected, "\(i.url.path)") }
        #expect(by["com.engine.app"]?.first?.note == "Içida hisobga kiriş maʼlumoti bor")
        for n in ["com.engine.app", "com.editor.app", "com.writer.app"] {
            let i = try #require(by[n]?.first)
            #expect(i.verdict == .review && !i.preselected && Reason.of(i) == nil && !QuickClean.fits(i), "\(n)")
        }
        // It came in after the list was made.
        let late = try #require(by["com.late.app"]?.first), letter = try s.file(caches + "com.late.app/Unsaved/xat.txt")
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(late) }
        #expect(s.exists(letter))
        // Somebody who read the reason and ticked it may.
        _ = try await s.remover().moveToTrash(try #require(by["com.engine.app"]?.first))
        #expect(!s.exists(s.workspace.home.appending(path: caches + "com.engine.app")))
    }

    @Test func cachesCarryTheNameOfTheirApp() {
        let names = AppNames(installed: ["uz.sinov.eskiz": "Eskiz", "com.foo.app": "Foo"])
        for (folder, name) in ["uz.sinov.eskiz": "Eskiz", "com.foo.app.updater": "Foo: updater", "com.tinyspeck.slackmacgap": "Slack", "com.tinyspeck.slackmacgap.ShipIt": "Slack",
                               "com.figma.Desktop": "Figma", "com.spotify.client": "Spotify", "org.mozilla.firefox": "Firefox", "com.google.Chrome": "Google Chrome"] {
            #expect(names.name(for: folder) == name)
        }
        // These already say it themselves.
        for folder in ["Google", "OldApp", "data.v2", "Adobe Premiere 24.1"] { #expect(names.name(for: folder) == nil) }
    }

    @Test func developerSectionsNeedASign() throws {
        let s = try Sandbox()
        try s.file("Documents/hisobot.docx")
        try s.file("Library/Caches/com.spotify.client/d")
        #expect(!DeveloperScanner.isUsed(in: s.workspace))
        try s.file(".claude/settings.json")
        #expect(DeveloperScanner.isUsed(in: s.workspace))
    }

    @Test func largeFilesLeaveLibrariesAndHiddenFoldersAlone() async throws {
        let s = try Sandbox()
        let big = Int(LargeFileScanner.minimum) + 1
        try s.file("Movies/film.mov", bytes: big)
        for p in ["Library/x.bin", ".hidden/x.bin", "Pictures/P.photoslibrary/x.bin"] { try s.file(p, bytes: big) }
        let items = try await LargeFileScanner(s.workspace).scan { _ in }
        #expect(items.map(\.name) == ["film.mov"])
        #expect(items.allSatisfy { !$0.preselected })
    }

    @Test func guardRefusesEverythingOutsideItsArea() throws {
        let s = try Sandbox(), g = SafetyGuard(s.workspace)
        let outside = try s.file("outside.txt", in: s.root)
        let doc = try s.file("Documents/a.txt")
        try s.file("Library/Caches/x/y")
        try s.fm.createSymbolicLink(at: s.workspace.library.appending(path: "Caches/link"), withDestinationURL: s.workspace.home.appending(path: "Documents"))
        func item(_ u: URL, _ k: CleanItem.Kind) -> CleanItem { CleanItem(url: u, kind: k, name: "", group: "", size: 1, verdict: .safe) }
        let caches = s.workspace.library.appending(path: "Caches")
        for bad in [item(outside, .junk), item(doc, .junk), item(caches, .junk), item(s.workspace.home, .largeFile),
                    item(caches.appending(path: "link/a.txt"), .junk), item(caches.appending(path: "x/../../../Documents/a.txt"), .junk),
                    item(doc.deletingLastPathComponent(), .largeFile), item(caches.appending(path: "x/y"), .largeFile),
                    item(s.workspace.home, .junk)] {
            #expect(throws: SafetyError.self, "\(bad.url.path)") { try g.check(bad) }
        }
        #expect(throws: Never.self) { try g.check(item(doc, .largeFile)) }
    }

    @Test func eraseWorksOnlyInsideTrash() throws {
        let s = try Sandbox(), doc = try s.file("Documents/a.txt")
        let item = CleanItem(url: doc, kind: .largeFile, name: "", group: "", size: 1, verdict: .review)
        #expect(throws: SafetyError.outsideAllowedArea) { try s.remover().erase(Removed(item: item, trashed: doc)) }
        #expect(s.exists(doc))
    }
}

@Suite struct MeasureTests {
    @Test func agreesWithDu() throws {
        let s = try Sandbox()
        for i in 0..<40 { try s.file("t/d\(i % 7)/e\(i % 3)/f\(i)", bytes: i * 3001 + 1) }
        try s.fm.linkItem(at: s.workspace.home.appending(path: "t/d1/e1/f1"), to: s.workspace.home.appending(path: "t/hard"))
        try s.file("t/dep/.git/HEAD", bytes: 1)
        let t = s.workspace.home.appending(path: "t"), p = Process(), out = Pipe()
        p.executableURL = URL(filePath: "/usr/bin/du"); p.arguments = ["-sk", t.path]; p.standardOutput = out
        try p.run(); p.waitUntilExit()
        let du = Int64(String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(separator: "\t")[0])! * 1024
        let m = try TreeWalker.measure(t)
        #expect(m.size == du)
        #expect(m.nestedRepositories == [t.appending(path: "dep").path])
        #expect(abs(m.newest.timeIntervalSinceNow) < 60)
    }

    /// macOS answers "0 bytes of its own" for files it has compressed, although their space comes back.
    @Test func compressedFilesCount() throws {
        let s = try Sandbox(), from = s.workspace.home.appending(path: "plain"), to = s.workspace.home.appending(path: "pressed")
        try s.fm.createDirectory(at: from, withIntermediateDirectories: true)
        try Data((0..<400_000).map { "\($0 % 977) " }.joined().utf8).write(to: from.appending(path: "a.txt"))
        let p = try Process.run(URL(filePath: "/usr/bin/ditto"), arguments: ["--hfsCompression", "--noclone", from.path, to.path])
        p.waitUntilExit()
        var st = stat()
        #expect(lstat(to.appending(path: "a.txt").path, &st) == 0 && st.st_flags & UInt32(UF_COMPRESSED) != 0 && st.st_blocks > 0)
        #expect(try TreeWalker.measure(to).size == Int64(st.st_blocks) * 512)
        #expect(try TreeWalker.measure(to.appending(path: "a.txt")).size == Int64(st.st_blocks) * 512)
    }

    @Test func clonesCountOnlyWhatTheirRemovalFrees() throws {
        let s = try Sandbox(), a = try s.file("a/original", bytes: 4_000_000)
        #expect(try TreeWalker.measure(a.deletingLastPathComponent()).size >= 4_000_000)
        let copy = s.workspace.home.appending(path: "b/copy")
        try s.fm.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
        #expect(clonefile(a.path, copy.path, 0) == 0)
        #expect(try TreeWalker.measure(copy.deletingLastPathComponent()).size < 100_000)
        #expect(try TreeWalker.measure(copy).size < 100_000)
    }
    /// Together they free what each of them alone does not. One more clone somewhere else, and nothing comes back.
    @Test func clonesThatGoTogetherCountOnce() throws {
        let s = try Sandbox(), a = try s.file("a/original", bytes: 4_000_000), alone = try s.file("c/other", bytes: 1_000_000)
        func clone(_ to: String) throws -> URL {
            let url = s.workspace.home.appending(path: to)
            try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            #expect(clonefile(a.path, url.path, 0) == 0)
            return url
        }
        let one = try clone("b/one"), two = try clone("b/two"), roots = [a.deletingLastPathComponent(), one.deletingLastPathComponent(), alone]
        let all = try TreeWalker.measure(together: roots)
        #expect(all[0] < 100_000 && (4_000_000..<4_100_000).contains(all[1]) && (1_000_000..<1_100_000).contains(all[2]))
        #expect(try TreeWalker.measure(together: [a, one, two]).reduce(0, +) == all[0] + all[1])
        _ = try clone("d/three")
        #expect(try TreeWalker.measure(together: roots).prefix(2).reduce(0, +) < 100_000)
    }
}
