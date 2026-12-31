import Foundation
import Testing
@testable import CubeamCore

/// What the figures promise and what really goes, where two lists meet or some days have passed since the list was read.
@Suite struct SoundnessTests {
    private func item(_ path: String, _ kind: CleanItem.Kind, size: Int64 = 10) -> CleanItem {
        CleanItem(url: URL(filePath: path), kind: kind, name: "", group: "", size: size, verdict: .review)
    }

    @Test func aThingInTwoListsIsCountedOnce() throws {
        let cache = item("/h/Library/Caches/com.foo", .junk), left = item("/h/Library/Caches/com.foo", .trace(Trace("com.foo", ["/h/Library/Caches/com.foo"])))
        let app = item("/h/Applications/Foo.app", .application(bundleID: "com.foo")), big = item("/h/Applications/Foo.app", .largeFile)
        #expect(CleanItem.once([cache, big, app, left]) == [cache, big])
        // What an app left in many places loses only those that are named already, also when they lie inside something named.
        let many = item("/h/a", .trace(Trace("com.foo", ["/h/Library/Caches/com.foo/x", "/h/Library/Logs/Foo", "/h/Library/Caches/com.foo2"], size: 7)), size: 21)
        let rest = try #require(CleanItem.once([cache, many]).last)
        #expect(rest.places == ["/h/Library/Logs/Foo", "/h/Library/Caches/com.foo2"] && rest.size == 14 && rest.id == many.id)
        // The film goes with the worktree it lies in, whichever was named first. A name that only begins alike is another folder.
        let tree = item("/h/code/shop-wt", .worktree(repository: URL(filePath: "/h/code/shop"))), film = item("/h/code/shop-wt/a/film.mov", .largeFile), other = item("/h/code/shop-wt2/film.mov", .largeFile)
        #expect(CleanItem.once([film, other, tree]) == [other, tree])
        #expect(film.lies(in: ["/h/code/shop-wt"]) && !other.lies(in: ["/h/code/shop-wt"]) && !tree.lies(in: ["/h/code/shop-wt"]) && !film.lies(in: []))
        // What only Docker can delete has no place on the disk.
        let tools = [item("/tool/a", .tool(.dockerBuildCache)), item("/tool/a/b", .tool(.dockerBuildCache))]
        #expect(CleanItem.once(tools + tools) == tools)
    }

    @Test func anAppOpenedAfterTheLookKeepsItsCache() async throws {
        let s = try Sandbox()
        try s.file("Library/Caches/com.foo/d", bytes: 1_500_000)
        let cache = try #require(try await JunkScanner(s.workspace, runningApps: []).scan { _ in }.first)
        #expect(cache.preselected)
        await #expect(throws: SafetyError.appIsRunning) { try await s.remover(running: ["com.foo"]).moveToTrash(cache) }
        #expect(s.exists(cache.url))
        #expect(s.exists(try await s.remover(running: ["com.foobar"]).moveToTrash(cache).trashed))
    }

    /// A log moved while a service writes into it goes on growing in the Trash, and emptying the Trash frees nothing.
    @Test func aLogStillBeingWrittenStays() async throws {
        let s = try Sandbox()
        try s.file("Library/Logs/quiet/a.log", bytes: 1_500_000)
        let log = try s.file("Library/Logs/service/web.log", bytes: 1_500_000), service = try FileHandle(forUpdating: log)
        let items = try await JunkScanner(s.workspace, runningApps: []).scan { _ in }
        let quiet = try #require(items.first { $0.url.lastPathComponent == "quiet" }), busy = try #require(items.first { $0.url.lastPathComponent == "service" })
        #expect(quiet.preselected && !busy.preselected && busy.verdict == .review)
        await #expect(throws: SafetyError.inUse) { try await s.remover().moveToTrash(busy) }
        #expect(s.exists(log))
        #expect(s.exists(try await s.remover().moveToTrash(quiet).trashed))
        try service.close()
    }

    @Test func itsOwnFilesAreNotOffered() async throws {
        let s = try Sandbox()
        for n in ["uz.sinov.app", "uz.sinov.app.menu", "uz.sinov.apple"] { try s.file("Library/Caches/\(n)/d", bytes: 1_500_000) }
        let items = try await JunkScanner(s.workspace, runningApps: ["uz.sinov.app"], ownBundleID: "uz.sinov.app").scan { _ in }
        #expect(items.map(\.url.lastPathComponent) == ["uz.sinov.apple"])
    }

