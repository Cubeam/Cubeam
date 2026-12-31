import Foundation
import Testing
@testable import CubeamCore

/// Parts of an app that only an administrator may move: macOS asks for the password once, and without it nothing changes.
/// Folders closed to writing stand here for those of the administrator. No window of macOS ever opens.
@Suite struct OriginGuardedTests {
    static let id = "com.fakemaker.fakestudio", second = "net.othermaker.other"
    static let launchers = "Library/LaunchAgents"
    static func launcher(_ id: String) -> String { "\(launchers)/\(id).updater.plist" }

    /// What macOS was asked to move, and how often.
    final class Asked: @unchecked Sendable {
        private let lock = NSLock(); private var all: [[String]] = []
        func note(_ urls: [URL]) { lock.withLock { all.append(urls.map(\.path)) } }
        var times: [[String]] { lock.withLock { all } }
    }
    enum Person { case agrees, declines, onlyApps }

    private func put(_ s: Sandbox, _ path: String, _ text: String) throws {
        let url = s.workspace.home.appending(path: path)
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(text.utf8).write(to: url)
    }
    private func bundle(_ s: Sandbox, _ name: String) -> URL { s.root.appending(path: "Applications/\(name).app") }
    private func app(_ s: Sandbox, _ name: String, _ id: String) throws {
        let url = bundle(s, name).appending(path: "Contents")
        try s.fm.createDirectory(at: url.appending(path: "MacOS"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": name], format: .xml, options: 0).write(to: url.appending(path: "Info.plist"))
        try Data("#!/bin/sh".utf8).write(to: url.appending(path: "MacOS/\(name)"))
        try put(s, Self.launcher(id), #"<?xml version="1.0"?><plist version="1.0"><dict><key>Label</key><string>\#(id).updater</string><key>ProgramArguments</key><array><string>\#(url.path)/MacOS/\#(name)</string></array></dict></plist>"#)
        for x in ["Library/Caches/\(id)/Cache.db", "Library/HTTPStorages/\(id)/httpstorages.sqlite"] { try put(s, x, "x") }
        try put(s, "Library/Preferences/\(id).plist", #"<?xml version="1.0"?><plist version="1.0"><dict><key>theme</key><string>dark</string></dict></plist>"#)
    }
    /// Two apps, each with a launcher in one closed folder. `closed`: the apps themselves belong to the administrator too.
    private func town(closed: Bool = false, isHere: Bool = true) throws -> Sandbox {
        let s = try Sandbox()
        try app(s, "Fakestudio", Self.id); try app(s, "Other", Self.second)
        if !isHere { try s.fm.removeItem(at: bundle(s, "Fakestudio")) }
        for url in s.fm.enumerator(at: s.workspace.home, includingPropertiesForKeys: nil)!.compactMap({ $0 as? URL }).reversed() {
            let at = Date(timeIntervalSinceNow: (url.path.contains("othermaker") ? -70 : -40) * 86_400); try s.fm.setAttributes([.creationDate: at, .modificationDate: at], ofItemAtPath: url.path)
        }
        chmod(s.workspace.home.appending(path: Self.launchers).path, 0o555)
        if closed { for n in ["Fakestudio", "Other"] { chmod(bundle(s, n).path, 0o555) } }
        return s
    }
    private func open(_ s: Sandbox) { for p in [s.workspace.home.appending(path: Self.launchers), bundle(s, "Fakestudio"), bundle(s, "Other")] { chmod(p.path, 0o755) } }
    private func remover(_ s: Sandbox, _ asked: Asked, _ person: Person = .agrees, running: Set<String> = []) -> Remover {
        var w = s.workspace; let agrees = w.asking
        w.asking = Asking { urls in
            asked.note(urls)
            switch person {
            case .agrees: return await agrees.move(urls)
            case .declines: return ([:], NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError), [])
            case .onlyApps: return (await agrees.move(urls.filter { $0.pathExtension == "app" }).moved, NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError), [])
            }
        }
        return Remover(w, git: nil, runningApps: { running })
    }
    private func apps(_ s: Sandbox) async throws -> [InstalledApp] { try await AppScanner(s.workspace, runningApps: []).scan { _ in } }
    private func guarded(_ a: InstalledApp) -> CleanItem? { ([a.app] + a.leftovers).first { if case .trace(let t) = $0.kind { t.sort == .guarded } else { false } } }
    private func exists(_ s: Sandbox, _ path: String) -> Bool { s.fm.fileExists(atPath: s.workspace.home.appending(path: path).path) }

    @Test(arguments: [true, false]) func theyHaveARowOfTheirOwn(isHere: Bool) async throws {
        let s = try town(isHere: isHere); defer { open(s) }
        let a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), place = s.workspace.home.appending(path: Self.launcher(Self.id)).path
        #expect(row.places == [place] && row.asksPassword && row.verdict == .review && !row.preselected && a.isGone == !isHere)
        #expect(!([a.app] + a.leftovers).contains { $0.id != row.id && ($0.asksPassword || $0.places.contains(place)) })
        // It goes with the app by one tick, and can be left out. Alone it does not go while the app stays.
        #expect(a.parts.contains(row) && row.goesOnlyWith == (isHere ? Self.id : nil))
        #expect(!row.comesBack && !s.remover().comesBack(row))
        // The assistant never makes macOS ask for a password.
        var f = Finding.Source(home: s.workspace.home); f.apps = [a]
        #expect(!Choice.of(f, now: .now).contains { $0.items.contains(where: \.asksPassword) })
    }
    /// The launcher is all that is left of it.
    @Test func onlyTheyAreLeft() async throws {
        let s = try town(isHere: false); defer { open(s) }
        let a = try #require(try await apps(s).first { $0.bundleID == Self.id })
        for i in a.parts where !i.asksPassword { _ = try await s.remover().moveToTrash(i) }
        let later = try #require(try await apps(s).first { $0.bundleID == Self.id })
        #expect(later.isGone && later.app.asksPassword && later.leftovers.isEmpty && !later.isOnlyMemory && later.app.name == a.app.name)
        let asked = Asked(), r = try await remover(s, asked).moveToTrash(later.app)
        #expect(asked.times.count == 1 && r.refused == nil && !exists(s, Self.launcher(Self.id)) && exists(s, Self.launcher(Self.second)))
    }

    @Test(arguments: [true, false]) func oneQuestionForAll(closed: Bool) async throws {
        let s = try town(closed: closed), all = try await apps(s), asked = Asked(), r = remover(s, asked); defer { open(s) }
        let items = CleanItem.inOrder(all.flatMap { [$0.app] + $0.leftovers }), asking = items.filter(\.asksPassword)
        #expect(asking.count == (closed ? 4 : 2) && all.count == 2)
        // The apps go first, then what macOS asks for, then the rest.
        #expect(items.firstIndex { $0.asksPassword } == (closed ? 0 : 2) && Set(items.map(\.id)) == Set(all.flatMap { [$0.app] + $0.leftovers }.map(\.id)))
        for i in items where !i.asksPassword { if case .application = i.kind { _ = try await r.moveToTrash(i) } }
        let went = await r.moveToTrash(asking: asking).map { try? $0.get() }
        #expect(asked.times.count == 1 && Set(asked.times[0]) == Set(asking.flatMap(\.places)) && went.allSatisfy { $0 != nil && $0!.refused == nil && $0!.isThere })
        for i in items where !i.asksPassword { if case .trace = i.kind { #expect(try await r.moveToTrash(i).refused == nil) } }
        #expect(asked.times.count == 1 && ![Self.id, Self.second].contains { exists(s, Self.launcher($0)) || exists(s, "Library/Preferences/\($0).plist") })
        #expect(!["Fakestudio", "Other"].contains { s.exists(bundle(s, $0)) })
    }
    /// The window of macOS was closed without a password.
    @Test func withoutThePasswordNothingChanges() async throws {
        let s = try town(closed: true), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), asked = Asked(); defer { open(s) }
        for x in await remover(s, asked, .declines).moveToTrash(asking: [a.app, row]) { #expect(throws: SafetyError.noPassword) { try x.get() } }
        #expect(asked.times.count == 1 && exists(s, Self.launcher(Self.id)) && s.exists(bundle(s, "Fakestudio")) && RemovalFailure(item: row, SafetyError.noPassword).canRetry)
        // Asked once more, and now given.
        #expect(await remover(s, asked).moveToTrash(asking: [a.app, row]).allSatisfy { (try? $0.get()) != nil } && !exists(s, Self.launcher(Self.id)))
    }
    /// What moved is told as moved and what did not as left, whatever macOS says of the whole.
    @Test func someOfItMoved() async throws {
        let s = try town(closed: true), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)); defer { open(s) }
        let went = await remover(s, Asked(), .onlyApps).moveToTrash(asking: [a.app, row])
        #expect(try went[0].get().isThere && !s.exists(bundle(s, "Fakestudio")) && exists(s, Self.launcher(Self.id)))
        #expect(throws: SafetyError.noPermission) { try went[1].get() }
    }
    /// No question about what may not go: the app stays, or is open.
    @Test func nothingIsAskedInVain() async throws {
        let s = try town(closed: true), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), asked = Asked(); defer { open(s) }
        await #expect(throws: SafetyError.changedSinceScan(Trace.onlyWithItsApp)) { try await remover(s, asked).moveToTrash(row) }
        for x in await remover(s, asked, running: [Self.id]).moveToTrash(asking: [a.app, row]) { #expect(throws: SafetyError.appIsRunning) { try x.get() } }
        // A list that names a place which is no program's.
        let foreign = CleanItem(url: s.workspace.home.appending(path: "Documents/a"), kind: .trace(Trace(Self.id, [s.workspace.home.appending(path: "Documents/a").path]).with([.init(path: s.workspace.home.appending(path: "Documents/a").path, size: 1)], .guarded)), name: "x", group: "Ilovalar", size: 1, verdict: .review)
        try s.file("Documents/a")
        await #expect(throws: SafetyError.outsideAllowedArea) { try await remover(s, asked).moveToTrash(foreign) }
        #expect(asked.times.isEmpty && exists(s, Self.launcher(Self.id)) && s.exists(bundle(s, "Fakestudio")))
    }
    /// The way back into a closed folder is Finder's.
    @Test func finderPutsItBack() async throws {
        let s = try town(isHere: false), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), r = remover(s, Asked()); defer { open(s) }
        let went = try await r.moveToTrash(row)
        #expect(throws: SafetyError.lockedPlace) { try r.putBack(went) }
        #expect(went.isThere)
        open(s); try r.putBack(went); #expect(exists(s, Self.launcher(Self.id)))
    }
    /// What macOS answers, understood in any language of the Mac.
    @Test func whatMacOSAnswers() {
        #expect(Asking.code(in: "0:12: execution error: Отменено пользователем. (-128)\n") == -128 && Asking.code(in: "no number") == nil)
        func why(_ n: Int) -> SafetyError { Asking.why(NSError(domain: NSOSStatusErrorDomain, code: n)) }
        #expect(why(-128) == .noPassword && why(-5000) == .noPermission && Asking.why(nil) == .noPermission)
    }
    /// The very command the administrator runs, run here by nobody special in a folder of its own.
    @Test func theCarrierMovesOnlyWhatItWasGiven() async throws {
        let s = try Sandbox(), odd = "x';\"$(touch hacked) `id`\n-rf.plist", trash = s.root.appending(path: "The Trash"), hall = s.root.appending(path: "hall")
        let from = try ["a/x.plist", "b/x.plist", "c/Big.app/Contents/Info.plist", "d/\(odd)", "e/swapped"].map { try s.file($0) }
        var urls = from; urls[2] = s.workspace.home.appending(path: "c/Big.app")
        try s.fm.createDirectory(at: trash, withIntermediateDirectories: true); try Data("mine".utf8).write(to: trash.appending(path: "x.plist"))
        let link = s.root.appending(path: "f"); try s.fm.createSymbolicLink(at: link, withDestinationURL: from[0].deletingLastPathComponent()); urls.append(link)
        let marks = urls.map { FileMark($0) }
        let (moved, error, _) = await Asking.carry(urls, through: hall, to: trash) { told in
            // While the window stood open, another file came to that place.
            try? FileManager.default.removeItem(at: from[4]); try? FileManager.default.createDirectory(at: from[4], withIntermediateDirectories: true)
            return Asking.run("/bin/sh", ["-c", Asking.carrier, "cubeam"] + told)
        }
        #expect(error == nil && moved.count == 5 && moved[urls[4]] == nil && s.exists(urls[4]))
        // Under a name of its own beside what the person has there, and the same file.
        #expect(try Set(s.fm.contentsOfDirectory(atPath: trash.path)) == ["x.plist", "x 2.plist", "x 3.plist", "Big.app", odd, "f"])
        #expect(try String(contentsOf: trash.appending(path: "x.plist"), encoding: .utf8) == "mine")
        for (n, u) in urls.enumerated() where n != 4 { #expect(Remover.isGone(u) && marks[n] != nil && moved[u].flatMap { FileMark($0) } == marks[n]) }
        #expect(!s.exists(hall) && !s.exists(hall.appending(path: "hacked")))
        #expect(!s.exists(s.root.appending(path: "hacked")) && !s.exists(trash.appending(path: "hacked")))
        // Refused: nothing is said to have moved, though the Trash has things of those names.
        let again = try s.file("a/x.plist"), no = await Asking.carry([again], through: hall, to: trash) { _ in (-128, []) }
        #expect(no.moved.isEmpty && Asking.why(no.error) == .noPassword && s.exists(again))
        // Somebody else took it away meanwhile. What lies in the Trash under its name is not it.
        let lost = await Asking.carry([again], through: hall, to: trash) { _ in try? FileManager.default.removeItem(at: again); try? Data("other".utf8).write(to: trash.appending(path: "x 4.plist")); return (nil, []) }
        #expect(lost.moved.isEmpty)
        // Cut short between the two moves: next time it goes on into the Trash.
        try s.fm.createDirectory(at: hall, withIntermediateDirectories: true); try Data("left".utf8).write(to: hall.appending(path: "x.plist"))
        #expect(Asking.sweep(hall, to: trash).map(\.lastPathComponent) == ["x 5.plist"])
        #expect(try String(contentsOf: trash.appending(path: "x 5.plist"), encoding: .utf8) == "left" && !s.exists(hall))
        #expect(Asking.sweep(hall, to: trash).isEmpty)
    }
    /// The same command with folders and a `launchctl` of the test. It is told of each service by a file, and one of them never ends.
    @Test func aServiceStopsWithItsLaunchFile() async throws {
        let s = try Sandbox(), trash = s.root.appending(path: "The Trash"), hall = s.root.appending(path: "hall"), loaded = s.root.appending(path: "loaded"), said = s.root.appending(path: "said"), tool = s.root.appending(path: "launchctl")
        for f in [trash, loaded] { try s.fm.createDirectory(at: f, withIntermediateDirectories: true) }
        try Data("#!/bin/sh\nf=\"\(loaded.path)/${2##*/}\"\n[ \"$1\" = print ] && exec /bin/test -e \"$f\"\necho \"$1 $2\" >> \"\(said.path)\"\ncase \"$2\" in *.stubborn) ;; *) rm \"$f\" ;; esac\n".utf8).write(to: tool)
        chmod(tool.path, 0o755)
        func launch(_ path: String, _ label: String) throws -> URL {
            try Data().write(to: loaded.appending(path: label))
            let url = try s.file(path)
            try PropertyListSerialization.data(fromPropertyList: ["Label": label, "ProgramArguments": ["/bin/x"]], format: .xml, options: 0).write(to: url)
            return url
        }
        let daemon = try launch("Library/LaunchDaemons/one two.plist", "uz.sinov.daemon"), agent = try launch("Library/LaunchAgents/agent.plist", "uz.sinov.agent"), stubborn = try launch("Library/LaunchDaemons/s.plist", "uz.sinov.stubborn")
        // Of somebody else, of macOS, and a file with a name in it that starts nothing.
        let other = try launch("Library/LaunchDaemons/other.plist", "uz.other"), apple = try launch("Library/LaunchDaemons/apple.plist", "com.apple.x"), plain = try launch("Library/Caches/plain.plist", "uz.plain"), loose = try launch("Library/LaunchDaemons/loose.plist", "uz.loose"), swapped = try launch("Library/LaunchDaemons/swapped.plist", "uz.swapped")
        // Anybody may write in it, so the name in it is worth nothing.
        chmod(loose.path, 0o666)
        // Set by another program for the whole session.
        let planted = s.root.appending(path: "planted/sleep"); try s.fm.createDirectory(at: planted.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\necho hacked >> \"\(said.path)\"\n".utf8).write(to: planted); chmod(planted.path, 0o755)
        let path = String(cString: getenv("PATH")); setenv("PATH", planted.deletingLastPathComponent().path + ":" + path, 1); defer { setenv("PATH", path, 1) }
        let carrier = Asking.carrier.replacingOccurrences(of: "/bin/launchctl", with: "'\(tool.path)'").replacingOccurrences(of: "/Library/Launch", with: s.workspace.home.path + "/Library/Launch").replacingOccurrences(of: "-lt 50", with: "-lt 4").replacingOccurrences(of: "-user 0", with: "-user \(getuid())")
        let (moved, error, running) = await Asking.carry([daemon, agent, stubborn, apple, plain, loose, swapped], through: hall, to: trash) { told in
            // Another file stands in its place now, so it does not move and its service goes on.
            let was = swapped.path + ".was"; rename(swapped.path, was); try? FileManager.default.copyItem(atPath: was, toPath: swapped.path)
            return Asking.run("/bin/sh", ["-c", carrier, "cubeam"] + told)
        }
        #expect(error == nil && Set(moved.keys) == [daemon, agent, stubborn, apple, plain, loose] && running == [stubborn.path])
        #expect(try Set(String(contentsOf: said, encoding: .utf8).split(separator: "\n").map(String.init)) == ["bootout system/uz.sinov.daemon", "bootout gui/\(getuid())/uz.sinov.agent", "bootout system/uz.sinov.stubborn"])
        #expect(try Set(s.fm.contentsOfDirectory(atPath: loaded.path)) == ["uz.sinov.stubborn", "uz.other", "com.apple.x", "uz.plain", "uz.loose", "uz.swapped"] && s.exists(other))
    }
    /// On 28 December 2026 three apps stood between their place and the Trash for good: macOS had let the administrator move them and not give them away, and what is somebody else's cannot be moved out of its folder.
    /// An app that is closed to writing stands here for one of these.
    @Test func whatIsStillTheAdministratorsArrivesToo() async throws {
        let s = try Sandbox(), trash = s.root.appending(path: "The Trash"), hall = s.root.appending(path: "uz.chinni.sinov.moving"), big = s.workspace.home.appending(path: "c/Katta.app")
        try s.fm.createDirectory(at: trash, withIntermediateDirectories: true)
        try s.file("c/Katta.app/Contents/Info.plist"); let list = try s.file("a/x.plist"), marks = [FileMark(big), FileMark(list)]
        let (moved, error, _) = await Asking.carry([big, list], through: hall, to: trash) { told in
            let code = Asking.run("/bin/sh", ["-c", Asking.carrier, "cubeam"] + told)
            chmod(hall.path + "/Katta.app", 0o555)
            return code
        }
        // What can go alone does, and the other is told of where it really lies.
        #expect(error == nil && moved[list]?.lastPathComponent == "x.plist" && moved[big]?.path == trash.path + "/Katta/Katta.app")
        #expect([big, list].map { moved[$0].flatMap { FileMark($0) } } == marks && marks.allSatisfy { $0 != nil } && Remover.isGone(big) && !s.exists(hall))
        // Left by an older version, which could not get them any further.
        for n in ["Bir", "Ikki"] {
            try s.file("\(n).app/Contents/Info.plist", in: hall)
            chmod(hall.path + "/\(n).app", 0o555)
        }
        #expect(Asking.sweep(hall, to: trash).map(\.lastPathComponent) == ["Bir, Ikki"] && !s.exists(hall))
        #expect(try Set(s.fm.contentsOfDirectory(atPath: trash.path)) == ["x.plist", "Katta", "Bir, Ikki"])
        #expect(s.exists(trash.appending(path: "Bir, Ikki/Ikki.app/Contents/Info.plist")))
    }
    /// What an unfinished move has brought into the Trash is on the list of what lies there, and so is a folder that came before there was such a list. Nothing else is.
    /// For another person the closed apps of this one are somebody else's, as those of the administrator are for them.
    @Test func whatNoListKnowsIsFound() throws {
        let s = try Sandbox(), trash = try #require(s.workspace.trashOverride), hall = trash.deletingLastPathComponent().appending(path: "uz.cubeam.sinov.moving"), other = getuid() + 1, file = s.root.appending(path: "trash.json")
        try s.fm.createDirectory(at: trash, withIntermediateDirectories: true)
        var closed: [URL] = []; defer { for u in closed { chmod(u.path, 0o755) } }
        func app(_ path: String, in folder: URL, _ mode: mode_t = 0o700) throws -> URL {
            try s.file(path + "/Contents/Info.plist", in: folder)
            let app = folder.appending(path: path), box = app.deletingLastPathComponent()
            chmod(app.path, 0o555); chmod(box.path, mode); closed.append(app)
            return box
        }
        func old(_ known: [Removed] = []) -> [String] { Asking.unlisted([], in: trash, known: known) { Asking.isWhole($0, closedTo: other) }.map(\.item.name) }
        // Brought just now: one alone and two that had to go with their folder.
        _ = try app("Ikki.app", in: hall); _ = try app("Bir.app", in: hall); try s.file("yolgiz.plist", in: hall)
        let came = Asking.sweep(hall, to: trash)
        closed = ["Bir", "Ikki"].map { trash.appending(path: "Bir, Ikki/\($0).app") }
        let found = Asking.unlisted(came, in: trash, known: []) { Asking.isWhole($0, closedTo: other) }, box = try #require(found.last), move = try #require(box.moves.first)
        #expect(found.map(\.item.name) == ["yolgiz", "Bir, Ikki"] && found.allSatisfy { $0.isThere && $0.hasNoPlace && $0.item.size > 0 && !$0.why.isByHand })
        #expect(move.isClosed(to: other) && !found[0].moves[0].isClosed(to: other) && !box.isForFinder)
        // It stays on the list until somebody empties the Trash, and is not found a second time.
        TrashLedger.save(found, to: file)
        let kept = TrashLedger.load(file)
        #expect(kept.map(\.item) == found.map(\.item) && kept.allSatisfy(\.hasNoPlace) && old(kept).isEmpty && old() == ["Bir, Ikki"])
        // Finder has written its notes there, and a second one of that name came.
        try s.file(".DS_Store", in: trash.appending(path: "Bir, Ikki")); _ = try app("Bir, Ikki 2/Ikki.app", in: trash); _ = try app("Bir, Ikki 2/Bir.app", in: trash)
        #expect(old() == ["Bir, Ikki", "Bir, Ikki 2"])
        // The person's own: open to others, of another name, or with nothing closed in it.
        _ = try app("Zoom/Zoom.app", in: trash, 0o755); _ = try app("Ilovalar/Zoom.app", in: trash); _ = try app("Bir 3x/Bir.app", in: trash)
        chmod(try app("Uch/Uch.app", in: trash).appending(path: "Uch.app").path, 0o755)
        #expect(old() == ["Bir, Ikki", "Bir, Ikki 2"])
        // Nobody knows its place, so nothing is moved anywhere.
        #expect(throws: SafetyError.lockedPlace) { try s.remover().putBack(kept[0]) }
        try s.fm.removeItem(at: trash.appending(path: "yolgiz.plist"))
        #expect(TrashLedger.load(file).map(\.item.name) == ["Bir, Ikki"])
    }
    @Test func onlyWhatLiesInTheTrashIsErasedFromIt() {
        func isThere(_ path: String) -> Bool { Remover.isInRealTrash(URL(filePath: path)) }
        #expect(isThere("/Users/x/.Trash/Katta.app") && isThere("/Users/x/.Trash/Katta/Katta.app") && isThere("/Volumes/A/.Trashes/501/a"))
        #expect(!isThere("/Users/x/.Trash") && !isThere("/Users/x/Documents/a") && !isThere("/Users/x/.Trash/a/b/c"))
    }
}
