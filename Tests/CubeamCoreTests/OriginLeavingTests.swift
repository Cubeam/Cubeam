import Foundation
import Testing
@testable import CubeamCore

extension Trace {
    /// A made-up one, for tests.
    init(_ id: String, _ places: [String], size: Int64 = 10) { self.init(bundleID: id, sort: .files, isGone: false, team: nil, ids: [id], packages: [], parts: places.map { .init(path: $0, size: size) }) }
}

/// Made-up programs on a made-up Mac, removed for real: what the person made must be there afterwards, byte for byte.
@Suite struct OriginLeavingTests {
    static let id = "com.fakemaker.fakestudio", day = 86_400.0

    /// Everything a person can lose, each in the place where programs really keep such things. The last ones lie where nobody would look for them.
    static let persons: [(what: String, path: String, text: String)] = [
        ("project", "Library/Application Support/\(id)/Library/Users/guest/Projects/Tatil filmi/Project.db", "SQLite format 3 kadrlar"),
        ("database", "Library/Application Support/\(id)/data/mijozlar.sqlite", "SQLite format 3 mijozlar"),
        ("newest entries of a database", "Library/Application Support/\(id)/Store/000003.log", "yangi yozuv"),
        ("export", "Library/Application Support/\(id)/Exports/hisobot.csv", "a;b;c"),
        ("saved game", "Library/Application Support/\(id)/Saves/slot1.sav", "level 14"),
        ("saved game without a folder of its own", "Library/Application Support/\(id)/profile0.dat", "level 15"),
        ("plugin of another maker", "Library/Application Support/\(id)/Plug-Ins/Chorus.bundle/Contents/MacOS/Chorus", "code of somebody else"),
        ("template", "Library/Application Support/\(id)/Templates/Shartnoma.tpl", "Biz, quyida imzo chekuvchilar"),
        ("licence in a file", "Library/Application Support/\(id)/license.lic", "AAAA-BBBB-CCCC"),
        ("licence among settings", "Library/Application Support/\(id)/settings.json", #"{"theme":"dark","licenseKey":"AAAA-BBBB-CCCC-DDDD"}"#),
        ("licence in the preferences", "Library/Preferences/\(id).pro.plist", #"<?xml version="1.0"?><plist version="1.0"><dict><key>SerialNumber</key><string>AAAA-BBBB-CCCC</string></dict></plist>"#),
        ("talk kept as a log", "Library/Application Support/\(id)/logs/doʻstlar.log", "[12:01] <ali> salom\n[12:02] <vali> salom, ishlar qalay\n[12:03] <ali> yaxshi\n"),
        ("talk of another program", "Library/Logs/\(id)/guruh.txt", "2026-12-01 12:01:00\tali\tsalom\n2026-12-01 12:02:00\tvali\tsalom\n"),
        ("record with a name of its own", "Library/Application Support/\(id)/Tajriba 12 mart.log", "3.14;2.71"),
        ("file waiting to be sent", "Library/Application Support/\(id)/Cache/pending uploads/9f3a", "yuborilmagan rasm"),
        ("work not saved before a crash", "Library/Caches/\(id)/Autosave/1.dat", "yarim yozilgan xat"),
        ("document in a cache", "Library/Caches/\(id)/open/Diplom ishi.docx", "PK diplom"),
        ("key in a cache", "Library/Caches/\(id)/id_rsa", "-----BEGIN PRIVATE KEY-----"),
        ("repository in a cache", "Library/Caches/\(id)/scratch/.git/HEAD", "ref: refs/heads/main"),
        ("page's own store", "Library/Application Support/\(id)/IndexedDB/app_0.indexeddb.leveldb/000005.ldb", "eslatmalar"),
        ("something nobody knows", "Library/Application Support/\(id)/xyz.bin", "????"),
    ]
    static let programs: [String] = [
        "Library/Application Support/\(id)/Cache/data_0", "Library/Application Support/\(id)/Code Cache/js/1", "Library/Application Support/\(id)/GPUCache/data_1", "Library/Application Support/\(id)/logs/main.log",
        "Library/Application Support/\(id)/Session Storage/000004.log", "Library/Application Support/\(id)/window-state.json", "Library/Caches/\(id)/Cache.db", "Library/HTTPStorages/\(id)/httpstorages.sqlite",
        "Library/Preferences/\(id).plist", "Library/Saved Application State/\(id).savedState/windows.plist", "Library/Logs/\(id)/a.txt",
    ]
    static let neighbours: [String] = ["Library/Application Support/net.othermaker.other/a.bin", "Library/Caches/net.othermaker.other/Cache.db", "Library/Preferences/net.othermaker.other.plist", "Library/HTTPStorages/net.othermaker.other/a.sqlite", "Documents/Diplom.docx"]

    private func put(_ s: Sandbox, _ path: String, _ text: String) throws {
        let url = s.workspace.home.appending(path: path)
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(text.utf8).write(to: url)
    }
    private func app(_ s: Sandbox, _ name: String, _ id: String) throws {
        let url = s.root.appending(path: "Applications/\(name).app/Contents")
        try s.fm.createDirectory(at: url.appending(path: "MacOS"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": name], format: .xml, options: 0).write(to: url.appending(path: "Info.plist"))
        try Data("#!/bin/sh".utf8).write(to: url.appending(path: "MacOS/\(name)"))
    }
    /// All of it as if used until a month ago: what changed in the last days would be taken for the work of somebody still here.
    private func age(_ s: Sandbox) throws {
        let all = s.fm.enumerator(at: s.workspace.home, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }
        for (n, url) in all.reversed().enumerated() { let at = Date(timeIntervalSinceNow: (url.path.contains("othermaker") ? -70 : -40) * Self.day + Double(n % 7) * 600); try s.fm.setAttributes([.creationDate: at, .modificationDate: at], ofItemAtPath: url.path) }
    }
    private func town(isHere: Bool) throws -> Sandbox {
        let s = try Sandbox()
        for x in Self.persons { try put(s, x.path, x.text) }
        for x in Self.programs + Self.neighbours { try put(s, x, x.hasSuffix(".plist") ? #"<?xml version="1.0"?><plist version="1.0"><dict><key>theme</key><string>dark</string></dict></plist>"# : x.hasSuffix(".json") ? "{}" : "x \(x)") }
        for x in ["CURRENT", "LOCK", "MANIFEST-000001"] { for d in ["Store", "Session Storage", "IndexedDB/app_0.indexeddb.leveldb"] { try put(s, "Library/Application Support/\(Self.id)/\(d)/\(x)", "x") } }
        try app(s, "Other", "net.othermaker.other"); if isHere { try app(s, "Fakestudio", Self.id) }
        try age(s); return s
    }
    private func contents(_ s: Sandbox, _ paths: [String]) -> [String: Data?] { Dictionary(uniqueKeysWithValues: paths.map { ($0, s.fm.contents(atPath: s.workspace.home.appending(path: $0).path)) }) }

    @Test(arguments: [true, false]) func onlyWhatComesBackGoes(isHere: Bool) async throws {
        let s = try town(isHere: isHere), kept = Self.persons.map(\.path) + Self.neighbours, before = contents(s, kept + Self.programs)
        let judge = OriginJudge(try await OriginReader(s.workspace).read()), l = try #require(OriginLeaving.of(Self.id, judge: judge)), rows = l.items()
        #expect(l.goes.count >= 6 && !l.stays.isEmpty && l.isGone == !isHere)
        // Few rows, and together they are all that goes.
        #expect(rows.count <= 5 && Set(rows.flatMap(\.places)) == Set(l.goes.map(\.path)) && Set(rows.map(\.id)).count == rows.count)
        var removed: [Removed] = []
        // The app itself goes first: most of the rows only go with it.
        if isHere { try s.fm.removeItem(at: s.root.appending(path: "Applications/Fakestudio.app")) }
        for i in rows { removed.append(try await s.remover().moveToTrash(i)) }
        #expect(removed.allSatisfy { $0.refused == nil })
        for x in Self.persons { #expect(contents(s, [x.path])[x.path] == before[x.path], "lost: \(x.what)") }
        for x in Self.neighbours { #expect(contents(s, [x])[x] == before[x], "taken from another: \(x)") }
        for x in Self.programs { #expect(!s.fm.fileExists(atPath: s.workspace.home.appending(path: x).path), "left behind: \(x)") }
        // Everything that stays is told, so that nobody has to find it by chance.
        for x in Self.persons { let p = s.workspace.home.appending(path: x.path).path; #expect(l.stays.contains { p == $0.path || p.hasPrefix($0.path + "/") }, "not told: \(x.what)") }
        for r in removed.reversed() { try s.remover().putBack(r) }
        #expect(contents(s, kept + Self.programs) == before)
    }
    /// Ten gigabytes of the person's are a row of their own, never ticked and never counted with what goes.
    @Test(arguments: [true, false]) func whatStaysIsToldWithItsReason(isHere: Bool) async throws {
        let s = try town(isHere: isHere), place = "Library/Application Support/\(Self.id)", mb = 1_000_000
        try put(s, place + "/Exports/katta.docx", String(repeating: "a;b;c\n", count: 2 * mb)); try put(s, place + "/xyz.bin", String(repeating: "?", count: 20 * mb)); try age(s)
        let app = try #require(try await apps(s).first { $0.bundleID == Self.id }), told = try #require(app.staying), yours = try #require(app.yours)
        #expect(yours.size >= 30 * Int64(mb) && yours.needsOwnTick && ["/Exports", "/xyz.bin"].allSatisfy { x in yours.places.contains { $0.contains(place + x) } } && app.stays == told.reduce(0) { $0 + $1.size } && app.stays < Staying.least, "\(told)")
        #expect(told.map(\.size) == told.map(\.size).sorted(by: >))
        // It is told, never offered, and not counted with what goes.
        let offered = ([app.app] + app.leftovers).flatMap(\.places)
        #expect(told.allSatisfy { t in !offered.contains { t.path == $0 || t.path.hasPrefix($0 + "/") } } && app.total == app.parts.reduce(0) { $0 + $1.size } + (isHere ? 0 : app.leftovers.filter { $0.needsOwnTick && !$0.mayBeYours }.reduce(0) { $0 + $1.size }))
        // Clones of what stays hold no room of their own.
        for n in 1...5 { #expect(clonefile(s.workspace.home.appending(path: place + "/xyz.bin").path, s.workspace.home.appending(path: place + "/xyz-\(n).bin").path, 0) == 0) }
        try age(s)
        #expect(try await apps(s).first { $0.bundleID == Self.id }?.yours.map { $0.size < 50 * Int64(mb) } == true)
    }
    /// A project made in the folder of a program stays, and then with its libraries, its lock file and its empty files.
    @Test(arguments: [true, false]) func aProjectThatStaysStaysWhole(isHere: Bool) async throws {
        let s = try town(isHere: isHere), place = "Library/Application Support/\(Self.id)/workspaces/film"
        let files = ["package.json": "{}", "yarn.lock": "zod@3.1", "src/index.ts": "export const x = 1", "src/empty.ts": "", "logs/build.log": "ok", "node_modules/zod/package.json": #"{"name":"zod","version":"3.1.0","repository":"https://github.com/colinhacks/zod"}"#,
                     "node_modules/zod/index.js": "module.exports = {}"]
        for (n, text) in files { try put(s, place + "/" + n, text) }
        try age(s)
        let l = try #require(OriginLeaving.of(Self.id, judge: OriginJudge(try await OriginReader(s.workspace).read())))
        let whole = s.workspace.home.appending(path: place).path
        #expect(!l.goes.isEmpty && l.goes.allSatisfy { !$0.path.hasPrefix(whole) }, "\(l.goes.map(\.path).filter { $0.hasPrefix(whole) })")
        #expect(l.stays.contains { whole == $0.path || whole.hasPrefix($0.path + "/") })
    }
    /// A shop of games keeps them, and what was reached in them, in its own folder. Where its own code lies loose beside them, that goes and they stay.
    @Test(arguments: [true, false]) func gamesAndWhatWasReachedInThemStay(isHere: Bool) async throws {
        let s = try town(isHere: isHere), place = "Library/Application Support/\(Self.id)"
        let mine = ["userdata/12/440/remote/slot1.sav", "userdata/12/440/remote/profile.json", "apps/common/Qala/Saves/1.json", "apps/common/Qala/data.pak", "apps/common/Qala/progress.dat"]
        for m in mine { try put(s, place + "/" + m, "level 41 \(m)") }
        try age(s)
        let l = try #require(OriginLeaving.of(Self.id, judge: OriginJudge(try await OriginReader(s.workspace).read())))
        for m in mine { let p = s.workspace.home.appending(path: place + "/" + m).path; #expect(!l.goes.contains { p == $0.path || p.hasPrefix($0.path + "/") }, "\(m)") }
    }
    /// Where somebody else may need the place, that is the reason.
    @Test func whatAnotherMayNeedIsToldSo() async throws {
        let s = try town(isHere: true), place = "Library/Application Support/\(Self.id)"
        try put(s, place + "/Cache/data_9", String(repeating: "x", count: 30_000_000))
        try put(s, "Library/Preferences/net.othermaker.other.helper.plist", #"<?xml version="1.0"?><plist version="1.0"><dict><key>path</key><string>\#(s.workspace.home.path)/\#(place)/Cache</string></dict></plist>"#); try age(s)
        #expect(try await apps(s).first { $0.bundleID == Self.id }?.staying?.first?.why == .shared)
    }
    /// Chrome weighed 0 MB: every start leaves a clone of it behind, and what clones share belongs to none of them alone.
    @Test func anAppAndItsClonesWeighWhatComesBack() async throws {
        let s = try town(isHere: true), own = s.root.appending(path: "Applications/Fakestudio.app/Contents/Resources/engine.bin"), cache = s.workspace.home.appending(path: "Library/Caches/\(Self.id)")
        try s.fm.createDirectory(at: own.deletingLastPathComponent(), withIntermediateDirectories: true); try Data((0..<6_000_000).map { UInt8(truncatingIfNeeded: $0 &* 31 >> 3) }).write(to: own)
        for n in 1...5 { #expect(clonefile(own.path, cache.appending(path: "start-\(n).bin").path, 0) == 0) }
        func weight() async throws -> Int64 { try #require(try await apps(s).first { $0.bundleID == Self.id }).total }
        #expect((6_000_000..<6_500_000).contains(try await weight()))
        // Where somebody else holds the same blocks, they do not come back.
        #expect(clonefile(own.path, s.workspace.home.appending(path: "nusxa.bin").path, 0) == 0)
        #expect(try await weight() < 500_000)
    }
    /// A list that was kept by an older version has no word about it.
    @Test func anOlderListIsStillRead() throws {
        let app = InstalledApp(app: CleanItem(url: URL(filePath: "/Applications/Zz.app"), kind: .application(bundleID: "a.b"), name: "Zz", group: "Ilovalar", size: 1, verdict: .review), leftovers: [], bundleID: "a.b")
        var old = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(app)) as? [String: Any]); old["staying"] = nil
        #expect(try JSONDecoder().decode(InstalledApp.self, from: JSONSerialization.data(withJSONObject: old)).stays == 0)
    }
    /// Between the list and the click the person may save something, or open the program.
    @Test func theLastLookSeesWhatCameSince() async throws {
        let s = try town(isHere: true), judge = OriginJudge(try await OriginReader(s.workspace).read()), l = try #require(OriginLeaving.of(Self.id, judge: judge))
        let files = try #require(l.items().first { $0.places.contains { $0.hasSuffix("/Code Cache") } }), cache = try #require(files.places.first { $0.hasSuffix("/Code Cache") })
        await #expect(throws: SafetyError.appIsRunning) { try await s.remover(running: [Self.id]).moveToTrash(files) }
        #expect(files.places.allSatisfy { s.fm.fileExists(atPath: $0) })
        try put(s, "Library/Application Support/\(Self.id)/Code Cache/Diplom ishi.docx", "PK")
        // Only that place stays, and it is told.
        let went = try await s.remover().moveToTrash(files), refused = try #require(went.refused)
        #expect(refused.item.places == [cache] && !refused.canRetry && s.fm.fileExists(atPath: cache + "/js/1") && s.fm.fileExists(atPath: cache + "/Diplom ishi.docx"))
        #expect(Set(went.item.places) == Set(files.places).subtracting([cache]) && went.item.places.allSatisfy { !s.fm.fileExists(atPath: $0) } && went.item.size == files.size - refused.item.size)
        // Nothing but that place is left of it, so now it is a failure.
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(files) }
        try s.remover().putBack(went)
        #expect(files.places.allSatisfy { s.fm.fileExists(atPath: $0) })
    }
    /// What shows that a browser worked in a folder goes to the Trash first. The small things after it go too, in one row or in several.
    @Test(arguments: [true, false]) func theLastThingsOfABrowserGoToo(isHere: Bool) async throws {
        let s = try town(isHere: isHere), place = "Library/Application Support/\(Self.id)/User Data", bookmarks = place + "/Default/Bookmarks"
        let small = ["Last Version", "Variations", "First Run", "Local State"].map { "\(place)/\($0)" }, large = ["\(place)/Crashpad/completed/1.dmp", "\(place)/Crashpad/reports.log", "\(place)/Default/GPUCache/data_0", "\(place)/BrowserMetrics/a.pma"]
        for (n, x) in (small + large).enumerated() { try put(s, x, String(repeating: "x", count: n < small.count ? 90 : 40_000 * n)) }
        try put(s, bookmarks, "xatçöplar"); try age(s)
        let l = try #require(OriginLeaving.of(Self.id, judge: OriginJudge(try await OriginReader(s.workspace).read())))
        if isHere { try s.fm.removeItem(at: s.root.appending(path: "Applications/Fakestudio.app")) }
        for i in isHere ? l.items() : [l.whole!] { let r = try await s.remover().moveToTrash(i); #expect(r.refused == nil, "\(r.refused?.item.places ?? [])") }
        for x in small + large { #expect(!s.exists(s.workspace.home.appending(path: x)), "left behind: \(x)") }
        #expect(s.exists(s.workspace.home.appending(path: bookmarks)))
    }
    /// Released in 0.13.0: "temporary files" of an app that stays held its sign-ins too. Everything here is something a person would miss while they go on using the app.
    static let missed: [(what: String, path: String)] = [
        ("sign-ins", "Library/Application Support/\(id)/User Data/Default/Cookies"), ("sign-ins, new place", "Library/Application Support/\(id)/User Data/Default/Network/Cookies"),
        ("sign-ins of the system's kind", "Library/HTTPStorages/\(id)/httpstorages.sqlite"), ("sign-ins of a web view", "Library/HTTPStorages/\(id).binarycookies"),
        ("sign-ins in an older place", "Library/Cookies/\(id).binarycookies"), ("passwords", "Library/Application Support/\(id)/User Data/Default/Login Data"),
        ("sign-ins at the top", "Library/Application Support/\(id)/User Data/Cookies"), ("their newest entries", "Library/Application Support/\(id)/User Data/Cookies-journal"), ("trust", "Library/Application Support/\(id)/User Data/Trust Tokens"),
        ("sign-ins of a second user", "Library/Application Support/\(id)/User Data/Partitions/ikkinchi/Network/Cookies"), ("store of a page", "Library/Application Support/\(id)/User Data/Partitions/ikkinchi/Local Storage/leveldb/000005.ldb"), ("settings of a second user", "Library/Application Support/\(id)/User Data/Partitions/ikkinchi/Preferences"),
        ("list of profiles", "Library/Application Support/\(id)/User Data/Local State"), ("settings of a page", "Library/Application Support/\(id)/User Data/Default/Preferences"),
        ("open pages", "Library/Application Support/\(id)/User Data/Default/Session Storage/000004.log"), ("what a page has put aside", "Library/Application Support/\(id)/User Data/Default/Service Worker/CacheStorage/a/1"),
        ("store of a page", "Library/Application Support/\(id)/User Data/Default/Local Storage/leveldb/000005.ldb"), ("songs saved for the way", "Library/Application Support/\(id)/PersistentCache/1.file"),
        ("window as it was", "Library/Saved Application State/\(id).savedState/windows.plist"), ("settings", "Library/Preferences/\(id).plist"),
        ("list of the last documents", "Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/\(id).sfl4"),
        ("tools an app keeps among caches", ".cache/\(id)/runtime/lib/tool.py"),
        ("sign-ins in a box", "Library/Containers/\(id)/Data/Library/HTTPStorages/\(id)/httpstorages.sqlite"), ("settings in a box", "Library/Containers/\(id)/Data/Library/Preferences/\(id).plist"),
    ]
    @Test func anAppThatStaysKeepsItsSignIns() async throws {
        let s = try town(isHere: true), user = "Library/Application Support/\(Self.id)/User Data", plist = #"<?xml version="1.0"?><plist version="1.0"><dict><key>theme</key><string>dark</string></dict></plist>"#
        for x in Self.missed { try put(s, x.path, x.path.hasSuffix(".plist") ? plist : "x \(x.what)") }
        let goes = ["Cache/data_1", "Default/Code Cache/js/1", "Default/GPUCache/data_0", "DawnCache/data_0", "Partitions/ikkinchi/Code Cache/js/1", "Partitions/ikkinchi/GPUCache/data_0", "ShaderCache/data_1", "Crashpad/completed/1.dmp"].map { "\(user)/\($0)" } + ["Library/Caches/\(Self.id)/Cache.db", "Library/Logs/\(Self.id)/a.txt"]
        for x in goes { try put(s, x, String(repeating: "x", count: 90_000)) }
        // Of this cache a part would have to stay, and half a set of tools is worse than none.
        try put(s, ".cache/\(Self.id)/runtime/Diplom ishi.docx", "PK")
        try age(s)
        let before = contents(s, Self.missed.map(\.path)), app = try #require(try await apps(s).first { $0.bundleID == Self.id }), alone = app.leftovers.filter { $0.goesOnlyWith == nil }, bound = app.leftovers.filter { $0.goesOnlyWith != nil }
        #expect(!alone.isEmpty && !bound.isEmpty && bound.allSatisfy { $0.goesOnlyWith == Self.id })
        for x in Self.missed { let p = s.workspace.home.appending(path: x.path).path; #expect(!alone.flatMap(\.places).contains { p == $0 || p.hasPrefix($0 + "/") }, "offered alone: \(x.what)") }
        // Everything one can tick while the app stays, and everything one cannot.
        for i in bound { await #expect(throws: SafetyError.changedSinceScan(Trace.onlyWithItsApp)) { try await s.remover().moveToTrash(i) } }
        var removed: [Removed] = []
        for i in alone { let r = try await s.remover().moveToTrash(i); #expect(r.refused == nil, "\(r.refused?.item.places ?? [])"); removed.append(r) }
        #expect(contents(s, Self.missed.map(\.path)) == before && s.exists(app.app.url))
        for x in goes { #expect(!s.exists(s.workspace.home.appending(path: x)), "left behind: \(x)") }
        // A row as 0.13.0 made it: the last look before the Trash does not believe it.
        let old = CleanItem(url: s.workspace.home.appending(path: Self.missed[0].path), kind: .trace(Trace(Self.id, Self.missed.map { s.workspace.home.appending(path: $0.path).path })), name: "x", group: "Ilovalar", size: 1, verdict: .review)
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(old) }
        #expect(contents(s, Self.missed.map(\.path)) == before)
        // With the app they go, except for what nobody can vouch for.
        for r in removed.reversed() { try s.remover().putBack(r) }
        for i in [app.app] + app.leftovers { removed.append(try await s.remover().moveToTrash(i)) }
        for x in Self.missed where !["store of a page", "passwords"].contains(x.what) { #expect(!s.exists(s.workspace.home.appending(path: x.path)), "left behind: \(x.what)") }
    }
    /// An editor that was thrown away and left nothing with its inner name: its logs and compiled code say where it ran. What it opened for the person says nothing.
    @Test func aGoneEditorKnownByItsOwnLogs() async throws {
        let s = try Sandbox(), place = "Library/Application Support/Fakewriter", inside = "/Applications/Fakewriter.app/Contents/Resources/app/out"
        let goes = ["CachedData/4a5b/chrome/js/a_0", "CachedData/4a5b/chrome/js/b_0", "CachedProfilesData/default/extensions.builtin.cache", "logs/20260101/main.log", "logs/20260102/window1/host/x.log", "GPUCache/data_1"].map { "\(place)/\($0)" }
        let stays = ["User/History/1/salom.txt", "User/globalStorage/state.vscdb", "IndexedDB/file_0.indexeddb.leveldb/000003.ldb"].map { "\(place)/\($0)" }
        for x in goes { try put(s, x, "\u{0}\(inside)/main.js\u{0}") }
        for x in stays { try put(s, x, "/Applications/Fakepaint.app/Contents/MacOS/Fakepaint") }
        // Another folder of the kind, whose projects speak of the gone one.
        let other = "Library/Application Support/Othercode/User/workspaceStorage/1/workspace.json"; try put(s, other, "{\"folder\":\"\(inside)\"}"); try put(s, "Library/Application Support/Othercode/logs/main.log", "started")
        try age(s)
        let app = try #require(try await apps(s).first { $0.isGone })
        #expect(app.app.name == "Fakewriter" && app.bundleID == "fakewriter")
        let went = try await s.remover().moveToTrash(app.app)
        #expect(went.refused == nil)
        for x in goes { #expect(!s.exists(s.workspace.home.appending(path: x)), "left behind: \(x)") }
        for x in stays + [other, "Library/Application Support/Othercode/logs/main.log"] { #expect(s.exists(s.workspace.home.appending(path: x)), "lost: \(x)") }
        #expect(try await !apps(s).contains(where: \.isGone))
        // Put back at its place between the list and the click.
        try s.remover().putBack(went)
        guard case .trace(var t) = app.app.kind else { return }
        #expect(t.was == "/Applications/Fakewriter.app")
        t.was = s.root.path
        let back = CleanItem(url: app.app.url, kind: .trace(t), name: "x", group: "Ilovalar", size: 1, verdict: .review)
        await #expect(throws: SafetyError.changedSinceScan("Ilova qayta örnatilgan")) { try await s.remover().moveToTrash(back) }
    }
    /// Another program holds one of the files open at that moment.
    @Test func whatIsWrittenToRightNowStays() async throws {
        let s = try town(isHere: true), judge = OriginJudge(try await OriginReader(s.workspace).read()), logs = try #require(OriginLeaving.of(Self.id, judge: judge)?.items().first { $0.places.contains { $0.hasSuffix("/a.txt") } })
        let path = try #require(logs.places.first { $0.hasSuffix("/a.txt") }), service = try FileHandle(forUpdating: URL(filePath: path))
        defer { try? service.close() }
        let went = try await s.remover().moveToTrash(logs)
        #expect(went.refused?.item.places == [path] && went.refused?.canRetry == true && s.fm.fileExists(atPath: path))
    }

    // MARK: As the page of the apps shows it

    private func apps(_ s: Sandbox, running: Set<String> = [], own: String? = nil) async throws -> [InstalledApp] { try await AppScanner(s.workspace, runningApps: running, ownBundleID: own).scan { _ in } }

    @Test func anAppGoesWhole() async throws {
        let s = try town(isHere: true), kept = Self.persons.map(\.path) + Self.neighbours, before = contents(s, kept + Self.programs)
        let app = try #require(try await apps(s).first { $0.bundleID == Self.id })
        #expect(!app.isGone && app.leftovers.allSatisfy { $0.verdict == .review && !$0.preselected } && app.places >= 6 && app.total > app.app.size)
        // What is theirs is in the row that nothing ticks, and in no other.
        #expect(app.yours != nil && app.parts.allSatisfy { !$0.mayBeYours } && app.leftovers.filter { !$0.mayBeYours }.flatMap(\.places).allSatisfy { p in !Self.persons.contains { s.workspace.home.appending(path: $0.path).path == p } })
        var removed: [Removed] = []
        // In the order the app removes them: itself first, then what it left.
        for i in app.parts { removed.append(try await s.remover().moveToTrash(i)) }
        #expect(!s.exists(app.app.url) && contents(s, kept) == contents(s, kept).merging(before.filter { kept.contains($0.key) }) { _, b in b })
        for x in Self.programs { #expect(!s.exists(s.workspace.home.appending(path: x)), "left behind: \(x)") }
        // Looked at once more, nothing of it that could go is left, and nobody else has lost anything.
        let later = try await apps(s)
        #expect(later.first { $0.bundleID == Self.id }.map { $0.app.size == 0 } ?? true, "\(later.first { $0.bundleID == Self.id }?.app.places ?? [])")
        #expect(later.contains { $0.bundleID == "net.othermaker.other" && !$0.isGone })
        for r in removed.reversed() { try s.remover().putBack(r) }
        #expect(contents(s, kept + Self.programs) == before && s.exists(app.app.url))
    }
    /// Dragged to the Trash long ago, as most people do it.
    @Test func whatAGoneAppLeftIsOneRow() async throws {
        let s = try town(isHere: false), kept = Self.persons.map(\.path) + Self.neighbours, before = contents(s, kept + Self.programs)
        let app = try #require(try await apps(s).first { $0.bundleID == Self.id })
        // One row, and its sign-ins in the one that is never ticked for the person.
        let signIns = try #require(app.leftovers.first), kind = "Library/HTTPStorages/"
        #expect(app.isGone && app.leftovers.count == 2 && app.leftovers[1].mayBeYours && signIns.needsOwnTick && app.parts == [app.app] && signIns.places == [s.workspace.home.path + "/" + kind + Self.id] && app.app.verdict == .review && !app.app.preselected && app.places >= 6 && app.app.name == "Fakestudio", "\(app.app.name)")
        let went = try await s.remover().moveToTrash(app.app)
        #expect(went.refused == nil && contents(s, kept).allSatisfy { before[$0.key] == $0.value })
        for x in Self.programs { #expect(s.exists(s.workspace.home.appending(path: x)) == x.hasPrefix(kind), "\(x)") }
        let last = try await s.remover().moveToTrash(signIns)
        for x in Self.programs { #expect(!s.exists(s.workspace.home.appending(path: x)), "left behind: \(x)") }
        // Nothing of the app itself is there to tell whose the rest is, and without a memory of it none of that is offered.
        #expect(try await apps(s).first { $0.bundleID == Self.id }.map { $0.app.mayBeYours } ?? true)
        try s.remover().putBack(last); try s.remover().putBack(went)
        #expect(contents(s, kept + Self.programs) == before)
        // Put in again between the list and the click: it wants its files.
        try self.app(s, "Fakestudio", Self.id)
        await #expect(throws: SafetyError.changedSinceScan("Ilova qayta örnatilgan")) { try await s.remover().moveToTrash(app.app) }
        #expect(contents(s, kept + Self.programs) == before)
    }
    /// Two copies of one app share their files; one that is open is offered like any other and counts as used today; what Cubeam and its trial copies write is nobody's rubbish.
    /// Its own shortcut calls it "Fake Games Launcher", its folder does not know spaces.
    @Test func aGoneAppsNameIsSpelledAsPeopleReadIt() {
        #expect(AppNames.spelled("com.fakemaker.fakegameslauncher", "Fake Games Launcher", in: ["/x/Fakemaker/FakeGamesLauncher"]) == "Fake Games Launcher")
        #expect(AppNames.spelled("com.fakemaker.fakeresolve", "fakeresolve", in: ["/x/Fake Resolve/logs"]) == "Fake Resolve")
    }
    /// A part of a folder is read as a place of its own too. It is told and removed once.
    @Test func aPlaceReadTwiceIsToldOnce() {
        let a = Town.app("com.fakemaker.paint", "Fakepaint"), twice = Town.unit("Library/Caches/com.fakemaker.paint", [0, 30, 90], "m1")
        let judge = OriginJudge(Town([a], Town.usual(a.id, "m1") + [twice]).facts), places = OriginLeaving.errands(judge, for: [a.id]).flatMap(\.places).map(\.path)
        #expect(!places.isEmpty && Set(places).count == places.count)
    }
    @Test func whoseFilesAreNotOffered() async throws {
        let s = try town(isHere: true), second = s.root.appending(path: "Applications/Eski/Fakestudio.app")
        let open = try #require(try await apps(s, running: [Self.id]).first { $0.bundleID == Self.id })
        #expect(!open.leftovers.isEmpty && ([open.app] + open.leftovers).allSatisfy { $0.verdict == .review && !$0.preselected })
        #expect(open.opened.map { -$0.timeIntervalSinceNow < 600 } == true && Reason.of(open) == nil)
        for x in ["uz.cubeam.sinov", "uz.cubeam.app", "uz.chinni.app"] { try put(s, "Library/Caches/\(x)/a", "x"); try put(s, "Library/HTTPStorages/\(x)/a", "x"); try put(s, "Library/Preferences/\(x).plist", "x") }
        try s.fm.createDirectory(at: second.deletingLastPathComponent(), withIntermediateDirectories: true)
        try s.fm.copyItem(at: s.root.appending(path: "Applications/Fakestudio.app"), to: second)
        let all = try await apps(s, own: "uz.cubeam.app"), copies = all.filter { $0.bundleID == Self.id }
        #expect(copies.count == 2 && copies.allSatisfy(\.leftovers.isEmpty), "\(copies.count)")
        #expect(!all.contains { OwnID.isOwn($0.bundleID) })
    }
    /// Without Full Disk Access macOS would ask about every folder of another app, so those are left alone.
    @Test func withoutFullAccessNobodyIsAsked() async throws {
        let s = try town(isHere: true), box = "Library/Containers/\(Self.id)", file = OriginKeeper.file(in: s.workspace, id: "uz.cubeam.sinov")
        try put(s, box + "/Data/Library/Caches/a.bin", "x"); try put(s, box + "/Data/Library/Preferences/\(Self.id).plist", #"<?xml version="1.0"?><plist version="1.0"><dict/></plist>"#); try age(s)
        func look(_ full: Bool) async throws -> InstalledApp { try #require(try await AppScanner(s.workspace, runningApps: [], memory: file, fullAccess: full).scan { _ in }.first { $0.bundleID == Self.id }) }
        func isInside(_ a: InstalledApp) -> Bool { a.leftovers.flatMap(\.places).contains { $0.contains("/Library/Containers/") } }
        let without = try await look(false), with = try await look(true)
        #expect(!isInside(without) && !without.leftovers.isEmpty)
        // Given since then: the memory of the first look does not stand in the way.
        #expect(isInside(with))
    }
    /// The second look reads only what changed, and says the same. The memory names every program here, so only its owner may read it.
    @Test func theMemoryOfTheLastLook() async throws {
        let s = try town(isHere: true), file = OriginKeeper.file(in: s.workspace, id: "uz.cubeam.sinov"), scanner = AppScanner(s.workspace, runningApps: [], memory: file)
        let one = try await scanner.scan { _ in }, two = try await scanner.scan { _ in }
        #expect(one == two && one.contains { $0.bundleID == Self.id && !$0.leftovers.isEmpty })
        #expect(try s.fm.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        // A broken one is read anew and not believed.
        try Data("x".utf8).write(to: file)
        #expect(try await scanner.scan { _ in } == one)
    }
    @Test func nothingOutsideTheProgramsPlacesMayGo() async throws {
        let s = try town(isHere: true), home = s.workspace.home.path
        func item(_ p: String) -> CleanItem { CleanItem(url: URL(filePath: home + "/" + p), kind: .trace(Trace(Self.id, [home + "/" + p])), name: "x", group: "Ilovalar", size: 1, verdict: .review) }
        try put(s, ".ssh/a.log", "x"); try put(s, "Projects/logs/a.log", "x"); try put(s, "Library/Caches/com.apple.x/a", "x"); try put(s, "Library/Keychains/a.log", "x")
        for p in ["Library/Caches", "Library", ".ssh/a.log", "Projects/logs", "Library/Caches/com.apple.x", "Library/Keychains/a.log", "Library/Application Support"] {
            await #expect(throws: SafetyError.self, "\(p)") { try await s.remover().moveToTrash(item(p)) }
        }
        // A link inside a cache goes as a link; what it leads to stays.
        try s.fm.createSymbolicLink(at: s.workspace.home.appending(path: "Library/Caches/\(Self.id)-link"), withDestinationURL: s.workspace.home.appending(path: "Documents"))
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(item("Library/Caches/\(Self.id)-link")) }
        #expect(s.fm.fileExists(atPath: s.workspace.home.appending(path: "Documents/Diplom.docx").path))
        // One wrong place among good ones, and nothing at all goes.
        let mixed = CleanItem(url: URL(filePath: home), kind: .trace(Trace(Self.id, [home + "/Library/Caches/\(Self.id)/Cache.db", home + "/Documents/Diplom.docx"])), name: "x", group: "Ilovalar", size: 1, verdict: .review)
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(mixed) }
        #expect(mixed.places.allSatisfy { s.fm.fileExists(atPath: $0) })
    }
    /// A program that carries files to a server keeps those not sent yet in what it calls its cache.
    @Test(arguments: ["com.fakemaker.fakestudio.fileprovider", "com.fakemaker.fakestudio"]) func theStoreOfACourierIsNoCache(part: String) throws {
        let s = try Sandbox(), place = "Library/Application Support/\(Self.id)"
        try put(s, place + "/content_cache/d1/77", "yuborilmagan"); try put(s, "Library/Caches/\(Self.id)/a", "x")
        let isCourier = part.hasSuffix("fileprovider"), owner = OriginContents.Owner(team: nil, ids: [Self.id, part]), home = s.workspace.home.path
        #expect(OriginContents.read(home + "/" + place, owner: owner, home: home).pieces.map(\.kind) == [isCourier ? .unknown : .renewable])
        #expect(OriginContents.read(home + "/Library/Caches/\(Self.id)", owner: owner, home: home).pieces.map(\.kind) == [.renewable])
    }
    @Test(arguments: [true, false]) func aFetchedUpdateIsNoUnsentFile(isUpdate: Bool) throws {
        let s = try Sandbox(), place = "Library/Application Support/Caches/fakestudio-updater", home = s.workspace.home.path
        try put(s, place + "/pending/fakestudio-2.zip", "PK"); if isUpdate { try put(s, place + "/pending/update-info.json", "{}") }
        #expect(OriginContents.read(home + "/" + place, owner: OriginContents.Owner(team: nil, ids: [Self.id]), home: home).pieces.map(\.kind) == [isUpdate ? .renewable : .unknown])
    }
    /// What the shop's own list names comes back; what somebody wrote or changed does not, whatever it is called.
    @Test(arguments: ["listed", "own", "changed"]) func aPlugInOfAnEditor(_ how: String) throws {
        let s = try Sandbox(), place = "Library/Application Support/Fakemaker/Fakestudio1.2", home = s.workspace.home.path, plugin = home + "/" + place + "/plugins/Chorus", id = how == "own" ? "uz.ali.chorus" : "com.othermaker.chorus"
        try put(s, place + "/plugins/Chorus/META-INF/plugin.xml", "<idea-plugin><id>\(id)</id></idea-plugin>"); try put(s, place + "/plugins/Chorus/lib/a.txt", "x")
        try put(s, place + "/updatedBrokenPlugins.db", "\u{0}\u{5}1.2.3\u{0}\u{15}com.othermaker.chorus")
        let zip = Process(); zip.executableURL = URL(filePath: "/usr/bin/tar"); zip.currentDirectoryURL = URL(filePath: plugin); zip.arguments = ["--format", "zip", "-cf", "lib/chorus.jar", "META-INF"]; try zip.run(); zip.waitUntilExit()
        try s.fm.removeItem(atPath: plugin + "/META-INF")
        if how == "changed" { try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 9000)], ofItemAtPath: plugin + "/lib/a.txt") }
        #expect(OriginContents.read(plugin, owner: OriginContents.Owner(team: nil, ids: [Self.id]), home: home, isPlace: false).pieces.map(\.kind) == [how == "listed" ? .renewable : .unknown])
    }
    /// An installer or a package without its maker's seal may be the only one there is.
    @Test func whatNobodySealedStays() throws {
        let s = try Sandbox(), place = "Library/Application Support/\(Self.id)", home = s.workspace.home.path
        try put(s, place + "/old/setup.pkg", "xar! no seal here, only a name of the right kind"); try put(s, place + "/old/com.fakemaker.template-1.0.0.tgz", "packed by hand")
        #expect(OriginContents.read(home + "/" + place, owner: OriginContents.Owner(team: "AAAAAAAAAA", ids: [Self.id]), home: home).pieces.map(\.kind) == [.unknown])
    }
    /// An extension comes back from the gallery only as it was there.
    @Test func anExtensionTheyChangedStays() throws {
        let s = try Sandbox(), place = "Library/Application Support/\(Self.id)/extensions", home = s.workspace.home.path, owner = OriginContents.Owner(team: nil, ids: [Self.id])
        for n in ["a.same-1.0", "b.changed-1.0", "c.own-1.0"] {
            try put(s, "\(place)/\(n)/package.json", n.hasPrefix("c") ? #"{"name":"own"}"# : #"{"name":"x","__metadata":{"source":"gallery","publisherId":"1"}}"#); try put(s, "\(place)/\(n)/main.js", "x")
        }
        try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 2 * Self.day)], ofItemAtPath: "\(home)/\(place)/b.changed-1.0/main.js")
        let kinds = Dictionary(uniqueKeysWithValues: OriginContents.read(home + "/" + place, owner: owner, home: home).pieces.map { (($0.path as NSString).lastPathComponent, $0.kind) })
        #expect(kinds == ["a.same-1.0": .renewable, "b.changed-1.0": .unknown, "c.own-1.0": .unknown])
    }

    // MARK: Asked about one folder

    private func source(_ s: Sandbox, running: Set<String> = []) async throws -> Finding.Source {
        var f = Finding.Source(home: s.workspace.home)
        f.apps = try await apps(s, running: running).map { var a = $0; if !a.isGone { a.opened = Date(timeIntervalSinceNow: -400 * Self.day) }; return a }
        f.items = try await JunkScanner(s.workspace, runningApps: running).scan { _ in }
        f.origins = OriginBook(OriginJudge(try await OriginKeeper.shared.facts(in: s.workspace, file: nil)))
        f.disk = DiskSpace(total: 245_000_000_000, free: 40_000_000_000)
        f.running = running
        return f
    }
    /// "Whose is this folder, may I delete it?" Yes is said only for what the judge proved, and only that goes.
    @Test(arguments: [true, false]) func aFolderSomebodyAsksAbout(isHere: Bool) async throws {
        let s = try town(isHere: isHere), kept = Self.persons.map(\.path) + Self.neighbours, before = contents(s, kept + Self.programs), f = try await source(s), whose: OriginAnswer.Whose = isHere ? .app("Fakestudio") : .gone("Fakestudio")
        func ask(_ q: String) throws -> (OriginAnswer, Finding.Share, [CleanItem]) {
            let a = Finding.of(try #require(Wish.of(q)), f)
            guard case .whose(let o, _, let share, let size) = a.kind else { Issue.record("\(q): \(a.kind)"); throw SafetyError.missing }
            #expect(o.whose == whose && !o.proof.isEmpty && size == Finding.sum(a.look) && a.safe.isEmpty, "\(q): \(o)")
            return (o, share, a.look)
        }
        // Sign-ins are for the person to tick, never for the assistant to propose.
        let signIns = "~/Library/HTTPStorages/\(Self.id)", folder = "~/Library/Application Support/\(Self.id)"
        let settings = try ask("~/Library/Preferences/\(Self.id).plist nimaniki, öçirsam böladimi?")
        #expect(settings.1 == (isHere ? .none : .whole(nil)) && settings.2.isEmpty == isHere)
        #expect(try ask("\(signIns) kimniki?").1 == .none)
        // Of a folder with the person's work in it only the rest is offered, and nothing from elsewhere.
        let (_, share, some) = try ask("«\(folder)» nimaniki, öçirsam böladimi?"), offered = some.flatMap(\.places)
        #expect(share == .some && !offered.isEmpty && offered.allSatisfy { $0.hasPrefix(s.workspace.home.path + folder.dropFirst() + "/") }, "\(share) \(offered)")
        #expect(some.allSatisfy { $0.goesOnlyWith == nil && $0.verdict == .review && !$0.preselected })
        #expect(offered.allSatisfy { p in !Self.persons.contains { s.workspace.home.appending(path: $0.path).path.isAt(p) } })
        // Deep inside it is still the same owner's, and by its name alone it is found too.
        let cachePath = s.workspace.home.path + folder.dropFirst() + "/Cache", inner = try ask("чья это папка \(folder)/Cache")
        #expect(inner.1 == .some && !inner.2.isEmpty && inner.2.flatMap(\.places).allSatisfy { $0.isAt(cachePath) }, "\(inner)")
        _ = try ask("\(Self.id) papkasi qaysi ilovaniki?")
        for i in some { let r = try await s.remover().moveToTrash(i); #expect(r.refused == nil, "\(r.refused?.reason ?? "")") }
        #expect(contents(s, kept).allSatisfy { before[$0.key] == $0.value } && !s.exists(s.workspace.home.appending(path: "Library/Application Support/\(Self.id)/Cache/data_0")))
        #expect(s.exists(s.workspace.home.appending(path: "Library/Preferences/\(Self.id).plist")))
        // One program looked into by itself is judged as it was in the list of all.
        if isHere {
            let whole = try await apps(s).first { $0.bundleID == Self.id }, one = try await AppScanner(s.workspace, runningApps: []).scan(only: Self.id) { _ in }
            #expect(one.count == 1 && one.first?.leftovers.map(\.places) == whole?.leftovers.map(\.places) && one.first?.leftovers.map(\.size) == whole?.leftovers.map(\.size))
        }
        // The list of the apps keeps what was not asked about.
        let gone = Set(some.map(\.id)), all = f.apps.first { $0.bundleID == Self.id }!, rows = [all.app] + all.leftovers
        #expect(rows.allSatisfy { !gone.contains($0.id) || $0.places.allSatisfy(offered.contains) })
    }
    @Test func aFolderOfAnOpenAppWaits() async throws {
        let s = try town(isHere: true), f = try await source(s, running: [Self.id]), a = Finding.of(.whose("~/Library/Application Support/\(Self.id)"), f)
        guard case .whose(_, _, .closed, 0) = a.kind else { Issue.record("\(a.kind)"); return }
        #expect(a.look.isEmpty && a.safe.isEmpty)
    }
    /// The sign-ins and settings of an app are never told of without the app itself, whatever was asked.
    @Test(arguments: [Wish.need(500_000_000_000), .need(nil), .apps, .may("Fakestudio"), .may(id), .whose(id), .whose("~/Library/Application Support/\(id)"), .whose("~/Library/Caches"), .files, .projects])
    func signInsGoOnlyWithTheirApp(_ wish: Wish) async throws {
        let s = try town(isHere: true)
        for x in Self.missed { try put(s, x.path, "x \(x.what)") }
        try age(s)
        let f = try await source(s), a = Finding.of(wish, f), all = a.safe + a.look + a.others, here = Set(all.compactMap { if case .application(let id) = $0.kind { id.lowercased() } else { nil } })
        #expect(f.apps.contains { $0.leftovers.contains { $0.goesOnlyWith != nil } })
        for i in all { if let id = i.goesOnlyWith { #expect(here.contains(id), "\(wish): \(i.fullName)") } }
        #expect(a.safe.allSatisfy { $0.goesOnlyWith == nil })
    }
}