    /// Editors of JetBrains keep every change of the person's code in the folder for caches.
    @Test func theHistoryOfCodeIsNoJunk() async throws {
        let s = try Sandbox()
        for p in ["JetBrains/PhpStorm2026.2/LocalHistory", "Google/AndroidStudio2026.1/LocalHistory", "Google/Chrome/Default", "WebStorm2019.3/LocalHistory", "pypoetry/virtualenvs"] {
            try s.file("Library/Caches/\(p)/d", bytes: 1_500_000)
        }
        let junk = try await JunkScanner(s.workspace, runningApps: []).scan { _ in }, code = try await DeveloperScanner(s.workspace, runningApps: []).scan { _ in }
        #expect(junk.map(\.url.lastPathComponent) == ["Chrome"])
        #expect(Set(code.map(\.url.lastPathComponent)) == ["PhpStorm2026.2", "AndroidStudio2026.1", "pypoetry"])
        #expect(code.allSatisfy { $0.verdict == .review && !$0.preselected })
        for i in junk + code { #expect(throws: Never.self) { try SafetyGuard(s.workspace).check(i) } }
        let chrome = CleanItem(url: junk[0].url, kind: .developer, name: "", group: "", size: 1, verdict: .safe)
        #expect(throws: SafetyError.outsideAllowedArea) { try SafetyGuard(s.workspace).check(chrome) }
        // Without the developer's tool the whole folder is one row, as ever.
        try s.fm.removeItem(at: s.workspace.library.appending(path: "Caches/Google/AndroidStudio2026.1"))
        #expect(try await JunkScanner(s.workspace, runningApps: []).scan { _ in }.map(\.url.lastPathComponent) == ["Google"])
    }

    @Test func aFileStillBeingWrittenStays() async throws {
        let s = try Sandbox(), film = try s.file("Downloads/film.mov.part")
        let item = item(film.path, .largeFile), download = try FileHandle(forUpdating: film)
        #expect(OpenFiles.now().workOn(film) && OpenFiles.now().touch(film))
        await #expect(throws: SafetyError.inUse) { try await s.remover().moveToTrash(item) }
        #expect(s.exists(film))
        try download.close()
        // Whoever only watches it goes on watching.
        let player = try FileHandle(forReadingFrom: film)
        #expect(!OpenFiles.now().workOn(film) && OpenFiles.now().touch(film))
        try player.close()
    }

    /// While the app starts a git, that one has a copy of all the app had open. It is not at work on it, and no lock is waited for on its account.
    /// The address sanitizer cannot be forked while other tests run: its own lock is never given back.
    @Test(.enabled(if: dlsym(UnsafeMutableRawPointer(bitPattern: -2), "__asan_init") == nil)) func aProgramBeingStartedHoldsNothing() async throws {
        let s = try Sandbox(), film = try s.file("Movies/film.mov"), lock = s.workspace.home.appending(path: "qulf")
        // Halfway for as long as the test wants, or half a minute should nobody end it.
        typealias Fork = @convention(c) () -> pid_t
        let fork = unsafeBitCast(try #require(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "fork")), to: Fork.self)
        let open = try FileHandle(forUpdating: film)
        let child = try #require(await DiskDiary.alone(lock) {
            let pid = fork()
            if pid == 0 { alarm(30); while true { pause() } }
            return pid
        })
        defer { kill(child, SIGKILL); waitpid(child, nil, 0) }
        #expect(child > 0 && OpenFiles.now().workOn(film))
        try open.close()
        #expect(!OpenFiles.now().touch(film))
        #expect(await DiskDiary.alone(lock) { true } == true)
    }

    /// The limit of a program has to act when everybody else waits. Else one that hangs is waited for to its end, and its silence is taken for an answer.
    @Test func theLimitHoldsWhenEverybodyWaits() {
        let hold = DispatchSemaphore(value: 0), queues = [DispatchQueue.global(), .global(qos: .utility)], many = 100
        for q in queues { for _ in 0..<many { q.async { hold.wait() } } }
        defer { for _ in 0..<queues.count * many { hold.signal() } }
        let sleep = URL(filePath: "/bin/sleep")
        #expect(throws: Command.Failure.self) { try Command.run(sleep, ["8"], timeout: 1) }
        #expect(!Command.succeeds(sleep, ["8"], environment: [:], timeout: 1))
        #expect(Shell.run(sleep.path, ["8"], limit: 1) == nil)
    }

