import Foundation
import Testing
@testable import CubeamCore

/// What Cubeam writes down about its own work, and what of it may leave the Mac.
@Suite struct JournalTests {
    /// A pretend Mac that keeps a journal.
    private struct Mac {
        let s: Sandbox, w: Workspace, journal: Journal
        init() throws {
            s = try Sandbox()
            var w = s.workspace
            journal = Journal(in: w, id: "uz.cubeam.sinov", part: .window, version: "0.26.0")
            w.journal = journal
            self.w = w
        }
        var remover: Remover { Remover(w, git: s.git, runningApps: { [] }) }
        var acts: [Deed.Act] { journal.deeds().map(\.act) }
        func film(_ name: String = "Movies/Toy.mov") throws -> CleanItem {
            CleanItem(url: try s.file(name, bytes: 5000), kind: .largeFile, name: (name as NSString).lastPathComponent, group: "x", size: 5000, verdict: .review)
        }
    }
    private func deed(_ act: Deed.Act, _ name: String = "x", kind: String? = "largeFile", at: Date = .now, _ places: [String]? = nil, app: String? = nil, trouble: SafetyError? = nil) -> Deed {
        var d = Deed(act, name, kind: kind, at: at)
        (d.places, d.app, d.trouble) = (places, app, trouble.map { .init($0) })
        return d
    }

    // MARK: Writing

