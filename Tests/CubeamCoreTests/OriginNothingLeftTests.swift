import Foundation
import Testing
@testable import CubeamCore

/// After an app has gone not one byte of it stays untold, and nothing of anybody else went with it.
@Suite struct OriginNothingLeftTests {
    /// Real apps of the exam whose folders stayed whole, because too little spoke for the owner.
    @Test(arguments: [("org.gimp.gimp", "GIMP", "Library/Application Support/GIMP"), ("org.gimp.gimp", "GIMP", "Library/Caches/GIMP"), ("eu.exelban.Stats", "Stats", "Library/Application Support/Stats"),
                      ("org.jkiss.dbeaver.core.product", "DBeaver", "Library/DBeaverData"), ("net.ankiweb.anki", "Anki", "Library/Application Support/Anki2")])
    func aFolderThatBearsTheNameOfItsApp(_ id: String, _ name: String, _ place: String) {
        let low = id.lowercased(), a = Town.app(low, name), b = Town.other("com.other.painter", "Painter")
        let units = [Town.unit("Library/Preferences/\(id).plist", [3], file: true), Town.unit(place, [3, 40])] + Town.usual(b.id, "m2", [5, 41, 77])
        Town([a, b], units).check(place, "app:\(low)")
    }

    /// A folder of that name which the list does not know of may be anybody's.
    @Test func aShortNameAloneProvesNothing() {
        let a = Town.app("com.fakemaker.zed", "Zedd"), t = Town([a], [Town.unit("Library/Application Support/Zedd", [3, 40])])
        t.check("Library/Application Support/Zedd", "shared", "kept", "unknown", "mixed")
    }
    /// Homebrew puts a script among the tools that only starts the app.
    @Test func aToolThatOnlyStartsAnAppIsThatApp() throws {
        let s = try Sandbox(), home = s.workspace.home
        func put(_ n: String, _ text: String, from cask: String? = nil) throws {
            let tool = home.appending(path: ".local/bin/\(n)"), u = cask.map { home.appending(path: "Caskroom/\($0)/\(n).wrapper.sh") } ?? tool
            defer { if cask != nil { try? s.fm.createSymbolicLink(at: tool, withDestinationURL: u) } }
            try s.fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(text.utf8).write(to: u)
        }
        try put("other", "#!/bin/sh\necho salom\n"); try put("fakepaint", "#!/bin/sh\nexec '/Applications/Fakepaint.app/Contents/MacOS/fakepaint' \"$@\"\n", from: "fakepaint")
        // One the person wrote may do much more than start the app.
        try put("notes", "#!/bin/sh\ncp ~/a ~/b\nexec '/Applications/Fakenotes.app/Contents/MacOS/fakenotes'\n")
        let t = Surroundings.tools(home: home).here
        #expect(t["fakepaint"] == "/Applications/Fakepaint.app/Contents/MacOS/fakepaint" && t["other"]?.hasSuffix(".local/bin/other") == true && t["notes"]?.hasSuffix(".local/bin/notes") == true)
    }

    // MARK: One folder, two editions

