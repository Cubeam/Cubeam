import Foundation
import SQLite3
import Testing
@testable import CubeamCore

/// The memory of a program goes in a row of its own, and only there. What a person made never gets into it, and what another program put there stays.
@Suite struct OriginInnerTests {
    static let id = "com.fakemaker.fakestudio", place = "Library/Application Support/\(id)", day = 86_400.0

    private func put(_ s: Sandbox, _ path: String, _ data: Data) throws {
        let url = s.workspace.home.appending(path: path)
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try data.write(to: url)
    }
    private func put(_ s: Sandbox, _ path: String, _ text: String) throws { try put(s, path, Data(text.utf8)) }
    /// A real one with these tables. `isFresh`: nothing of it has reached the file itself yet.
    private func base(_ s: Sandbox, _ path: String, _ tables: [String], isFresh: Bool = false) throws {
        let url = s.workspace.home.appending(path: path), at = isFresh ? s.root.appending(path: "tmp-" + UUID().uuidString) : url
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var db: OpaquePointer?
        #expect(sqlite3_open(at.path, &db) == SQLITE_OK)
        if isFresh { sqlite3_exec(db, "PRAGMA journal_mode=WAL; PRAGMA wal_autocheckpoint=0", nil, nil, nil) }
        for t in tables { #expect(sqlite3_exec(db, "CREATE TABLE \"\(t)\" (id INTEGER, body TEXT); INSERT INTO \"\(t)\" VALUES (1, 'salom')", nil, nil, nil) == SQLITE_OK) }
        if isFresh { for end in ["", "-wal", "-shm"] { try s.fm.copyItem(atPath: at.path + end, toPath: url.path + end) } }
        sqlite3_close(db)
    }
    private func app(_ s: Sandbox, _ name: String, _ id: String, _ more: [String: String] = [:]) throws {
        let url = s.root.appending(path: "Applications/\(name).app/Contents")
        try s.fm.createDirectory(at: url.appending(path: "MacOS"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": name].merging(more) { a, _ in a }, format: .xml, options: 0).write(to: url.appending(path: "Info.plist"))
        try Data("#!/bin/sh".utf8).write(to: url.appending(path: "MacOS/\(name)"))
    }
    private func age(_ s: Sandbox) throws {
        let all = s.fm.enumerator(at: s.workspace.home, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }
        for (n, url) in all.reversed().enumerated() { let at = Date(timeIntervalSinceNow: -40 * Self.day + Double(n % 7) * 600); try s.fm.setAttributes([.creationDate: at, .modificationDate: at], ofItemAtPath: url.path) }
    }
    private func apps(_ s: Sandbox) async throws -> [InstalledApp] { try await AppScanner(s.workspace, runningApps: []).scan { _ in } }
    private func exists(_ s: Sandbox, _ path: String) -> Bool { s.exists(s.workspace.home.appending(path: path)) }

    /// Profile, history, sign-ins and bases a program keeps for itself.
    static let memory = ["User Data/Default/Login Data", "User Data/Default/History", "User Data/Default/Bookmarks", "User Data/Default/Local Storage/leveldb/000005.ldb", "User Data/Default/IndexedDB/https_mail.example.com_0.indexeddb.leveldb/000005.ldb",
                         "User Data/Default/Service Worker/CacheStorage/a/1", "sentry/scope_v3.json", "telemetry-state.json", "chatdb.sqlite", "globalStorage/state.vscdb", "fresh/state.db", "fresh/state.db-wal"].map { "\(place)/\($0)" }
    /// Made by the person, in places and under names that sound like the program's own.
    static let work = ["User Data/Default/IndexedDB/file__0.indexeddb.leveldb/000005.ldb", "User Data/Default/IndexedDB/app_studio_0.indexeddb.blob/1/00/1", "User Data/Default/Sync Data/Diplom.docx", "User Data/Default/BraveWallet/Brave Wallet Storage/000003.log",
                       "storage/state.sqlite", "storage/cards.sqlite", "History/Shartnoma.txt", "state/Yangi loyiha.json", "storage/insomnia.Project.db", "Recordings/session-2.json", "messages/export.csv", "playlists/index.json", "Autosave/state.dat", "sessions/2026-lesson.db", "User/History/-4cd1f/entries.json", "User/History/-4cd1f/d5Fg.json", "scratch/a1/package.json", "scratch/a1/config/app.json", "scratch/a1/res/layout/state.xml", "db/main.sqlite"].map { "\(place)/\($0)" }
    private func town(isHere: Bool) throws -> Sandbox {
        let s = try Sandbox()
        for x in Self.memory + Self.work where ![".sqlite", ".vscdb", "state.db", "state.db-wal"].contains(where: x.hasSuffix) { try put(s, x, x.hasSuffix("entries.json") ? #"{"version":1,"resource":"file:///Users/ali/ish/app.json","entries":[]}"# : "x \(x)") }
        for x in ["User Data/Local State", "User Data/Default/Preferences", "User Data/Default/Cookies", "User Data/Default/GPUCache/data_0", "User Data/Default/Session Storage/000004.log"] { try put(s, "\(Self.place)/\(x)", "x") }
        try base(s, "\(Self.place)/chatdb.sqlite", ["messages", "conversations", "sqlx_migrations"])
        try base(s, "\(Self.place)/globalStorage/state.vscdb", ["ItemTable"])
        try base(s, "\(Self.place)/fresh/state.db", ["events", "sessions"], isFresh: true)
        // The names of the files are the program's, the tables tell what is in them.
        try base(s, "\(Self.place)/storage/state.sqlite", ["meta", "events", "notes"]); try base(s, "\(Self.place)/storage/cards.sqlite", ["meta"]); try base(s, "\(Self.place)/db/main.sqlite", ["items", "meta", "settings"])
        try put(s, "Library/Caches/\(Self.id)/Cache.db", "x"); try put(s, "Library/HTTPStorages/\(Self.id)/httpstorages.sqlite", "x")
        try app(s, "Other", "net.othermaker.other"); try put(s, "Library/Caches/net.othermaker.other/Cache.db", "x")
        if isHere { try app(s, "Fakestudio", Self.id) }
        try age(s); return s
    }

    @Test(arguments: [true, false]) func theMemoryHasARowOfItsOwn(isHere: Bool) async throws {
        let s = try town(isHere: isHere), all = Self.memory + Self.work
        let before = all.map { s.fm.contents(atPath: s.workspace.home.appending(path: $0).path) }
        let app = try #require(try await apps(s).first { $0.bundleID == Self.id }), rows = app.leftovers.filter { if case .trace(let t) = $0.kind { t.sort == .inner } else { false } }, row = try #require(rows.first)
        #expect(rows.count == 1 && row.verdict == .review && !row.preselected && app.isGone == !isHere)
        func covers(_ i: CleanItem, _ x: String) -> Bool { i.places.contains { s.workspace.home.appending(path: x).path.isAt($0) } }
        for x in Self.memory { #expect(covers(row, x), "not in the row: \(x)") }
        for x in all { #expect(!([app.app] + app.leftovers.filter { !$0.mayBeYours }).contains { $0.id != row.id && covers($0, x) }, "in another row: \(x)") }
        for x in Self.work { #expect(!covers(row, x), "the person's: \(x)") }
        // Only through the Trash, and never by the one yes that erases caches.
        #expect(!row.comesBack && !s.remover().comesBack(row))
        #expect(isHere ? row.goesOnlyWith == Self.id && !row.needsOwnTick && app.parts.contains(row) : row.needsOwnTick && !app.parts.contains(row) && app.parts == [app.app])
        // While the app stands there it keeps its memory, whatever was ticked.
        if isHere { await #expect(throws: SafetyError.changedSinceScan(Trace.onlyWithItsApp)) { try await s.remover().moveToTrash(row) } }
        // Theirs has a row that waits for their own hand.
        #expect(app.yours.map { $0.needsOwnTick && !app.parts.contains($0) } == true)
        var removed: [Removed] = []
        for i in [app.app] + app.leftovers where !i.mayBeYours { let r = try await s.remover().moveToTrash(i); #expect(r.refused == nil, "\(i.name) \(r.refused?.item.places ?? [])"); removed.append(r) }
        #expect(try removed.allSatisfy { try !s.remover().eraseAtOnce($0) } && removed.allSatisfy(\.isThere))
        for x in Self.memory { #expect(!exists(s, x), "left behind: \(x)") }
        for (x, b) in zip(all, before) where Self.work.contains(x) { #expect(s.fm.contents(atPath: s.workspace.home.appending(path: x).path) == b, "lost: \(x)") }
        // What held only that is no more, and the folders of everybody are.
        #expect(!exists(s, "\(Self.place)/globalStorage") && !exists(s, "\(Self.place)/fresh") && exists(s, "Library/Caches") && exists(s, "Library/HTTPStorages") && exists(s, "Library/Caches/net.othermaker.other/Cache.db"))
        for r in removed.reversed() { try s.remover().putBack(r) }
        #expect(all.map { s.fm.contents(atPath: s.workspace.home.appending(path: $0).path) } == before)
    }
    /// Found on the virtual Mac on 2026-12-31: Figma's cookies lay in the ticked row, and whoever put the app in again had to sign in anew.
    /// A program with an engine at the top of its folder, as Electron makes them, one in a box and one that lets its engine work among caches.
    static let signIns = ["\(place)/Cookies", "\(place)/Cookies-journal", "\(place)/Trust Tokens", "\(place)/Trust Tokens-journal", "\(place)/Network/Cookies", "\(place)/Network/Cookies-journal", "\(place)/Network/Trust Tokens", "Library/HTTPStorages/\(id)/httpstorages.sqlite",
                          "Library/HTTPStorages/\(id).binarycookies", "Library/Cookies/\(id).binarycookies", "Library/Containers/\(id)/Data/Library/Cookies/Cookies.binarycookies", "Library/Caches/\(id)/EBWebView/Default/Cookies", "Library/Caches/\(id)/EBWebView/Default/Login Data"]
    static let passing = ["\(place)/Local State", "\(place)/Preferences", "\(place)/Session Storage/000004.log", "\(place)/GPUCache/data_0", "\(place)/Network/Network Persistent State", "\(place)/Network/TransportSecurity", "Library/Caches/\(id)/Cache.db", "Library/Caches/\(id)/EBWebView/Default/Cache/data_0",
                          "Library/Saved Application State/\(id).savedState/windows.plist"]
    @Test(arguments: [true, false]) func signInsAreNeverAmongWhatIsTicked(isHere: Bool) async throws {
        let s = try Sandbox(), all = Self.signIns + Self.passing
        for x in all { try put(s, x, x.hasSuffix("Cookies-journal") ? "" : "x \(x)") }
        try app(s, "Other", "net.othermaker.other")
        if isHere { try app(s, "Fakestudio", Self.id) }
        try age(s)
        let before = all.map { s.fm.contents(atPath: s.workspace.home.appending(path: $0).path) }
        let app = try #require(try await apps(s).first { $0.bundleID == Self.id }), rows = [app.app] + app.leftovers, row = try #require(rows.first { if case .trace(let t) = $0.kind { t.sort == .inner } else { false } })
        #expect(app.isGone == !isHere && !row.preselected)
        func covers(_ i: CleanItem, _ x: String) -> Bool { i.places.contains { s.workspace.home.appending(path: x).path.isAt($0) } }
        for x in Self.signIns { #expect(covers(row, x) && !rows.contains { $0.id != row.id && covers($0, x) }, "not in the row of its own: \(x)") }
        for x in Self.passing { #expect(!covers(row, x) && rows.contains { covers($0, x) }, "not where it was: \(x)") }
        var removed: [Removed] = []
        // What is ticked by itself: of one that is gone only the rest, of one that is here all of it.
        for i in app.parts { let r = try await s.remover().moveToTrash(i); #expect(r.refused == nil, "\(i.name) \(r.refused?.item.places ?? [])"); removed.append(r) }
        for x in Self.passing { #expect(!exists(s, x), "left behind: \(x)") }
        for x in Self.signIns { #expect(exists(s, x) == !isHere, "\(x)") }
        if !isHere { let r = try await s.remover().moveToTrash(row); #expect(r.refused == nil, "\(r.refused?.item.places ?? [])"); removed.append(r) }
        for x in Self.signIns { #expect(!exists(s, x), "left behind: \(x)") }
        for r in removed.reversed() { try s.remover().putBack(r) }
        #expect(all.map { s.fm.contents(atPath: s.workspace.home.appending(path: $0).path) } == before)
    }
    /// Seen on the virtual Mac on 2026-12-31: the empty `Cookies-journal` went with the ticked row and `Cookies` stayed. A database and what SQLite keeps beside it are one thing.
    @Test(arguments: [true, false]) func aBaseAndItsJournalAreNeverParted(isHere: Bool) async throws {
        let s = try Sandbox(), p = Self.place
        let pairs = ["\(p)/Cookies": ["-journal": ""], "\(p)/Trust Tokens": ["-journal": ""], "\(p)/History": ["-journal": ""], "\(p)/Network/Cookies": ["-journal": "yangi", "-wal": "yangi"], "\(p)/Network/Trust Tokens": ["-journal": ""], "\(p)/chatdb.sqlite": ["-wal": "", "-shm": ""], "Library/HTTPStorages/\(Self.id)/httpstorages.sqlite": ["-wal": "yangi", "-shm": ""]]
        let rest = ["\(p)/Local State", "\(p)/GPUCache/data_0", "\(p)/Network/TransportSecurity", "Library/Caches/\(Self.id)/Cache.db", "Library/Saved Application State/\(Self.id).savedState/windows.plist", "Library/Containers/\(Self.id)/Data/Library/Caches/a/1"], alone = ["\(p)/Reporting and NEL-journal", "\(p)/Network/Reporting and NEL-journal", "\(p)/yolgiz.db-wal"]
        for (x, beside) in pairs { if !x.hasSuffix("chatdb.sqlite") { try put(s, x, "x") } else { try base(s, x, ["messages", "conversations"]) }; for (end, text) in beside { try put(s, x + end, text) } }
        for x in rest { try put(s, x, "x") }
        for x in alone { try put(s, x, "") }
        try app(s, "Other", "net.othermaker.other")
        if isHere { try app(s, "Fakestudio", Self.id) }
        try age(s)
        let all = pairs.flatMap { x, beside in [x] + beside.keys.map { x + $0 } } + rest + alone, before = all.map { s.fm.contents(atPath: s.workspace.home.appending(path: $0).path) }
        let app = try #require(try await apps(s).first { $0.bundleID == Self.id }), rows = [app.app] + app.leftovers, places = rows.flatMap(\.places)
        #expect(Set(places).count == places.count, "told twice: \(places.filter { x in places.count { $0 == x } > 1 }.map { ($0 as NSString).lastPathComponent }.sorted())")
        func row(_ x: String) -> [String] { rows.filter { i in i.places.contains { s.workspace.home.appending(path: x).path.isAt($0) } }.map(\.id) }
        for (x, beside) in pairs { for end in beside.keys { #expect(row(x).count == 1 && row(x + end) == row(x), "\(x)\(end)") } }
        var removed: [Removed] = []
        for i in app.parts { let r = try await s.remover().moveToTrash(i); #expect(r.refused == nil, "\(i.name) \(r.refused?.item.places ?? [])"); removed.append(r) }
        for (x, beside) in pairs { for y in [x] + beside.keys.map({ x + $0 }) { #expect(exists(s, y) == !isHere, "\(y)") } }
        for x in rest + alone { #expect(!exists(s, x), "left behind: \(x)") }
        if !isHere { let r = try await s.remover().moveToTrash(try #require(app.leftovers.first { !app.parts.contains($0) })); #expect(r.refused == nil, "\(r.refused?.item.places ?? [])"); removed.append(r) }
        for x in all { #expect(!exists(s, x), "left behind: \(x)") }
        for r in removed.reversed() { try s.remover().putBack(r) }
        #expect(all.map { s.fm.contents(atPath: s.workspace.home.appending(path: $0).path) } == before)
    }
    /// The rest of a gone app went last month. Its memory is told by itself, and pressing the row is the tick of its own.
    @Test func onlyTheMemoryIsLeft() async throws {
        let s = try town(isHere: true), memory = s.root.appending(path: "facts.json")
        func look() async throws -> InstalledApp { try #require(try await AppScanner(s.workspace, runningApps: [], memory: memory).scan { _ in }.first { $0.bundleID == Self.id }) }
        #expect(try await !look().isGone)
        try s.fm.removeItem(at: s.root.appending(path: "Applications/Fakestudio.app")); try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3600)], ofItemAtPath: s.root.appending(path: "Applications").path)
        // What was seen while it was here tells whose all of this is, although hardly anything bears its name now.
        let app = try await look(); #expect(app.isGone)
        _ = try await s.remover().moveToTrash(app.app)
        let later = try await look()
        #expect(later.isGone && later.isOnlyMemory && later.leftovers.allSatisfy(\.mayBeYours) && later.parts.isEmpty && !later.app.preselected && later.app.name == app.app.name)
        // The assistant that looks for room proposes the rest, and never this.
        var f = Finding.Source(home: s.workspace.home); f.apps = [app]; #expect(Choice.of(f, now: .now).map(\.items) == [[app.app]])
        f.apps = [later]; #expect(Choice.of(f, now: .now).isEmpty)
        let went = try await s.remover().moveToTrash(later.app)
        #expect(went.refused == nil && Self.memory.allSatisfy { !exists(s, $0) } && Self.work.allSatisfy { exists(s, $0) })
        // What may be theirs still has its row then, as long as Cubeam remembers the app.
        let last = try await look()
        #expect(last.isGone && last.app.mayBeYours && last.app.needsOwnTick && last.parts.isEmpty)
    }
    /// A note came into the base after the list was made: the base stays, and the entries beside it stay with it.
    @Test func aBaseGoesWholeOrNotAtAll() async throws {
        let s = try town(isHere: false), app = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(app.leftovers.first)
        try s.fm.removeItem(at: s.workspace.home.appending(path: "\(Self.place)/fresh")); try base(s, "\(Self.place)/fresh/state.db", ["events", "notes"], isFresh: true)
        let went = try await s.remover().moveToTrash(row), refused = try #require(went.refused)
        #expect(refused.item.places.allSatisfy { $0.contains("/fresh") } && ["", "-wal"].allSatisfy { exists(s, "\(Self.place)/fresh/state.db" + $0) })
    }

    /// Found on 2026-12-27: with Brave went the note through which Bitwarden talks with it, and Bitwarden stayed.
    @Test(arguments: [true, false]) func whatAnotherProgramPutThereStays(isHere: Bool) async throws {
        let s = try town(isHere: isHere), inside = s.root.appending(path: "Applications/Other.app/Contents/MacOS/Other").path
        let guests = ["User Data/NativeMessagingHosts/net.othermaker.other.json", "User Data/NativeMessagingHosts/keys.json"].map { "\(Self.place)/\($0)" }
        for x in guests { try put(s, x, #"{"name":"x","type":"stdio","path":"\#(inside)"}"#) }
        let own = "\(Self.place)/User Data/NativeMessagingHosts/\(Self.id).helper.json", lost = "\(Self.place)/User Data/NativeMessagingHosts/com.nobody.here.json"
        for x in [own, lost] { try put(s, x, #"{"name":"x","type":"stdio","path":"/Applications/Nobody.app/x"}"#) }
        try age(s)
        let app = try #require(try await apps(s).first { $0.bundleID == Self.id })
        #expect(!app.leftovers.flatMap(\.places).contains { p in guests.contains { s.workspace.home.appending(path: $0).path.isAt(p) } })
        for i in [app.app] + app.leftovers { _ = try await s.remover().moveToTrash(i) }
        #expect(guests.allSatisfy { exists(s, $0) } && !exists(s, own))
        // A list from before the other one came does not take its note either.
        let folder = s.workspace.home.appending(path: "\(Self.place)/User Data/NativeMessagingHosts").path
        let old = CleanItem(url: URL(filePath: folder), kind: .trace(Trace(Self.id, [folder])), name: "x", group: "Ilovalar", size: 1, verdict: .review)
        if isHere { await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(old) } }
        #expect(guests.allSatisfy { exists(s, $0) })
    }
    /// The marks of macOS tell it where no name does.
    @Test func whoWroteItIsToldByItsMark() {
        let a = Town.app("com.fakemaker.paint", "Fakepaint"), b = Town.other("net.othermaker.other", "Other")
        let judge = OriginJudge(Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77])).facts); _ = judge.rulings()
        #expect(judge.strangers(to: a.id).contains("m2") && !judge.strangers(to: a.id).contains("m1") && !judge.strangers(to: b.id).contains("m2"))
        // What the judge gave to another inside the place of the first is kept out of it.
        let nested = Town.unit("Library/Application Support/\(a.id)", [0, 30, 90], "m1", Town.parts(("net.othermaker.other", [5, 41], "m2"), ("own", [0, 30], "m1")))
        let units = Town.usual(a.id, "m1").filter { !$0.path.hasSuffix("Application Support/\(a.id)") } + [nested] + Town.usual(b.id, "m2", [5, 41, 77]), e = OriginLeaving.errands(OriginJudge(Town([a, b], units).facts), for: [a.id])[0]
        #expect(!e.places.contains { $0.isIts && $0.path == nested.path } || e.trace.guests?.contains(nested.path + "/net.othermaker.other") == true, "\(e.places)")
    }

    // MARK: Words and tables

    @Test func tablesTellWhatABaseIs() {
        typealias Base = InnerData.Base
        #expect(Base.kind(of: ["cookies", "meta"]) == .inner && Base.kind(of: ["ItemTable"]) == .inner && Base.kind(of: ["message", "chat", "handle", "chat_message_join"]) == .mostly)
        for work in [["meta", "notes"], ["ZDOCUMENT", "metadata"], ["projects", "sessions"], ["Sm2Project", "config"], ["songs", "history"], ["recipes"], ["invoice_items", "meta"], ["items", "lists", "meta"], ["items", "meta", "settings"]] { #expect(Base.kind(of: work) != .inner, "\(work)") }
        #expect(Base.kind(of: []) == .unknown && Base.kind(of: ["foo", "bar", "meta"]) == .unknown)
        #expect(InnerData.split("chatSessions-v2.old") == ["chat", "sessions", "session", "old"] && InnerData.split("ZTelemetryDB").contains("ztelemetry"))
    }
    /// A profile of the other kind of browser. Letters fetched by a mail program lie nowhere else.
    @Test func lettersAreNoProfile() async throws {
        let s = try Sandbox(), p = "\(Self.place)/Profiles/ab12.default"
        for x in ["prefs.js", "times.json", "compatibility.ini", "key4.db", "cache2/entries/A1", "storage/default/https+++x.uz/ls/data.sqlite", "Mail/Local Folders/Inbox", "ImapMail/x/Sent"] { try put(s, "\(p)/\(x)", "x \(x)") }
        try age(s)
        let home = s.workspace.home.path, pieces = OriginContents.read(home + "/" + Self.place, owner: .init(team: nil, ids: [Self.id]), home: home).pieces
        func kind(_ x: String) -> OriginContents.Kind? { pieces.first { "\(home)/\(p)/\(x)".isAt($0.path) }?.kind }
        #expect(kind("key4.db") == .inner && kind("cache2/entries/A1") == .renewable && kind("storage/default/https+++x.uz/ls/data.sqlite") == .inner)
        #expect(kind("Mail/Local Folders/Inbox") == .unknown && kind("ImapMail/x/Sent") == .unknown)
    }
    /// The new release an app fetched for itself: half of it is signed, the other half only text. A file changed in it is somebody's.
    @Test func aFetchedReleaseGoesWhole() throws {
        let s = try Sandbox(), home = s.workspace.home.path, release = "\(home)/\(Self.place)/app-0.0.429", core = release + "/modules/core-1/core/index.js"
        try put(s, "\(Self.place)/app-0.0.429/modules/core-1/core/index.js", "main()"); try put(s, "\(Self.place)/app-0.0.429/modules/voice-1/voice/package.json", "{}")
        let code = release + "/modules/voice-1/voice/voice.node"; try s.fm.copyItem(atPath: "/usr/bin/true", toPath: code)
        // Discord's voice brings its models along and writes a log beside them at every start.
        try put(s, "\(Self.place)/app-0.0.429/modules/voice-1/voice/noise.kef", "KRISP"); try put(s, "\(Self.place)/app-0.0.429/modules/voice-1/voice/voice.log", "started")
        try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 3 * Self.day)], ofItemAtPath: release + "/modules/voice-1/voice/voice.log")
        func kinds(_ id: String) -> [OriginContents.Kind] { OriginContents.read(release, owner: .init(team: nil, ids: [id]), home: home).pieces.map(\.kind) }
        #expect(kinds("com.apple.true") == [.renewable] && kinds(Self.id) != [.renewable])
        // Talks end in .log as well, and so do the newest entries of a database: then the folder is no longer one piece that goes.
        let talk = release + "/modules/voice-1/friend.log"; try "10:21 <anna> hello\n10:22 <bob> hi there\n".write(toFile: talk, atomically: true, encoding: .utf8)
        #expect(kinds("com.apple.true") != [.renewable]); try s.fm.removeItem(atPath: talk)
        let base = release + "/modules/store"; try s.fm.createDirectory(atPath: base, withIntermediateDirectories: true); for n in ["CURRENT", "MANIFEST-000001", "000003.log"] { try "x".write(toFile: base + "/" + n, atomically: true, encoding: .utf8) }
        #expect(kinds("com.apple.true") != [.renewable]); try s.fm.removeItem(atPath: base)
        #expect(kinds("com.apple.true") == [.renewable])
        try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 3 * Self.day)], ofItemAtPath: core); #expect(kinds("com.apple.true") != [.renewable])
        try put(s, "\(Self.place)/app-0.0.429/Fake.app/Contents/x.nib", "x"); try s.fm.setAttributes([.modificationDate: Date()], ofItemAtPath: core); #expect(kinds("com.apple.true") == [.renewable])
        try put(s, "\(Self.place)/app-0.0.429/Diplom.docx", "PK"); #expect(kinds("com.apple.true") != [.renewable])
    }
    /// Cleaned once already, a profile is still one; an empty file beside a database that is gone goes with it, and one beside the person's own has the answer of that.
    @Test func whatACleaningLeftOfAProfile() throws {
        let s = try Sandbox(), home = s.workspace.home.path, p = "\(Self.place)/Default"
        for f in ["History", "Login Data", "Web Data", "Favicons"] { try base(s, "\(p)/\(f)", ["zz"]) }
        try put(s, "\(p)/Trust Tokens-journal", ""); try put(s, "\(p)/empty", ""); try put(s, "\(p)/essay", "mine")
        let pieces = OriginContents.read("\(home)/\(Self.place)", owner: .init(team: nil, ids: [Self.id]), home: home).pieces
        func kind(_ x: String) -> OriginContents.Kind? { pieces.first { "\(home)/\(p)/\(x)".isAt($0.path) }?.kind }
        #expect(kind("History") == .inner && kind("Web Data") == .inner && kind("Trust Tokens-journal") == .inner && kind("empty") == .unknown && kind("essay") == .unknown)
    }
    /// Added to a program and to be had from everybody again. Written there by the person, it is not.
    @Test func whatWasDelivered() throws {
        let s = try Sandbox(), home = s.workspace.home.path, plugin = "\(Self.place)/plugins/io.other.subs"
        func kind() -> OriginContents.Kind? { OriginContents.read("\(home)/\(plugin)", owner: .init(team: nil, ids: [Self.id]), home: home).pieces.first { "\(home)/\(plugin)/index.js".isAt($0.path) }?.kind }
        try put(s, "\(plugin)/index.js", "main()"); try put(s, "\(plugin)/README.md", "x"); try put(s, "\(plugin)/Info.json", #"{"name":"subs","ghRepo":"other/subs"}"#)
        #expect(kind() == .inner)
        try put(s, "\(plugin)/Info.json", #"{"name":"subs"}"#); #expect(kind() == .unknown)
        try put(s, "\(plugin)/Info.json", #"{"name":"subs","ghRepo":"other/subs"}"#); #expect(kind() == .inner)
        try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 3 * Self.day)], ofItemAtPath: "\(home)/\(plugin)/index.js"); #expect(kind() == .unknown)
    }
}

/// Two witnesses for an app that is gone: how it was while it was here, and what everybody knows of it.
@Suite struct OriginRememberedTests {
    private let paint = Town.app("com.fakemaker.paint", "Fakepaint"), list = Atlas("com.fakemaker.paint\tFakepaint\tlibrary/application support/colours|.colours\nnotion.fake\tFakenotion\tlibrary/application support/fakenotion")
    private func gone(_ hours: Double, _ program: OriginFacts.Program, _ units: [OriginFacts.Unit], _ more: (inout OriginFacts) -> Void = { _ in }) -> Town {
        Town([], units) { f in f.departed = [.init(program: program, since: f.at.addingTimeInterval(-hours * 3600))]; more(&f) }
    }

    @Test func whatWasHereIsRemembered() throws {
        var old = OriginFacts(); old.home = "/x"; old.programs = [paint, Town.other("net.othermaker.other", "Other")]; old.at = .distantPast
        var now = OriginFacts(); now.home = "/x"; now.at = Date(); now.programs = [old.programs[1]]
        now.remember(old)
        #expect(now.departed?.map(\.program.id) == [paint.id])
        // Read again, and put in again.
        var later = OriginFacts(); later.home = "/x"; later.at = Date(); later.programs = now.programs; later.remember(now); #expect(later.departed?.map(\.program.id) == [paint.id] && later.departed?[0].since == now.departed?[0].since)
        var back = OriginFacts(); back.home = "/x"; back.at = Date(); back.programs = old.programs; back.remember(later); #expect(back.departed == nil || back.departed!.isEmpty)
        // Of another person's home nothing is taken over, and facts written by an older version are still read.
        var other = OriginFacts(); other.home = "/y"; other.remember(old); #expect(other.departed == nil)
        var j = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(now)) as? [String: Any]); j["departed"] = nil
        #expect(try JSONDecoder().decode(OriginFacts.self, from: JSONSerialization.data(withJSONObject: j)).departed == nil)
    }
    /// No three days of waiting: that the app is gone was seen. An update takes ten minutes at most.
    @Test func itsFilesAreKnownAtOnce() {
        let units = Town.usual(paint.id, "m1", [390, 396, 399])
        gone(1, paint, units).check("Library/Application Support/\(paint.id)", "leftover")
        for h in [0.02, 0.1] { gone(h, paint, units).check("Library/Application Support/\(paint.id)", "app:\(paint.id)", "unknown", "kept") }
        // It only stands somewhere else.
        gone(1, paint, units) { $0.elsewhere[paint.id] = "/Volumes/Disk/Fakepaint.app" }.check("Library/Application Support/\(paint.id)", "app:\(paint.id)")
        gone(1, paint, units) { $0.moved = [paint.path!] }.check("Library/Application Support/\(paint.id)", "app:\(paint.id)", "unknown", "kept")
    }
    /// The one that stays has its things beside those of the gone one, and one folder both work in.
    @Test func theOneThatStaysLosesNothing() {
        let draw = Town.app("com.fakemaker.draw", "Fakedraw"), both = "Library/Group Containers/group.com.fakemaker.common"
        var p = paint; p.groups = ["group.com.fakemaker.common"]; var d = draw; d.groups = p.groups
        let t = Town([d], Town.usual(paint.id, "m1") + Town.usual(draw.id, "m2", [5, 41, 77]) + [Town.unit(both, [0, 5], "m2")]) { f in f.departed = [.init(program: p, since: f.at.addingTimeInterval(-9000))] }
        t.check(both, "shared", "app:\(draw.id)", "unknown", "kept"); t.check("Library/Application Support/\(draw.id)", "app:\(draw.id)"); t.check("Library/Application Support/\(paint.id)", "leftover")
    }
    @Test func theListSpeaksForAFolderOfAnotherName() {
        func verdict(_ atlas: Atlas, _ t: Town, _ place: String) -> OriginRuling.Verdict? { OriginJudge(t.facts, atlas: atlas).everything().first { $0.path == Town.home + "/" + place }?.verdict }
        let folder = "Library/Application Support/Colours", units = Town.usual(paint.id, "m1") + [Town.unit(folder, [0, 30, 90], "m1")], t = Town([], units)
        #expect(verdict(list, t, folder) == .leftover)
        // By the list alone, with no trace on this Mac, nothing is told.
        let bare = Town([], [Town.unit(folder, [0, 30])]); #expect(![.leftover, .app].contains(verdict(list, bare, folder)))
        // The app is here, so its folder is.
        #expect(verdict(list, Town([paint], units), folder) == .app)
    }
    /// Firefox and its edition for developers write into one folder, two different apps called Zen into another, and Microsoft's into many. While one of them is here such a folder goes with none.
    @Test(arguments: [("org.mozilla.firefox", "Firefox", "org.mozilla.firefoxdeveloperedition", "Firefox Developer Edition", "Library/Application Support/Firefox"),
                      ("app.zen-browser.zen", "Zen", "net.zenprivacy.zen", "Zen", "Library/Application Support/zen"),
                      ("com.openai.codex", "Codex", "com.openai.sky.cuaservice", "ChatGPT", "Library/Logs/com.openai.codex"),
                      ("com.microsoft.word", "Microsoft Word", "com.microsoft.excel", "Microsoft Excel", "Library/Group Containers/UBF8T346G9.Office"),
                      ("com.microsoft.word", "Microsoft Word", "com.microsoft.unheardof", "Unheard", "Library/Group Containers/UBF8T346G9.Office"),
                      ("com.microsoft.word", "Microsoft Word", "com.microsoft.unheardof", "Unheard", "Library/Application Support/Microsoft")])
    func whatSeveralAppsKeep(_ one: String, _ name: String, _ two: String, _ other: String, _ place: String) {
        let team = Atlas.known.entry(for: [one])?.team ?? "-", isBoth = Atlas.known.entry(for: [two])?.places.contains(place.lowercased()) == true
        let a = Town.app(one, name, team: team), b = Town.app(two, other, team: team == "UBF8T346G9" ? team : "CCCCCCCCCC")
        let units = Town.usual(one, "m1") + Town.usual(two, "m2", [5, 41, 77]) + [Town.unit(place, [0, 5, 30, 90], "m1", Town.parts(("Inner", [0, 30], "m1"), ("inner.ini", [0, 5, 90], "m1")))]
        let all = [place, place + "/Inner", place + "/inner.ini"], stays = ["shared", "mixed", "kept", "unknown"]
        for x in all { Town([a, b], units).check(x, stays) }
        for (p, q) in isBoth ? [(a, b), (b, a)] : [(a, b)] {
            // Seen here before, and known by its traces only.
            for t in [Town([q], units) { f in f.departed = [.init(program: p, since: f.at.addingTimeInterval(-9000))] }, Town([q], units)] {
                for x in all { t.check(x, stays + ["app:\(q.id)"]) }
                for f in Town.usualPlaces { t.check("Library/\(f)/\(q.id)", "app:\(q.id)") }
            }
        }
        // Nobody else is here: the list and the marks tell whose it was.
        let alone = Town.usual(one, "m1") + [Town.unit(place, [0, 30, 90], "m1")]
        Town([], alone).check(place, "leftover"); Town([a], alone).check(place, "app:\(one)")
    }
    /// The Chrome that test tools bring along, the updater of Chrome, the shortcuts Drive makes and the emulator among the tools of Android Studio are no apps that keep the folder too.
    @Test func helpersKeepNothing() {
        let chrome = Town.app("com.google.chrome", "Google Chrome", team: "EQHXZ8M8AV"), drive = Town.app("com.google.drivefs", "Google Drive", team: "EQHXZ8M8AV"), studio = Town.app("com.google.android.studio", "Android Studio", team: "EQHXZ8M8AV")
        let docs = Town.app("com.google.drivefs.shortcuts.docs", "Google Docs", team: "EQHXZ8M8AV"), folder = "Library/Application Support/Google", sdk = "Library/Android/sdk"
        let units = Town.usual(chrome.id, "m1") + Town.usual("com.google.chrome.for.testing", "m2", [5, 41, 77]) + Town.usual(drive.id, "m3", [7, 50, 60]) + Town.usual(studio.id, "m4", [9, 52, 63])
            + [Town.unit(folder, [0, 5], "m1", Town.parts(("Chrome", [0, 30, 90], "m1"), ("Chrome for Testing", [5, 41, 77], "m2"), ("DriveFS", [7, 50, 60], "m3"))), Town.unit(sdk, [9, 52, 63], "m4"), Town.unit("Library/Preferences/com.android.Emulator.plist", [52], file: true)]
        let helpers = ["com.google.chrome.for.testing": "\(Town.home)/Library/Caches/ms-playwright/chromium-1/Google Chrome for Testing.app", "com.google.googleupdater": "\(Town.home)/\(folder)/GoogleUpdater/1/GoogleUpdater.app",
                       "com.android.emulator": "\(Town.home)/\(sdk)/emulator/qemu/Emulator.app"]
        let all = Town([chrome, drive, docs, studio], units) { $0.elsewhere = helpers }
        for (p, place) in [(chrome, folder + "/Chrome"), (drive, folder + "/DriveFS"), (studio, sdk)] {
            all.check(place, "app:\(p.id)")
            Town([chrome, drive, docs, studio].filter { $0.id != p.id }, units) { f in f.elsewhere = helpers; f.departed = [.init(program: p, since: f.at.addingTimeInterval(-9000))] }.check(place, "leftover")
        }
        // Known by its settings alone, an edition may still lie on a disk that is not here.
        let fox = Town.app("org.mozilla.firefox", "Firefox", team: "43AQ936H96"), nightly = Town.unit("Library/Preferences/org.mozilla.nightly.plist", [52], file: true), place = "Library/Application Support/Firefox"
        for (more, says) in [([], "app:\(fox.id)"), ([nightly], "shared")] { Town([fox], Town.usual(fox.id, "m1") + [Town.unit(place, [0, 30, 90], "m1")] + more).check(place, says) }
        // Another edition is an app like the first, wherever the person put it.
        for (id, path) in [("com.google.chrome.canary", "\(Town.home)/Downloads/Google Chrome Canary.app"), ("com.google.chrome.unheardof", "/Applications/Google Chrome Unheard.app")] {
            for t in [Town([chrome], units) { $0.elsewhere = [id: path] }, Town([chrome, Town.app(id, String((path as NSString).lastPathComponent.dropLast(4)), team: "EQHXZ8M8AV", path: path)], units)] where !(path.hasPrefix("/Applications") && t.facts.elsewhere.count == 1) {
                t.check(folder + "/Chrome", "shared", "mixed", "kept", "unknown")
            }
        }
    }
    /// The end of "com.fakemaker.neo.RunCat" looks like the six signs macOS adds to some files. Taken for them, the things of an app that is here were left by "com.fakemaker.neo".
    @Test func aNameThatEndsLikeSixSigns() {
        for id in ["com.fakemaker.neo.RunCat", "org.fakemaker.macos.fake9x"] {
            let app = Town.app(id.lowercased(), "Zoo", team: "CCCCCCCCCC"), t = Town([app], Town.usual(id, "m1"))
            for f in Town.usualPlaces { t.check("Library/\(f)/\(id)", "app:\(app.id)") }
            t.check("Library/Preferences/\(id).plist", "app:\(app.id)")
        }
        #expect(InnerName.core("com.fakemaker.neo.RunCat.A1b2C3.plist") == "com.fakemaker.neo.runcat" && InnerName.core("com.fakemaker.neo.RunCat.plist") { $0 == "com.fakemaker.neo.runcat" } == "com.fakemaker.neo.runcat")
    }
    /// Of a maker's folder an app takes what bears its own name, whoever else works there.
    @Test func itsOwnPartOfAFolderOfSeveral() {
        let list = Atlas("com.fakemaker.paint\tFakepaint\tLibrary/Application Support/Fakemaker\t\ncom.fakemaker.draw\tFakedraw\tLibrary/Application Support/Fakemaker\t"), folder = "Library/Application Support/Fakemaker"
        let t = Town([Town.app("com.fakemaker.draw", "Fakedraw")], Town.usual(paint.id, "m1") + Town.usual("com.fakemaker.draw", "m2", [5, 41, 77]) + [Town.unit(folder, [0, 5], "m1", Town.parts(("Fakepaint", [0, 30, 90], "m1"), ("Fakedraw", [5, 41, 77], "m2"), ("common.db", [0, 30, 90], "m1")))])
        let all = OriginJudge(t.facts, atlas: list).everything(); func verdict(_ p: String) -> OriginRuling.Verdict? { all.first { $0.path == Town.home + "/" + p }?.verdict }
        #expect(verdict(folder) == .mixed && verdict(folder + "/Fakepaint") == .leftover && verdict(folder + "/Fakedraw") == .app && verdict(folder + "/common.db") != .leftover)
    }
    @Test func theListItself() {
        #expect(Atlas("").entry(for: ["com.fakemaker.paint"]) == nil && Atlas("bad line\n\n").entry(for: ["x.y"]) == nil)
        #expect(list.entry(for: ["com.fakemaker.paint.helper"])?.names == ["Fakepaint"] && list.entry(for: ["com.fakemaker"]) == nil)
        #expect(list.has(["library/caches/fake*"], "library/caches/fakepaint") && !list.has(["library/caches/fake*"], "library/caches/fakepaint/x") && !list.has(["library/caches/fake"], "library/caches/fakepaint"))
        // "Telegram*" does not reach the folder of Telegram Desktop, which is somebody else's.
        #expect(!list.has(["library/application support/fake*"], "library/application support/fakenotion"))
        // The one that ships: every place lies where Cubeam looks at all, and none is a folder of everybody's.
        let all = AtlasText.all.split(separator: "\n").map { $0.split(separator: "\t", omittingEmptySubsequences: false) }
        #expect(all.count > 4000 && all.allSatisfy { $0.count == 4 && ($0[3].isEmpty || $0[3].wholeMatch(of: /[A-Z0-9]{10}/) != nil) })
        for p in all.flatMap({ $0[2].split(separator: "|") }) { let c = p.lowercased().split(separator: "/"); #expect(!p.contains("..") && !p.hasPrefix("/") && (c.count > 1 || c.first?.hasPrefix(".") == true) && !(c.count == 2 && c[0] == "library" && ["application support", "caches", "preferences", "containers", "group containers", "logs"].contains(c[1])), "\(p)") }
        // An inner name leads to one app. The parts that many are built with, and the helper that an installer only stops, lead to none.
        let ids = all.flatMap { $0[0].split(separator: ",") }; #expect(Set(ids).count == ids.count)
        for i in ["com.tcltk.tcllibrary", "org.sparkle-project.sparkle", "org.nixos.nix-daemon"] { #expect(Atlas.known.entry(for: [i]) == nil, "\(i)") }
        // Apps that come with an installer, and one that others name too.
        for (i, name) in [("com.microsoft.vscode", "Visual Studio Code"), ("com.microsoft.word", "Microsoft Word"), ("com.microsoft.autoupdate2", "Microsoft AutoUpdate"), ("us.zoom.xos", "zoom.us"), ("com.google.drivefs", "Google Drive"), ("blockbench", "Blockbench")] {
            let e = Atlas.known.entry(for: [i]); #expect(e?.names.first == name && e?.team != nil, "\(i)")
        }
    }
    /// A copy of the app among its own things does not make it be here.
    @Test func itsOwnCopyGoesWithIt() {
        let units = Town.usual(paint.id, "m1"), copy = "\(Town.home)/Library/Application Support/\(paint.id)/0.0.3/Fakepaint.app"
        gone(1, paint, units) { $0.elsewhere[paint.id] = copy }.check("Library/Application Support/\(paint.id)", "leftover")
        gone(1, paint, units) { $0.elsewhere[paint.id] = "\(Town.home)/Desktop/Fakepaint.app" }.check("Library/Application Support/\(paint.id)", "app:\(paint.id)")
        // Spotlight finds that copy too: nobody moved the app there.
        #expect(!OwnCode.isOfPerson(copy, home: Town.home) && !OwnCode.isOfPerson("\(Town.home)/.Trash/Fakepaint.app", home: Town.home) && OwnCode.isOfPerson("\(Town.home)/Desktop/Fakepaint.app", home: Town.home))
    }
}