    @Test func aFileIsFollowedToTheTrashAndBack() async throws {
        let m = try Mac(), item = try m.film()
        try m.remover.putBack(try await m.remover.moveToTrash(item))
        try m.remover.erase(try await m.remover.moveToTrash(item))
        #expect(m.acts == [.trashed, .returned, .trashed, .erased])
        let first = try #require(m.journal.deeds().first)
        #expect(first.name == "Toy.mov" && first.kind == "largeFile" && first.size == 5000 && first.places == ["~/Movies/Toy.mov"] && first.part == .window && first.version == "0.26.0" && !first.isTrouble)
        let rows = JournalRow.rows(m.journal.deeds())
        #expect(rows.map { $0.steps.map(\.act) } == [[.trashed, .erased], [.trashed, .returned]])
    }
    @Test func whatFailsIsWrittenWithItsReason() async throws {
        let m = try Mac(), item = try m.film(), locked = item.url.deletingLastPathComponent()
        chmod(locked.path, 0o555)
        defer { chmod(locked.path, 0o755) }
        await #expect(throws: (any Error).self) { try await m.remover.moveToTrash(item) }
        let d = try #require(m.journal.deeds().first)
        #expect(d.act == .trashed && d.isTrouble && d.trouble?.words.isEmpty == false && d.trouble?.code.isEmpty == false)
        #expect(d.trouble?.numbers.isEmpty == false, "the number of macOS: \(String(describing: d.trouble))")
        #expect(m.s.exists(item.url))
    }
    @Test func whatSomebodyElseHasErasedIsNoDeed() async throws {
        let m = try Mac(), r = try await m.remover.moveToTrash(try m.film())
        try m.s.fm.removeItem(at: #require(r.trashed))
        try m.remover.erase(r)
        #expect(m.acts == [.trashed])
    }
    @Test func withoutAJournalNothingIsWritten() async throws {
        let s = try Sandbox(), url = try s.file("Movies/a.mov")
        _ = try await s.remover().moveToTrash(CleanItem(url: url, kind: .largeFile, name: "a.mov", group: "x", size: 10, verdict: .review))
        #expect(s.workspace.journal == nil && !s.exists(s.workspace.library.appending(path: "Application Support/uz.cubeam.sinov")))
    }

    @Test func aTornLineSpoilsOnlyItself() throws {
        let m = try Mac()
        m.journal.write(deed(.trashed, "bir"))
        let file = m.journal.folder.appending(path: Journal.file(of: .now)), out = try FileHandle(forWritingTo: file)
        try out.seekToEnd()
        try out.write(contentsOf: Data("\n{\"act\":\"tra".utf8))
        try out.close()
        m.journal.write(deed(.trashed, "ikki"))
        #expect(m.journal.deeds().map(\.name) == ["bir", "ikki"])
        let rights = try m.s.fm.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
        #expect(rights == 0o600)
    }
    @Test func manyWriteAtOnce() async throws {
        let m = try Mac()
        await withTaskGroup(of: Void.self) { g in for i in 0..<200 { g.addTask { m.journal.write(deed(.trashed, "\(i)", ["~/\(i)"])) } } }
        #expect(Set(m.journal.deeds().map(\.name)).count == 200)
    }
    @Test func theSameFaultIsWrittenOnceAnHour() throws {
        let m = try Mac(), now = Date.now
        for minute in [0.0, 1, 30, 59, 61] { m.journal.problem(.networks, CocoaError(.fileWriteOutOfSpace), now: now.addingTimeInterval(minute * 60)) }
        m.journal.problem(.history, CocoaError(.fileWriteOutOfSpace), now: now)
        m.journal.problem(.networks, CancellationError(), now: now)
        #expect(m.journal.deeds().compactMap(\.area).count == 3)
        #expect(m.journal.deeds().filter { $0.area == .networks }.allSatisfy { $0.trouble?.numbers.first == "NSCocoaErrorDomain 640" })
    }

    // MARK: Keeping

    @Test func after90DaysADayIsForgotten() throws {
        let m = try Mac(), now = Date.now
        m.journal.write(deed(.trashed, "bugun"))
        func lay(_ daysAgo: Double, bytes: Int = 10) throws -> URL {
            let url = m.journal.folder.appending(path: Journal.file(of: now.addingTimeInterval(-daysAgo * 86_400)))
            try Data(repeating: 32, count: bytes).write(to: url)
            return url
        }
        let old = try lay(91), kept = try lay(89), foreign = m.journal.folder.appending(path: "eslatma.txt")
        try Data("a".utf8).write(to: foreign)
        m.journal.tidy(now: now)
        #expect(!m.s.exists(old) && m.s.exists(kept) && m.s.exists(foreign) && m.acts == [.trashed])
        // Too much of it: the oldest go first, today stays.
        let days = try [5.0, 4, 3].map { try lay($0, bytes: 7_000_000) }
        m.journal.tidy(now: now)
        #expect(!m.s.exists(kept) && !m.s.exists(days[0]) && m.s.exists(days[1]) && m.s.exists(days[2]) && m.acts == [.trashed])
    }

    // MARK: Crashes

    @Test func aCrashIsToldOnceAndWithoutNames() throws {
        let m = try Mac(), now = Date.now, f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm:ss.SS Z"
        let app = URL(filePath: "/Applications/Cubeam.app"), here = "/Applications/Cubeam.app/Contents/MacOS/Cubeam"
        func report(_ id: String, _ file: String, version: String? = "0.25.1", from place: String) throws {
            var head = ["bundleID": id, "incident_id": UUID().uuidString, "timestamp": f.string(from: now.addingTimeInterval(-3600))]
            head["app_version"] = version
            let body: [String: Any] = ["procPath": place, "exception": ["type": "EXC_BREAKPOINT", "signal": "SIGTRAP"], "asi": ["libswiftCore.dylib": ["Fatal error: Index out of range: /Users/ali/maxfiy"]], "faultingThread": 0,
                                       "threads": [["frames": [["imageIndex": 0, "imageOffset": 182_044], ["imageIndex": 1, "imageOffset": 7]]]], "usedImages": [["name": "Cubeam"], ["name": "ali ning fayli"]]]
            let data = try JSONSerialization.data(withJSONObject: head) + Data("\n".utf8) + JSONSerialization.data(withJSONObject: body)
            let url = m.w.library.appending(path: "Logs/DiagnosticReports/\(file)")
            try m.s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
        }
        try report("uz.cubeam.sinov", "Cubeam-1.ips", from: here)
        try report("uz.cubeam.sinov.menu", "CubeamMenu-1.ips", version: nil, from: "/Applications/Cubeam.app/Contents/Library/LoginItems/CubeamMenu.app/Contents/MacOS/CubeamMenu")
        // A trial copy of somebody who works on Cubeam, and copies that carry the same identifier in another place.
        try report("uz.cubeam.boshqa", "Cubeam-2.ips", from: here)
        try report("uz.cubeam.sinov", "Cubeam-3.ips", version: nil, from: "/private/var/folders/*/Cubeam.app/Contents/MacOS/Cubeam")
        try report("uz.cubeam.sinov", "Cubeam-4.ips", from: "/Users/USER/*/dist/Cubeam.app/Contents/MacOS/Cubeam")
        for _ in 0..<2 { m.journal.noteCrashes(in: m.w, id: "uz.cubeam.sinov", app: app, now: now) }
        let all = m.journal.deeds()
        #expect(all.map(\.name).sorted() == ["Cubeam", "CubeamMenu"] && all.allSatisfy { $0.act == .crashed })
        #expect(all.first?.details?.dropFirst() == ["version 0.25.1", "EXC_BREAKPOINT SIGTRAP", "Index out of range", "Cubeam+182044"])
        // The version that crashed, not the one that reads of it. The journal of these tests is of another one.
        #expect(all.map(\.version).sorted() == ["0.25.1", "?"] && m.journal.version != "0.25.1")
    }
    @Test func thePlaceIsKnownWithoutNames() {
        func isIn(_ app: String, _ told: String) -> Bool { Journal.isInside(URL(filePath: app), told + "/Contents/MacOS/Cubeam") }
        #expect(isIn("/Applications/Cubeam.app", "/Applications/Cubeam.app") && isIn("/Users/aziza/Applications/Cubeam.app", "/Users/USER/Applications/Cubeam.app"))
        #expect(isIn("/Users/aziza/Applications/Cubeam.app", "/Users/USER/*/Cubeam.app") && isIn("/Volumes/Tez disk/Cubeam.app", "/Volumes/VOLUME/Cubeam.app"))
        #expect(isIn("/var/folders/a/b/Cubeam.app", "/private/var/folders/*/Cubeam.app"))
        #expect(!isIn("/Applications/Cubeam.app", "/Users/USER/*/Cubeam.app") && !isIn("/Applications/Cubeam.app", "/Applications/Boshqa/Cubeam.app"))
        #expect(!isIn("/Applications/Cubeam.app", "/Applications") && !Journal.isInside(URL(filePath: "/Applications/Cubeam.app"), nil))
    }

    // MARK: Rows

    @Test func oneThingIsOneRow() {
        let day = Calendar.current.startOfDay(for: .now).addingTimeInterval(12 * 3600)
        func at(_ m: Double) -> Date { day.addingTimeInterval(m * 60) }
        let rows = JournalRow.rows([
            deed(.trashed, "a", at: at(0), ["~/a"]), deed(.trashed, "b", at: at(1), ["~/b"]),
            deed(.erased, "a", at: at(2), ["~/a"], trouble: .noPermission), deed(.erased, "a", at: at(3), ["~/a"]),
            // Made anew and removed anew: another thing.
            deed(.trashed, "a", at: at(4), ["~/a"]),
            deed(.closed, "Figma", kind: nil, at: at(5)), deed(.closed, "Figma", kind: nil, at: at(6)),
            deed(.frozen, "p", kind: "project", at: at(7), ["~/p"]), deed(.erased, "p", kind: "project", at: at(8), ["~/p"]), deed(.thawed, "p", kind: "project", at: at(9), ["~/p"]),
        ])
        #expect(rows.map { $0.steps.map(\.act) } == [[.frozen, .erased, .thawed], [.closed], [.closed], [.trashed], [.trashed, .erased, .erased], [.trashed]])
        #expect(rows[4].hasTrouble && !rows[4].last.isTrouble)
        #expect(rows[5].matches("B") && !rows[5].matches("a b") && Set(rows.map(\.id)).count == rows.count)
    }

    // MARK: What is sent

    private func sent(_ deeds: Deed...) -> String { JournalText(deeds).text }

    @Test func noNameLeavesTheMac() {
        let text = sent(
            deed(.trashed, "Toy videosi.mov", ["~/Movies/Aziza va Bobur/Toy videosi.mov"]),
            deed(.erased, "Toy videosi.mov", ["~/Movies/Aziza va Bobur/Toy videosi.mov"]),
            deed(.trashed, "mijoz-bank", kind: "project", ["~/Projects/mijoz-bank"]),
            deed(.trashed, "Sirli", kind: "application", ["/Applications/Sirli.app", "~/Library/Application Support/uz.sirli.ilova"], app: "uz.sirli.ilova"),
            deed(.closed, "Sirli", kind: nil),
            deed(.trashed, "Hisobot 2026.docx", ["/Volumes/Aziza disk/Hisobot 2026.docx"], trouble: .noPermission))
        for name in ["Toy", "Aziza", "Bobur", "mijoz", "bank", "Sirli", "sirli", "Hisobot", "2026.docx"] { #expect(!text.contains(name), "\(name) in\n\(text)") }
        // The film can still be followed from one line to the next, and its sort is known.
        let lines = text.split(separator: "\n")
        #expect(lines.count == 6 && lines[0].contains(".mov") && lines[0].split(separator: "\"")[1] == lines[1].split(separator: "\"")[1])
        #expect(lines[5].contains("trashed-failed") && lines[5].contains("error=noPermission"))
    }
    @Test func appsAnybodyCanGetKeepTheirNames() throws {
        let chrome = try #require(PublicApps.known.app("com.google.Chrome"))
        let text = sent(deed(.trashed, chrome.name, kind: "application", ["/Applications/Google Chrome.app", "~/Library/Caches/com.google.Chrome", "~/Library/Application Support/Google/Chrome/Aziza"], app: "com.google.Chrome"))
        #expect(text.contains("app=com.google.Chrome") && text.contains("~/Library/Caches/com.google.Chrome") && !text.contains("Aziza"), "\(text)")
        // In a folder of their own even that is a name.
        let own = sent(deed(.trashed, "Figma", ["~/Documents/Figma/Zoom"]))
        #expect(!own.contains("Figma") && !own.contains("Zoom") && own.contains("~/Documents/"))
    }
    @Test func whatThePersonReadIsNotSent() {
        var d = deed(.trashed, "a", ["~/a"])
        d.trouble = .init(code: "FreezeError.x", words: "\"Aziza\" oçiq", numbers: ["NSCocoaErrorDomain 513", "Aziza ning fayli «maxfiy»"])
        d.details = ["way asked", "Азиза", "/Users/aziza"]
        let text = sent(d)
        #expect(!text.contains("Aziza") && !text.contains("aziza") && !text.contains("Азиза") && text.contains("NSCocoaErrorDomain 513") && text.contains("way asked"), "\(text)")
    }
    @Test func onlyTheNewestOfThirtyDaysGo() {
        let now = Date.now
        #expect(JournalText([deed(.trashed, at: now.addingTimeInterval(-31 * 86_400)), deed(.erased, at: now)], now: now).count == 1)
        let many = JournalText((0..<5000).map { deed(.trashed, at: now.addingTimeInterval(Double($0) - 5000), ["~/Movies/\($0)/\($0)/\($0).mov"]) }, now: now)
        #expect(many.text.utf8.count <= JournalText.most && many.count > 500 && many.text.split(separator: "\n").count == many.count)
        #expect(many.text.split(separator: "\n").last?.contains(now.addingTimeInterval(-1).formatted(.iso8601)) == true)
        // What the server lets in.
        #expect(many.text.split(separator: "\n").allSatisfy { $0.wholeMatch(of: /\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ [a-z].*/) != nil })
        #expect(JournalText([]).text.isEmpty)
    }

    // MARK: How the work went

    @Test func aFolderThatDoesNotOpenIsTold() async throws {
        let m = try Mac()
        _ = try m.s.file("Movies/a.mov", bytes: 10); _ = try m.s.file("Movies/Yopiq/b.mov", bytes: 10); _ = try m.s.file("Movies/Yopiq2/c.mov", bytes: 10)
        let closed = ["Yopiq", "Yopiq2"].map { m.w.home.path + "/Movies/" + $0 }
        for c in closed { chmod(c, 0) }
        defer { for c in closed { chmod(c, 0o755) } }
        let unread = Unread(), movies = m.w.home.appending(path: "Movies")
        try Unread.$now.withValue(unread) {
            try TreeWalker.walk(movies) { _ in .go }
            // The other reader comes by the same folders.
            _ = try TreeWalker.measure(movies)
        }
        #expect(unread.words == ["unread 2", "POSIX 13 x2"])
        m.journal.read("large", (1, 10), unread, since: ProcessInfo.processInfo.systemUptime - 12)
        let d = try #require(m.journal.deeds().first), text = sent(d)
        #expect(d.isTechnical && !d.isTrouble && d.kind == "large" && d.count == 1 && d.places?.sorted() == ["~/Movies/Yopiq", "~/Movies/Yopiq2"])
        #expect(text.contains("scanned window 0.26.0 large x1") && text.contains("12s, unread 2, POSIX 13 x2, free ") && !text.contains("Yopiq"), "\(text)")
    }
    @Test func aReadingOfTheWholeDiskTellsItToo() async throws {
        let m = try Mac()
        _ = try m.s.file("Movies/Yopiq/b.mov", bytes: 10)
        let closed = m.w.home.path + "/Movies/Yopiq"
        chmod(closed, 0)
        defer { chmod(closed, 0o755) }
        let unread = Unread()
        _ = try await Unread.$now.withValue(unread) { try await DiskMapScanner(m.w, fullAccess: true).scan(disk: nil) { _ in } }
        #expect(unread.words == ["unread 1", "POSIX 13 x1"])
    }
    @Test func whoeverIsGoneWithoutAnEndIsTold() throws {
        let m = try Mac(), now = Date.now
        func start(_ pid: Int, _ hoursAgo: Double, _ act: Deed.Act = .started) { var d = Deed(act, at: now.addingTimeInterval(-hoursAgo * 3600)); d.details = ["run \(pid)"]; m.journal.write(d) }
        start(11, 50); start(11, 49, .ended)
        start(12, 40)
        start(13, 30); m.journal.write(deed(.crashed, "Cubeam", kind: nil, at: now.addingTimeInterval(-29 * 3600)))
        start(14, 5)
        start(15, 2)
        for _ in 0..<2 { m.journal.opened(["macOS 27.3.0"], now: now, isAlive: { $0 == 15 }, booted: now.addingTimeInterval(-10 * 3600)) }
        let lost = m.journal.deeds().filter { $0.act == .lost && $0.details?.first != "run \(getpid())" }
        // 11 has ended, 13 has crashed and 15 is still there. 12 was gone before the Mac was started anew. What has been told once is not told again.
        #expect(lost.compactMap(\.details?.first) == ["run 12", "run 14"])
        #expect(lost.map { $0.details?.contains("Mac restarted since") } == [true, false])
        #expect(m.journal.deeds().filter { $0.act == .started && $0.details?.last == "macOS 27.3.0" }.count == 2)
    }
    /// On a Mac with too much to do the names of the place may come only after the hang. Then the row waits for them.
    @MainActor @Test func aHangIsWrittenWithItsPlace() async throws {
        let m = try Mac(), watch = HangWatch(m.journal, every: 0.5) { usleep(2_500_000); return MainStack.names($0) }
        // This one never looks before it is over, not even when a busy Mac needs minutes for this test.
        let other = try Mac(), late = HangWatch(other.journal, every: 3600)
        // The loop of the test itself has to come round once before and once after.
        try await Task.sleep(for: .milliseconds(200))
        usleep(3_600_000)
        try await Task.sleep(for: .milliseconds(200))
        for _ in 0..<200 where m.acts.isEmpty || other.acts.isEmpty { try await Task.sleep(for: .milliseconds(50)) }
        withExtendedLifetime((watch, late)) {}
        let d = try #require(m.journal.deeds().first)
        #expect(d.act == .hung && d.isTrouble && d.details?[1] == "over" && ["3s", "4s", "5s"].contains(d.details?.first), "\(String(describing: d.details))")
        #expect(d.details?.contains { $0.contains("+") } == true, "\(String(describing: d.details))")
        #expect(Date.now.timeIntervalSince(d.at) > 2, "the row tells when it hung, not when the names were found")
        let blind = try #require(other.journal.deeds().first), sent = JournalText([blind]).text
        #expect(sent.contains("place unknown: seen too late"), "\(sent)")
    }
    @MainActor @Test func thePlaceOfTheMainThreadIsReadFromAnother() {
        let main = mach_thread_self(), done = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var frames: [String] = []
        Thread { usleep(100_000); frames = MainStack.names(MainStack.addresses(of: main)); done.signal() }.start()
        done.wait()
        #expect(frames.count > 2 && frames.allSatisfy { $0.contains("+") && JournalText.plain($0) != nil }, "\(frames)")
    }
    @Test func whatGoesToTheTrashOnlyAtTheNextStartIsWrittenOnce() throws {
        let m = try Mac(), trash = try #require(m.w.trashOverride), app = trash.appending(path: "Zoom.app")
        try m.s.fm.createDirectory(at: app, withIntermediateDirectories: true)
        let found = Asking.unlisted([app], in: m.w, known: [])
        #expect(found.count == 1 && m.acts == [.trashed] && m.journal.deeds().first?.name == "Zoom")
        #expect(Asking.unlisted([], in: m.w, known: found).isEmpty && m.acts == [.trashed])
    }
    @Test func aReportOfMacOSAboutABusyProgramIsReadOnce() throws {
        let m = try Mac(), now = Date.now, f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS Z"
        let text = """
        Date/Time:        \(f.string(from: now.addingTimeInterval(-7200)))
        Incident Identifier: \(UUID().uuidString)

        Command:          Cubeam
        Path:             /Users/aziza/Cubeam.app/Contents/MacOS/Cubeam
        Identifier:       uz.cubeam.sinov
        Version:          0.25.0 (0.25.0)

        Event:            cpu usage
        CPU used:         90s
        Duration:         165.55s

        Heaviest stack for the target process:
          12  start_wqthread + 8 (libsystem_pthread.dylib + 7068) [0x19b6f0d40]
          12  static Aziza.look() + 0 (Cubeam + 5815776) [0x1034b3de0]
          5   getattrlistbulk + 8 (libsystem_kernel.dylib + 17588) [0x1975984b4]

        Powerstats for:   Cubeam [65850]
        """
        let folder = m.w.library.appending(path: "Logs/DiagnosticReports")
        try m.s.fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appending(path: "Cubeam_2026-12-29.cpu_resource.diag"))
        for _ in 0..<2 { m.journal.noteBusy(in: m.w, id: "uz.cubeam.sinov", app: URL(filePath: "/Users/aziza/Cubeam.app"), now: now) }
        let all = m.journal.deeds()
        #expect(all.count == 1 && all.first?.details?.dropFirst() == ["version 0.25.0", "cpu usage", "for 165.55s", "processor 90s", "libsystem_kernel.dylib+17588", "Cubeam+5815776", "libsystem_pthread.dylib+7068"], "\(all.first?.details ?? [])")
        #expect(all.first?.version == "0.25.0")
        // Whoever has forgotten everything does not find old reports again.
        m.journal.clear()
        m.journal.noteBusy(in: m.w, id: "uz.cubeam.sinov", app: URL(filePath: "/Users/aziza/Cubeam.app"), now: now)
        #expect(m.journal.deeds().isEmpty)
        m.journal.write(deed(.trashed, "keyin"))
        #expect(m.acts == [.trashed])
    }
    @Test func theMacIsTheFirstLineAndTechnicalLinesGiveWay() {
        let now = Date.now, state = ["macOS 27.3.0", "MacBookPro18,1", "free 31200MB of 494384MB", "full access missing", "language uz", "Азиза"]
        let many = (0..<3000).map { i in var d = deed(.scanned, "", kind: "junk", at: now.addingTimeInterval(Double(i) - 3000)); d.details = ["12s"]; return d }
        let text = JournalText([deed(.trashed, at: now.addingTimeInterval(-4000), ["~/Movies/a.mov"])] + many, version: "0.26.0", state: state, now: now), lines = text.text.split(separator: "\n")
        #expect(lines[0].hasSuffix(" now 0.26.0 [macOS 27.3.0, MacBookPro18,1, free 31200MB of 494384MB, full access missing, language uz]"))
        #expect(text.text.utf8.count <= JournalText.most && text.count == lines.count - 1 && lines[1].contains(" trashed "))
        #expect(lines.allSatisfy { $0.wholeMatch(of: /\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ [a-z].*/) != nil })
        #expect(JournalText([], state: state).text.isEmpty)
        let here = Journal.state(access: .missing, home: FileManager.default.homeDirectoryForCurrentUser)
        #expect(here.count == 7 && here.allSatisfy { JournalText.plain($0) != nil }, "\(here)")
    }
}