    private static let fox = "org.mozilla.firefox", dev = "org.mozilla.firefoxdeveloperedition"
    private func foxes(_ here: [Town.Program]) -> Town {
        let folder = "Library/Application Support/Firefox", caches = "Library/Caches/Firefox"
        func profiles(_ place: String, _ isOwn: Bool) -> Town.Unit {
            Town.unit(place, [0, 5, 30]) { u in
                u.parts = [Town.unit(place + "/Profiles", [0, 5]) { p in
                    p.parts = [("a.default-release", "Firefox"), ("b.dev-edition-default", "Firefox Developer Edition")].map { n, app in Town.unit(place + "/Profiles/" + n, [app == "Firefox" ? 0 : 5]) { if isOwn { $0.lastBy = "/Applications/\(app).app" } } }
                }, Town.unit(place + "/profiles.ini", [0], file: true)]
            }
        }
        return Town(here, Town.usual(Self.fox, "m1") + Town.usual(Self.dev, "m2", [5, 41, 77]) + [profiles(folder, true), profiles(caches, false)])
    }
    @Test func eachEditionTakesItsOwnProfile() {
        let a = Town.app(Self.fox, "Firefox", team: "43AQ936H96"), b = Town.app(Self.dev, "Firefox Developer Edition", team: "43AQ936H96"), t = foxes([a, b])
        for f in ["Library/Application Support/Firefox", "Library/Caches/Firefox"] {
            t.check(f + "/Profiles/a.default-release", "app:" + Self.fox); t.check(f + "/Profiles/b.dev-edition-default", "app:" + Self.dev)
            t.check(f, "shared", "mixed"); t.check(f + "/Profiles", "shared", "mixed")
        }
        t.check("Library/Application Support/Firefox/profiles.ini", "shared", "unknown")
    }
    @Test func theProfileNamesItsApp() throws {
        let s = try Sandbox(), p = s.workspace.home.appending(path: "Library/Application Support/Firefox/Profiles/a.default")
        try s.fm.createDirectory(at: p, withIntermediateDirectories: true)
        try Data("[Compatibility]\nLastVersion=147\nLastPlatformDir=/Applications/Firefox Developer Edition.app/Contents/Resources\n".utf8).write(to: p.appending(path: "compatibility.ini"))
        #expect(OriginReader.lastBy(p.path) == "/Applications/Firefox Developer Edition.app")
    }

    // MARK: To the last byte

    private static let id = "com.fakemaker.fakestudio"
    private func put(_ s: Sandbox, _ path: String, _ text: String) throws {
        let url = s.workspace.home.appending(path: path)
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(text.utf8).write(to: url)
    }
    private func studio(_ files: [String: String]) async throws -> (Sandbox, InstalledApp) {
        let s = try Sandbox(), c = s.root.appending(path: "Applications/Fakestudio.app/Contents")
        try s.fm.createDirectory(at: c.appending(path: "MacOS"), withIntermediateDirectories: true); try Data("#!/bin/sh".utf8).write(to: c.appending(path: "MacOS/Fakestudio"))
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": Self.id, "CFBundleName": "Fakestudio", "CFBundleExecutable": "Fakestudio"], format: .xml, options: 0).write(to: c.appending(path: "Info.plist"))
        for (n, text) in files { try put(s, n, text) }
        try s.fm.createDirectory(at: s.workspace.home.appending(path: Self.place + "/Bosh papka"), withIntermediateDirectories: true)
        let app = try #require(try await AppScanner(s.workspace, runningApps: []).scan { _ in }.first { $0.bundleID == Self.id })
        return (s, app)
    }
    private static let place = "Library/Application Support/\(id)"
    private static let rubbish = [place + "/Cache/data_0": "x", place + "/logs/main.log": "x", place + "/machineid": "0E1F4A52-6C6B-4B7E-9C2D-1A2B3C4D5E6F", place + "/languagepacks.json": "{}", place + "/.installed": "", "Library/Caches/\(id)/Cache.db": "x"]