    /// The other name keeps every byte of it.
    @Test func aSecondNameIsNoRoom() async throws {
        let s = try Sandbox(), film = try s.file("Movies/film.mov", bytes: Int(LargeFileScanner.minimum) + 1)
        #expect(try await LargeFileScanner(s.workspace).scan { _ in }.count == 1)
        try s.fm.linkItem(at: film, to: s.workspace.home.appending(path: "Movies/yana.mov"))
        #expect(try await LargeFileScanner(s.workspace).scan { _ in }.isEmpty)
    }

    /// As macOS really answered on small disks made for it: a full one, one that is only read, one without a Trash, and a closed folder.
    @Test(arguments: [
        Refusal(640, NSPOSIXErrorDomain, 28, .noRoom, true),
        Refusal(642, NSPOSIXErrorDomain, 30, .readOnly, false),
        Refusal(3328, NSOSStatusErrorDomain, -120, .noTrash, false),
        Refusal(513, NSOSStatusErrorDomain, -5000, .noPermission, true),
        Refusal(4, NSOSStatusErrorDomain, -43, .missing, false),
        // The outer one says nothing, the inner one does.
        Refusal(512, NSPOSIXErrorDomain, 16, .inUse, true),
        Refusal(516, NSPOSIXErrorDomain, 17, .macOSFailed(516), true),
    ])
    func theRealReasonIsTold(_ r: Refusal) {
        let error = NSError(domain: NSCocoaErrorDomain, code: r.code, userInfo: [NSUnderlyingErrorKey: NSError(domain: r.domain, code: r.inner)])
        let failure = RemovalFailure(item: item("/a", .junk), error)
        #expect(SafetyError.of(error) == r.why && failure.canRetry == r.canRetry)
        #expect(failure.reason == r.why.localizedDescription && SafetyError.words(error) == failure.reason)
    }

    /// The tick "locked" in Finder. No permission in the settings would help there.
    @Test func aLockedFileIsCalledLocked() async throws {
        let s = try Sandbox(), film = try s.file("Movies/film.mov"), row = item(film.path, .largeFile)
        chflags(film.path, UInt32(UF_IMMUTABLE))
        await #expect(throws: SafetyError.fileLocked) { try await s.remover().moveToTrash(row) }
        #expect(s.exists(film) && RemovalFailure(item: row, SafetyError.fileLocked).canRetry)
        chflags(film.path, 0)
        #expect(s.exists(try await s.remover().moveToTrash(row).trashed))
    }

    /// Many caches go with one look at the open files. Somebody who began to write after that look is still noticed.
    @Test func anOldLookAtTheOpenFilesIsNotTrusted() async throws {
        let s = try Sandbox(), file = try s.file("Library/Caches/dastur/ichi/a.db"), row = item(s.workspace.library.path + "/Caches/dastur", .junk)
        OpenFiles.anew()
        let program = try FileHandle(forUpdating: file)
        try await Task.sleep(for: .milliseconds(600))
        await #expect(throws: SafetyError.inUse) { try await s.remover().moveToTrash(row) }
        try program.close()
        #expect(s.exists(file))
    }

    @Test func onlyWhatWasRefusedIsCalledRefused() async throws {
        let s = try Sandbox(), film = try s.file("Movies/film.mov"), row = item(film.path, .largeFile), folder = film.deletingLastPathComponent()
        chmod(folder.path, 0o555)
        await #expect(throws: SafetyError.noPermission) { try await s.remover().moveToTrash(row) }
        chmod(folder.path, 0o755)
        // The Trash itself is broken: a file stands in its place. Nobody has refused anything, and the film is not gone.
        let trash = try #require(s.workspace.trashOverride)
        try? s.fm.removeItem(at: trash)
        try Data([1]).write(to: trash)
        do { _ = try await s.remover().moveToTrash(row); Issue.record("moved") } catch {
            guard case .macOSFailed = error as? SafetyError else { Issue.record("\(error)"); return }
        }
        #expect(s.exists(film))
    }
}

struct Refusal: Sendable {
    let code: Int, domain: String, inner: Int, why: SafetyError, canRetry: Bool
    init(_ code: Int, _ domain: String, _ inner: Int, _ why: SafetyError, _ canRetry: Bool) { (self.code, self.domain, self.inner, self.why, self.canRetry) = (code, domain, inner, why, canRetry) }
}