    /// Small marks, empty files and empty folders go with the app, and then the page may say that nothing is left.
    @Test func whereNothingIsThePersonsNothingIsLeft() async throws {
        let (s, app) = try await studio(Self.rubbish)
        #expect(app.yours == nil && app.staying == [] && !Remainder.of(app).isEmpty, "\(app.yours?.places ?? [])")
        for i in [app.app] + app.leftovers { #expect(try await s.remover().moveToTrash(i).refused == nil) }
        #expect(Remainder.of(app) == [], "\(Remainder.of(app))")
        #expect(!s.fm.fileExists(atPath: s.workspace.home.appending(path: Self.place).path))
    }
    /// What may be the person's is a row of its own: nothing ticks it but their own hand, and without it every byte of it stays and is told.
    @Test func whatMayBeYoursWaitsForYourHand() async throws {
        let (s, app) = try await studio(Self.rubbish.merging([Self.place + "/Exports/hisobot.csv": "a;b", Self.place + "/xyz.bin": "????"]) { a, _ in a }), row = try #require(app.yours)
        #expect(row.needsOwnTick && row.goesOnlyWith == Self.id && !row.preselected && row.verdict == .review && !app.parts.contains(row) && app.leftovers.last == row)
        #expect(!Ticks.turned(app, in: []).contains(row.id) && !Ticks.isFree(row, [row.id], with: [app]) && Ticks.isFree(row, [app.id, row.id], with: [app]))
        #expect(app.total == app.parts.reduce(0) { $0 + $1.size })
        for i in app.parts { _ = try await s.remover().moveToTrash(i) }
        let left = Remainder.of(app), names = Set(left.flatMap { $0.places ?? [] }.map { ($0 as NSString).lastPathComponent })
        #expect(names.isSuperset(of: ["hisobot.csv", "xyz.bin"]) && left.allSatisfy { $0.why == .yours }, "\(left)")
        // Now they tick it. It goes to the Trash and comes back from there byte for byte.
        let went = try await s.remover().moveToTrash(row)
        #expect(went.refused == nil && Remainder.of(app) == [] && went.moves.allSatisfy { s.fm.fileExists(atPath: $0.to.path) })
        try s.remover().putBack(went)
        #expect(s.fm.contents(atPath: s.workspace.home.appending(path: Self.place + "/xyz.bin").path) == Data("????".utf8))
    }
    /// What another program put among them has its own answer, and a folder told as one piece is asked all through before it goes.
    @Test func aGuestIsNeverHiddenAmongThem() async throws {
        let s = try Sandbox(), home = s.workspace.home.path, plugins = Self.place + "/plugins", guest = "\(home)/\(plugins)/begona"
        try put(s, plugins + "/data.bin", String(repeating: "?", count: 50_000)); try put(s, plugins + "/begona/a.bin", "??"); try put(s, plugins + "/bosh", "")
        try put(s, Self.place + "/repo/.git/HEAD", "x"); try put(s, Self.place + "/repo/begona/a.bin", "??")
        var owner = OriginContents.Owner(team: nil, ids: [Self.id]); owner.guests = [guest, "\(home)/\(Self.place)/repo/begona"]
        let pieces = OriginContents.read("\(home)/\(Self.place)", owner: owner, home: home).pieces
        #expect(pieces.first { $0.path == guest }?.reason == .guest && pieces.contains { $0.path == "\(home)/\(plugins)/data.bin" } && !pieces.contains { $0.path == "\(home)/\(plugins)" }, "\(pieces)")
        let t = Trace(bundleID: Self.id, sort: .yours, isGone: false, team: nil, ids: [Self.id], packages: [], parts: [])
        for x in [plugins, Self.place + "/repo"] { #expect(throws: SafetyError.self) { try t.confirm(URL(filePath: "\(home)/\(x)"), of: owner, in: s.workspace) } }
        try t.confirm(URL(filePath: "\(home)/\(plugins)/data.bin"), of: owner, in: s.workspace)
    }
    /// What an older version wrote down is read anew, but what it knew of apps that are gone by now is nowhere else.
    @Test func anUpdateForgetsNoAppThatIsGone() async throws {
        let s = try Sandbox(), first = try await OriginReader(s.workspace).read(after: nil)
        var old = first; old.facts.departed = [.init(program: Town.app(Self.id, "Fakestudio"), since: .now.addingTimeInterval(-9000))]
        var j = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any]); j["form"] = nil
        let was = try JSONDecoder().decode(OriginMemory.self, from: JSONSerialization.data(withJSONObject: j)), now = try await OriginReader(s.workspace).read(after: was)
        #expect(was.form == nil && now.form == OriginMemory.form && now.work.isWhole && now.facts.departed?.map(\.program.id) == [Self.id])
    }
    /// What the app wrote on its way out is told too.
    @Test func aByteWrittenAfterwardsIsTold() async throws {
        let (s, app) = try await studio(Self.rubbish)
        for i in [app.app] + app.leftovers { _ = try await s.remover().moveToTrash(i) }
        try put(s, Self.place + "/late", "1")
        let left = Remainder.of(app)
        #expect(left.count == 1 && left[0].why == .unknown && left[0].files == 1)
    }
}
