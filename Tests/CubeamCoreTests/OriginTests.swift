import Foundation
import Testing
@testable import CubeamCore

/// A Mac that does not exist: twenty programs with places of their own, and among them the tangle a test is about.
struct Town {
    static let home = "/Users/ali", start = 1_775_000_000
    typealias Program = OriginFacts.Program
    typealias Unit = OriginFacts.Unit
    var facts = OriginFacts()

    static func app(_ id: String, _ name: String, team: String = "AAAAAAAAAA", path: String? = nil, ids: [String] = [], names: [String] = [], groups: Set<String> = [], packages: Set<String> = [], spoken: Set<String> = [], words: Set<String> = []) -> Program {
        Program(id: id, name: name, path: path ?? "/Applications/\(name).app", team: team, ids: Set([id] + ids), groups: groups, names: Set([name.lowercased()] + names), spoken: spoken, words: words, packages: packages)
    }
    static func other(_ id: String, _ name: String, path: String? = nil, ids: [String] = [], names: [String] = [], spoken: Set<String> = [], words: Set<String> = []) -> Program { app(id, name, team: "BBBBBBBBBB", path: path, ids: ids, names: names, spoken: spoken, words: words) }

    /// `at`: the hours in which something in it came to be, counted from one common beginning.
    static func unit(_ place: String, _ at: [Int] = [0], _ mark: String? = nil, file: Bool = false, _ more: (inout Unit) -> Void = { _ in }) -> Unit {
        let t = at.map { start + $0 * 3600 }, minutes = Set(t.map { $0 / 60 })
        var u = Unit(path: place.hasPrefix("/") ? place : home + "/" + place, isFolder: !file, born: Date(timeIntervalSince1970: Double(t[0] / 60 * 60)), changed: Date(timeIntervalSince1970: Double(t.last! / 60 * 60)), looked: 5, births: minutes, changes: minutes)
        if let mark { u.marks = [mark: 5] }
        more(&u)
        return u
    }
    static func parts(_ all: (String, [Int], String?)...) -> (inout Unit) -> Void { { u in u.parts = all.map { unit(u.path + "/" + $0.0, $0.1, $0.2) } } }
    /// What nearly every program leaves in the home folder.
    static func usual(_ id: String, _ mark: String, _ at: [Int] = [0, 30, 90]) -> [Unit] {
        [unit("Library/Caches/\(id)", at, mark), unit("Library/HTTPStorages/\(id)", [at[0]], mark), unit("Library/Preferences/\(id).plist", [at.last!], file: true), unit("Library/Application Support/\(id)", at, mark)]
    }
    static let usualPlaces = ["Caches", "HTTPStorages", "Application Support"]

    init(_ programs: [Program], _ units: [Unit], _ more: (inout OriginFacts) -> Void = { _ in }) {
        facts.home = Self.home; facts.at = Date(timeIntervalSince1970: Double(Self.start + 400 * 3600))
        for n in 0..<20 {
            let id = "net.maker\(n).tool\(n)x", hour = 7 * n + 200
            facts.programs.append(Self.app(id, "Neighbour\(n)x", team: String(format: "NEIGHBOR%02d", n)))
            facts.units += Self.usual(id, "n\(n)", [-900 - 11 * n, hour, hour + 13 + n])
        }
        facts.programs += programs; facts.units += units; more(&facts)
    }

    /// The answers a place may get: a verdict, or "app:" with the one program it may go with.
    func check(_ place: String, _ allowed: String..., at line: SourceLocation = #_sourceLocation) { check(place, allowed, at: line) }
    func check(_ place: String, _ allowed: [String], at line: SourceLocation = #_sourceLocation) {
        let path = place.hasPrefix("/") ? place : Self.home + "/" + place
        guard let r = OriginJudge(facts).everything().first(where: { $0.path == path }) else { Issue.record("no such place", sourceLocation: line); return }
        let said = r.verdict == .app ? "app:\(r.owner?.id ?? "")" : r.verdict.rawValue
        #expect(allowed.contains(said), "\(place): \(said) for \(r.owner?.id ?? "-") with \(r.score) by \(r.traces.map { "\($0.reason) \(Int($0.bits))" })", sourceLocation: line)
    }
}

/// Whose is it? Every case here is a way to go wrong that was met on a real Mac or thought up beforehand; each of them once cost, or would cost, a living program its files.
@Suite struct OriginTests {
    private let paint = Town.app("com.fakemaker.paint", "Fakepaint"), draw = Town.app("com.fakemaker.draw", "Fakedraw")
    private var both: [OriginFacts.Unit] { Town.usual("com.fakemaker.paint", "m1") + Town.usual("com.fakemaker.draw", "m2", [5, 41, 77]) }

    // MARK: One maker, several programs

    @Test func aSharedContainerGoesWithNeither() {
        let place = "Library/Group Containers/group.com.fakemaker.common"
        let a = Town.app("com.fakemaker.paint", "Fakepaint", groups: ["group.com.fakemaker.common"]), b = Town.app("com.fakemaker.draw", "Fakedraw", groups: ["group.com.fakemaker.common"])
        let t = Town([a, b], both + [Town.unit(place, [0, 5], "m1")])
        t.check(place, "shared"); t.check("Library/Caches/com.fakemaker.paint", "app:com.fakemaker.paint"); t.check("Library/Caches/com.fakemaker.draw", "app:com.fakemaker.draw")
    }
    @Test func aMakersFolderIsTakenApart() {
        Town([paint, draw], both + [Town.unit("Library/Application Support/Fakemaker", [0, 5], "m1", Town.parts(("Paint", [0, 30], "m1"), ("Draw", [5, 41], "m2")))]).check("Library/Application Support/Fakemaker", "mixed", "shared", "unknown", "kept")
    }
    @Test func aGoneProgramsRelativeLives() {
        let t = Town([draw], both + [Town.unit("Library/Application Support/Fakemaker", [5, 41], "m2")])
        t.check("Library/Application Support/Fakemaker", "app:com.fakemaker.draw", "shared", "unknown", "kept"); t.check("Library/Caches/com.fakemaker.draw", "app:com.fakemaker.draw")
        t.check("Library/Caches/com.fakemaker.paint", "leftover", "kept", "shared")
    }
    @Test func aBetaBesideTheProgram() {
        let t = Town([paint], Town.usual("com.fakemaker.paint", "m1") + Town.usual("com.fakemaker.paint.beta", "m2", [5, 41, 77]))
        for f in Town.usualPlaces { t.check("Library/\(f)/com.fakemaker.paint.beta", "leftover", "kept", "shared", "unknown") }
    }
    /// The hour says one of them, the mark the other.
    @Test func twinsOfOneMaker() {
        let a = Town.app("com.fakemaker.edit", "Fakeedit"), b = Town.app("com.fakemaker.edit-next", "Fakeedit Next")
        Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [Town.unit("Library/Application Support/Zzpacks", [0, 30], "m2")]).check("Library/Application Support/Zzpacks", "shared", "unknown", "kept")
    }
    @Test func anUpdaterThatServesTwo() {
        let a = Town.app("com.fakemaker.web", "Fakeweb", ids: ["com.fakemaker.updater"]), b = Town.app("com.fakemaker.drive", "Fakedrive"), place = "Library/Application Support/Fakemaker/Updater"
        let updater = Town.unit(place, [0, 30, 90], "m1") { $0.agents = ["Fakeweb": 5]; $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/com.fakemaker.updater"] }
        Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [updater]).check(place, "shared", "unknown", "kept")
    }
    /// Chrome carries the updater inside, Drive only uses it. What the updater keeps, and what starts it, must not go with Chrome.
    @Test func whatStartsAnUpdaterThatServesTwo() {
        let id = "com.fakemaker.updater", a = Town.app("com.fakemaker.web", "Fakeweb", ids: [id]), b = Town.app("com.fakemaker.drive", "Fakedrive"), place = "Library/Application Support/Fakemaker/Updater"
        let its = [Town.unit(place, [0, 30, 90], "m1") { $0.agents = ["Fakeweb": 5]; $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/\(id)"] }, Town.unit("Library/Caches/\(id)", [0, 30], "m1"), Town.unit("Library/HTTPStorages/\(id)", [0], "m1"),
                   Town.unit("Library/LaunchAgents/\(id).wake.plist", [0], "m1", file: true), Town.unit("Library/LaunchAgents/com.fakemaker.wake.plist", [0], "m1", file: true) { $0.leadsTo = ["id:\(id)", "\(Town.home)/\(place)/U.app/Contents/MacOS/U"] }]
        let two = Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + its), one = Town([a], Town.usual(a.id, "m1") + its)
        for u in its.dropFirst() { two.check(u.path, "shared", "unknown", "kept"); one.check(u.path, "app:com.fakemaker.web") }
    }
    @Test func theHelperOfAGoneProgramBesideItsRelative() {
        let b = Town.app("com.fakemaker.player", "Fakeplayer"), place = "Library/Application Support/Fakeeditor"
        let folder = Town.unit(place, [0, 30, 90], "m1") { u in u.parts = [Town.unit(u.path + "/Logs", [0, 30], "m1"), Town.unit(u.path + "/Panel.app", [5]) { $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/com.fakemaker.panel"] }] }
        Town([b], Town.usual("com.fakemaker.fakeeditor", "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [folder]).check(place + "/Panel.app", "shared", "unknown", "kept", "leftover")
    }
    /// An old version's folder has nothing but its name to show; the one beside it, of the version in use, speaks for it. A name and a number alone still prove nothing.
    @Test func theFoldersOfOlderVersions() {
        let place = "Library/Application Support/Fakepaint", old = Town.unit(place + "2.1", [-3000]), new = Town.unit(place + "3.0", [0, 30, 90], "m1")
        Town([paint], both + [old, new]).check(place + "2.1", "app:com.fakemaker.paint")
        Town([paint], both + [old]).check(place + "2.1", "unknown", "shared", "kept")
    }

    // MARK: Who wrote it is not yet whose it is

    /// An editor writes for the extensions it runs, and another editor may run the same one. What bears the editor's own name is still its own.
    @Test(arguments: [true, false]) func whatAnExtensionKeeps(isAnotherEditorHere: Bool) {
        let a = Town.app("com.fakemaker.editor", "Fakeeditor", spoken: [".cache/fakeeditor-runtimes"]), b = Town.other("com.othermaker.writer", "Fakewriter")
        func extensions(_ of: String, _ mark: String, _ at: [Int]) -> OriginFacts.Unit { Town.unit(of, at, mark) { u in u.parts = [Town.unit(u.path + "/extensions", at, mark) { $0.marks = [mark: 40] }] } }
        var units = Town.usual(a.id, "m1") + [extensions(".fakeeditor", "m1", [0, 30, 90]), Town.unit(".zzhelper", [0, 30, 90], "m1"), Town.unit(".cache/zz-tools-mcp", [0, 30, 90], "m1"), Town.unit(".cache/fakeeditor-runtimes", [0, 30, 90], "m1")]
        if isAnotherEditorHere { units += Town.usual(b.id, "m2", [5, 41, 77]) + [extensions(".fakewriter", "m2", [5, 41, 77])] }
        let town = Town(isAnotherEditorHere ? [a, b] : [a], units)
        for place in [".zzhelper", ".cache/zz-tools-mcp"] { town.check(place, isAnotherEditorHere ? "shared" : "kept") }
        town.check(".cache/fakeeditor-runtimes", "app:com.fakemaker.editor"); town.check(".fakeeditor", "app:com.fakemaker.editor")
    }
    /// A library writes under its own name for every program that carries it.
    @Test func whatALibraryKeepsForSeveral() {
        let a = Town.app("com.fakemaker.paint", "Fakepaint", words: ["io.zzreport", "zzasync.log"]), b = Town.other("com.othermaker.writer", "Fakewriter", words: ["io.zzreport", "zzasync.log"])
        let units = Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [Town.unit("Library/Caches/io.zzreport", [0, 30, 90], "m1")]
        Town([a, b], units).check("Library/Caches/io.zzreport", "shared")
        // The only one here that carries it: the next one may come tomorrow, and nothing says whose it is.
        Town([a], units.filter { !$0.path.contains(b.id) }).check("Library/Caches/io.zzreport", "kept")
    }
    /// Another program's own code speaks of the folder this one wrote.
    @Test func whatAnotherProgramSpeaksOf() {
        let a = Town.app("com.fakemaker.paint", "Fakepaint"), b = Town.other("com.othermaker.writer", "Fakewriter", spoken: [".zzshared"])
        Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [Town.unit(".zzshared", [0, 30, 90], "m1")]).check(".zzshared", "shared", "unknown")
    }
    /// A gone editor went by another name than its inner one says. Marks and hours point to its other things, but nothing says so: they stay.
    @Test func theOtherNameOfAGoneEditor() {
        let b = Town.other("com.othermaker.writer", "Fakewriter"), at = [0, 30, 90]
        func extensions(_ of: String, _ mark: String, _ at: [Int]) -> OriginFacts.Unit { Town.unit(of, at, mark) { u in u.parts = [Town.unit(u.path + "/extensions", at, mark) { $0.marks = [mark: 40] }] } }
        let profile = Town.unit("Library/Application Support/Zzrenamed", at, "m1", Town.parts(("Local State", at, "m1"), ("Preferences", at, "m1"), ("GPUCache", at, "m1"), ("Cookies", at, "m1")))
        let town = Town([b], Town.usual("com.fakemaker.editor", "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [profile, extensions(".fakewriter", "m2", [5, 41, 77]), extensions(".zzrenamed", "m1", at), Town.unit(".zzrenamed-shared", at, "m1"), Town.unit(".zzhelper", at, "m1")])
        for x in ["Library/Application Support/Zzrenamed", ".zzrenamed", ".zzrenamed-shared"] { town.check(x, "kept") }
        town.check(".zzhelper", "shared", "kept"); town.check("Library/Caches/com.fakemaker.editor", "leftover")
    }
    @Test func anUpdaterThatServesOne() {
        let a = Town.app("com.fakemaker.web", "Fakeweb", ids: ["com.fakemaker.updater"]), place = "Library/Application Support/Fakemaker Updater"
        let updater = Town.unit(place, [0, 30, 90], "m1") { $0.agents = ["Fakeweb": 5]; $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/com.fakemaker.updater"] }
        Town([a], Town.usual(a.id, "m1") + [updater]).check(place, "app:com.fakemaker.web")
    }
    /// A small program carries the signed part of a terminal tool of the same maker: the tool's own home is not its.
    @Test func theHomeOfATerminalTool() {
        let a = Town.app("com.fakemaker.desk", "Fakedesk"), b = Town.app("com.fakemaker.link-handler", "Fake Link Handler", ids: ["com.fakemaker.fakecode"], names: ["fakecode"])
        let tool = Town.unit(".local/share/fakecode", [5, 41], "m2") { $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/com.fakemaker.fakecode"] }
        Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [tool]) { $0.lostTools["fakecode"] = Town.home + "/.local/share/fakecode/versions/1/x" }.check(".local/share/fakecode", "shared", "tool", "unknown", "kept")
    }
    @Test func aPlugInOfALivingMaker() {
        let place = "/Library/Audio/Plug-Ins/Components/Zzverb.component"
        let plugIn = Town.unit(place, [500]) { $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/com.fakemaker.zzverb"]; $0.packages = ["com.fakemaker.pkg.zzverb"] }
        Town([paint], Town.usual(paint.id, "m1") + [plugIn]).check(place, "shared", "unknown", "kept")
    }
    /// A folder brought by several packages goes with none of the programs alone.
    @Test func aFolderOfSeveralPackages() {
        let a = Town.app("com.fakemaker.lite", "Fakelite", packages: ["com.fakemaker.pkg.lite"]), place = "/Library/Application Support/Fakemaker Zz"
        let folder = Town.unit(place) { $0.packages = ["com.fakemaker.pkg.lite", "com.fakemaker.pkg.big"]; $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/com.fakemaker.big.daemon"] }
        Town([a], Town.usual(a.id, "m1") + [folder]).check(place, "shared", "unknown", "kept", "mixed")
    }

    // MARK: Names that mislead

    @Test func twoProgramsOfOneName() {
        let a = Town.app("com.fakeone.journal", "Fakejournal"), b = Town.other("org.faketwo.journal", "Fakejournal", path: "/Applications/Utilities/Fakejournal.app"), place = "Library/Application Support/Fakejournal"
        let usual = Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77])
        Town([a, b], usual + [Town.unit(place, [200])]).check(place, "shared", "unknown", "kept")
        // With traces of one of them it is told.
        Town([a, b], usual + [Town.unit(place, [5, 41, 77], "m2")]).check(place, "app:org.faketwo.journal")
    }
    @Test func aToolOfTheSameName() {
        let a = Town.app("com.fakemaker.fakectl", "Fakectl")
        Town([a], Town.usual(a.id, "m1") + [Town.unit(".fakectl", [0, 30], "m1")]) { $0.tools["fakectl"] = "/opt/homebrew/bin/fakectl" }.check(".fakectl", "shared", "tool", "unknown", "kept")
    }
    /// A launch entry with one program's name starts another one's helper.
    @Test func launchEntriesThatDoNotAgree() {
        let b = Town.other("com.fakeother.tool", "Faketool"), place = "Library/LaunchAgents/com.fakeother.tool.plist"
        Town([paint, b], Town.usual(paint.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [Town.unit(place, [5], "m2", file: true) { $0.leadsTo = ["/Applications/Fakepaint.app/Contents/MacOS/x"] }]).check(place, "shared", "app:com.fakeother.tool", "unknown", "kept")
        let c = Town.other("com.fakeother.sync", "Fakesync"), gone = "Library/LaunchAgents/com.fakemaker.gonesync.plist"
        Town([c], Town.usual(c.id, "m2", [5, 41, 77]) + [Town.unit(gone, [5], file: true) { $0.leadsTo = ["/Applications/Fakesync.app/Contents/Helpers/h"] }]).check(gone, "app:com.fakeother.sync", "shared", "kept", "unknown")
    }
    /// A program that knows many places by name, such as a cleaner, does not own them.
    @Test func speakingOfAPlaceIsNotOwningIt() {
        let a = Town.app("com.fakemaker.cleaner", "Fakecleaner", spoken: ["Library/Application Support/Zzfolder", "Library/Logs/Zzlogs"], words: ["Zzfolder", "Zzlogs"])
        let t = Town([a], Town.usual(a.id, "m1") + [Town.unit("Library/Application Support/Zzfolder"), Town.unit("Library/Logs/Zzlogs", [0, 30], "m9")])
        t.check("Library/Application Support/Zzfolder", "unknown", "shared", "kept"); t.check("Library/Logs/Zzlogs", "unknown", "shared", "kept")
    }
    @Test func aProgramThatChangedItsName() {
        let gone = Town.usual("com.fakemaker.windy", "m1") + [Town.unit("Library/Application Support/Zephyrus", [30, 60, 90], "m1"), Town.unit("Library/Caches/com.fakemaker.windy.helper", [30, 60], "m1")]
        Town([], gone).check("Library/Application Support/Zephyrus", "kept")
        let b = Town.other("org.faketwo.zephyrus", "Zephyrus")
        Town([b], gone + Town.usual(b.id, "m2", [5, 41, 77])).check("Library/Application Support/Zephyrus", "shared", "unknown", "kept", "app:org.faketwo.zephyrus")
        let new = Town.app("com.fakemaker.paint2", "Fakepaint 2", names: ["fakepaint"]), t = Town([new], Town.usual(new.id, "m1", [200, 230, 290]) + Town.usual("com.fakemaker.paint", "m1"))
        for f in Town.usualPlaces { t.check("Library/\(f)/com.fakemaker.paint", "app:com.fakemaker.paint2", "shared", "kept", "unknown") }
    }

    // MARK: One folder, many hands

    @Test func aGuestInAnotherOnesFolder() {
        let a = Town.app("com.fakemaker.browser1", "Fakebrowser"), b = Town.other("com.fakepass.vault", "Fakevault"), place = "Library/Application Support/Fakebrowser"
        var hosts = Town.unit(place + "/NativeMessagingHosts", [5], "m2"); hosts.parts = [Town.unit(place + "/NativeMessagingHosts/com.fakepass.vault.json", [5], "m2", file: true) { $0.speaksOf = ["/Applications/Fakevault.app"] }]
        let t = Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [Town.unit(place, [0, 30], "m1") { $0.parts = [Town.unit(place + "/Default", [0, 30], "m1"), hosts] }])
        t.check(place + "/NativeMessagingHosts/com.fakepass.vault.json", "app:com.fakepass.vault"); t.check(place + "/Default", "app:com.fakemaker.browser1")
    }
    /// The browser was never here; a password keeper made the folder for it.
    @Test func aFolderNamedAfterAProgramThatNeverWas() {
        let b = Town.other("com.fakepass.vault", "Fakevault"), place = "Library/Application Support/Fakebrowser"
        Town([b], Town.usual(b.id, "m2", [5, 41, 77]) + [Town.unit(place, [5], "m2") { $0.speaksOf = ["/Applications/Fakevault.app"]; $0.parts = [Town.unit(place + "/NativeMessagingHosts", [5], "m2")] }]).check(place, "app:com.fakepass.vault")
    }
    @Test func aGuestIsNotToldByItsMarkAlone() {
        let a = Town.app("com.fakemaker.pilot", "Fakepilot"), b = Town.other("com.fakeother.code", "Fakecode")
        let folder = Town.unit(".fakepilot", [0, 5, 30, 41]) { $0.marks = ["m1": 4, "m2": 4]; $0.parts = [Town.unit(".fakepilot/chats", [0, 30], "m1"), Town.unit(".fakepilot/data.db", [0, 30, 90], "m1", file: true), Town.unit(".fakepilot/logs", [5, 41, 77], "m2")] }
        let t = Town([a, b], Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [folder])
        t.check(".fakepilot/logs", "shared", "unknown", "kept"); t.check(".fakepilot", "mixed", "shared", "unknown", "kept")
    }
    @Test func aStoreManyWorkIn() {
        let a = Town.app("com.fakeone.aa", "Fakeaa"), b = Town.other("com.faketwo.bb", "Fakebb"), usual = Town.usual(a.id, "m1") + Town.usual(b.id, "m2", [5, 41, 77])
        let store = Town.unit("Library/Caches/some-sdk-store", [0, 5, 30, 41]) { $0.marks = ["m1": 3, "m2": 3]; $0.parts = [Town.unit("Library/Caches/some-sdk-store/a1", [0, 30], "m1"), Town.unit("Library/Caches/some-sdk-store/b1", [5, 41], "m2")] }
        Town([a, b], usual + [store]).check("Library/Caches/some-sdk-store", "mixed", "shared", "unknown", "kept")
        Town([a, b], usual + [Town.unit("Library/Zzsdk", [0, 30]) { $0.marks = ["m1": 3, "m2": 5, "m7": 4] }]).check("Library/Zzsdk", "shared", "unknown", "kept", "mixed")
    }
    @Test func aFolderOfAGoneAndALivingProgram() {
        let b = Town.other("com.fakeother.hrd", "Hrda"), place = "Library/Caches/ZzCrash"
        let folder = Town.unit(place, [0, 30, 90], "m1", Town.parts(("Windy", [0, 30], "m1"), ("Windy Helper", [30, 90], "m1"), ("Hrda", [-700], nil)))
        let t = Town([b], Town.usual("com.fakemaker.windy", "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [folder])
        t.check(place, "mixed", "shared", "unknown", "kept"); t.check(place + "/Hrda", "app:com.fakeother.hrd", "shared", "unknown", "kept"); t.check(place + "/Windy", "leftover")
    }

    // MARK: The person's own

    @Test func workMadeWithAProgramIsThePersons() {
        let a = Town.app("com.fakemaker.editor", "Fakeeditor")
        Town([a], Town.usual(a.id, "m1") + [Town.unit("my-shop", [0, 30, 90], "m1")]).check("my-shop", "person", "unknown", "kept", "shared")
    }
    /// The databases a person keeps in a program's folder stay when the program goes, and when it is long gone.
    @Test func databasesNeverGo() {
        let a = Town.app("com.fakemaker.dbapp", "Fakedbapp"), place = "Library/Application Support/Fakedbapp"
        let t = Town([a], Town.usual(a.id, "m1") + [Town.unit(place, [0, 30, 90], "m1", Town.parts(("Cache", [0, 30], "m1"), ("var", [0, 90], "m1")))]) { $0.treasure[Town.home + "/" + place] = ["var/mysql": "MySQL"] }
        t.check(place, "mixed"); t.check(place + "/var", "person"); t.check(place + "/Cache", "app:com.fakemaker.dbapp")
        let gone = "Library/Application Support/com.fakemaker.gonedb", g = Town([], Town.usual("com.fakemaker.gonedb", "m1")) { $0.treasure[Town.home + "/" + gone] = ["data": "MySQL"] }
        g.check(gone, "person", "kept", "unknown", "mixed"); g.check("Library/Caches/com.fakemaker.gonedb", "leftover")
    }
    /// The projects made with a gone program stay; what a living relative put into the same folder is not given away for that.
    @Test func aFolderBrokenUpForTheProjectsIsStillWeighed() {
        let place = "Library/Application Support/Fakeeditor", player = Town.app("com.fakemaker.player", "Fakeplayer")
        let parts = Town.parts(("Library", [0, 90], "m1"), ("Logs", [0, 30], "m1"), ("Panels", [5, 41], "m2"), ("Drivers", [5, 77], "m2"))
        let t = Town([player], Town.usual("com.fakemaker.fakeeditor", "m1") + Town.usual(player.id, "m2", [5, 41, 77]) + [Town.unit(place, [0, 30, 90], "m1", parts)]) { $0.treasure[Town.home + "/" + place] = ["Library/Users/guest/Projects": "work"] }
        t.check(place, "mixed"); t.check(place + "/Library", "person")
        for x in ["Panels", "Drivers"] { t.check(place + "/" + x, "shared", "unknown", "kept") }
        t.check("Library/Caches/com.fakemaker.fakeeditor", "leftover")
    }
    @Test func whatCouldNotBeReadSpeaksForNobody() {
        let shut = Town.unit("Library/Application Support/Zzlocked") { $0.looked = 0; $0.births = []; $0.changes = []; $0.born = nil; $0.changed = nil }
        Town([paint], Town.usual(paint.id, "m1") + [shut]).check("Library/Application Support/Zzlocked", "unknown", "kept")
    }

    // MARK: Coming and going

    @Test func installedAnewItKeepsItsOldFiles() {
        let t = Town([paint], Town.usual(paint.id, "m1", [-9000, -8000, 90]))
        for f in Town.usualPlaces { t.check("Library/\(f)/com.fakemaker.paint", "app:com.fakemaker.paint") }
    }
    @Test func twoCopiesOfOneProgram() {
        let t = Town([paint, Town.app("com.fakemaker.paint", "Fakepaint", path: "/Applications/Old/Fakepaint.app")], Town.usual(paint.id, "m1"))
        for f in Town.usualPlaces { t.check("Library/\(f)/com.fakemaker.paint", "app:com.fakemaker.paint", "shared", "kept") }
    }
    /// A tool started by hand never was among the apps, so nothing says that it is gone: its folder may hold the person's key to a service.
    @Test func aTerminalToolIsNotGone() {
        let tool = [Town.unit("Library/Application Support/com.fakemaker.cli", [0, 30], "m1"), Town.unit("Library/Caches/com.fakemaker.cli", [0, 30], "m1")]
        Town([], tool).check("Library/Application Support/com.fakemaker.cli", "kept", "unknown"); Town([], tool).check("Library/Caches/com.fakemaker.cli", "kept", "unknown")
        // Settings and a store that macOS makes for apps alone tell that it was one.
        Town([], tool + [Town.unit("Library/HTTPStorages/com.fakemaker.cli", [0], "m1")]).check("Library/Application Support/com.fakemaker.cli", "leftover")
    }
    /// Its own uninstaller took the program and most of its things; what is left has little to tell.
    @Test func goneByItsOwnUninstaller() {
        let entry = "/Library/LaunchDaemons/com.fakemaker.scan.daemon.plist"
        let t = Town([], [Town.unit(entry, file: true) { $0.leadsTo = ["/Library/Application Support/Fakescan/scand"]; $0.gone = ["/Applications/Fakescan.app"] }, Town.unit("/Library/Application Support/Fakescan"),
                          Town.unit("Library/Preferences/com.fakemaker.scan.plist", [0, 90], file: true), Town.unit("Library/Saved Application State/com.fakemaker.scan.savedState", [0, 90], "m1")])
        for p in [entry, "/Library/Application Support/Fakescan", "Library/Preferences/com.fakemaker.scan.plist"] { t.check(p, "leftover", "unknown", "kept") }
    }
    /// The same facts always give the same answer, in whatever order they were read.
    // MARK: Likely is not told

    /// What only came to be and was written to in the same hours stays, however well the hours fit. A name, an address or the app's own code has to say whose it is.
    @Test func whatOnlyCameAlongStays() {
        let a = Town.app("com.fakemaker.paint", "Fakepaint"), at = [0, 30, 90]
        let along = [Town.unit("Library/Caches/zz-sdk-events", at, "m1"), Town.unit(".zzserver", at, "m1"), Town.unit("Library/Logs/Zz Engine", at, "m1", Town.parts(("Paint", at, "m1"), ("Zz", at, "m1")))]
        for t in [Town([a], Town.usual(a.id, "m1") + along), Town([], Town.usual(a.id, "m1") + along)] {
            t.check("Library/Caches/zz-sdk-events", "kept"); t.check(".zzserver", "kept"); t.check("Library/Logs/Zz Engine/Zz", "kept")
            // In a folder nobody speaks for, the part that bears the name still goes, alone.
            t.check("Library/Logs/Zz Engine", "mixed"); t.check("Library/Logs/Zz Engine/Paint", "app:com.fakemaker.paint", "leftover")
        }
    }
    /// An empty folder with the app's name, made at an hour when the app did nothing.
    @Test func aNameAloneIsAGuess() {
        let a = Town.app("com.fakemaker.paint", "Fakepaint"), place = "Library/Application Support/Fakepaint"
        Town([a], Town.usual(a.id, "m1") + [Town.unit(place, [-700])]).check(place, "kept", "unknown"); Town([a], Town.usual(a.id, "m1") + [Town.unit(place, [0, 30], "m1")]).check(place, "app:com.fakemaker.paint")
    }
    /// A kit many apps are built with goes by its own name on every Mac. It came along with a gone app, and is not its.
    @Test func aKitIsNobodys() {
        let t = Town([], Town.usual("com.fakemaker.windy", "m1") + [Town.unit("/private/var/folders/zz/zz/C/com.github.Electron.helper", [0, 30], "m1")])
        t.check("/private/var/folders/zz/zz/C/com.github.Electron.helper", "kept", "shared", "unknown"); t.check("Library/Caches/com.fakemaker.windy", "leftover")
    }
    /// The helper of another program of the same maker, which is not known here.
    @Test func theHelperOfAnUnknownRelative() {
        let t = Town([], Town.usual("com.fakemaker.windy", "m1") + [Town.unit("Library/Caches/com.fakemaker.browser.helper", [0, 30], "m1"), Town.unit("Library/Caches/com.fakemaker.windy.helper", [0, 30], "m1"), Town.unit("Library/Caches/com.fakemaker.installer", [0, 30], "m1")])
        t.check("Library/Caches/com.fakemaker.browser.helper", "kept", "shared"); t.check("Library/Caches/com.fakemaker.windy.helper", "leftover"); t.check("Library/Caches/com.fakemaker.installer", "leftover")
    }
    /// Paint is here, but nobody knows of it. Draw of the same maker signed for Paint's container too, and works in a folder Paint made.
    @Test func whatBearsTheNameOfAnUnknownRelative() {
        let of = "Library/Group Containers/AAAAAAAAAA.", shared = "AAAAAAAAAA.com.fakemaker.paint", place = "Library/Application Support/FakePaint"
        let b = Town.app("com.fakemaker.draw", "Fakedraw", groups: [shared, "AAAAAAAAAA.com.fakemaker.draw"], spoken: [place])
        let units = Town.usual("com.fakemaker.fake-paint", "m1") + Town.usual(b.id, "m2", [5, 41, 77]) + [Town.unit(of + "com.fakemaker.paint", [5, 41]), Town.unit(of + "com.fakemaker.draw", [5, 41]), Town.unit(place, [5, 41, 77], "m2")]
        let t = Town([b], units)
        t.check(of + "com.fakemaker.paint", "kept", "shared"); t.check(place, "kept", "shared", "leftover"); t.check(of + "com.fakemaker.draw", "app:com.fakemaker.draw")
    }
    /// A tool for testing keeps a browser of its own in a folder that bears the browser's name. Its settings are not those of the browser in Applications.
    @Test func aCopySomebodyElseKeeps() {
        let a = Town.app("org.fakefox.fakefox", "Fakefox"), own = "Library/Preferences/org.fakefox.nightlyunofficial.plist", place = "Library/Caches/zz-playwright"
        let t = Town([a], Town.usual(a.id, "m1") + [Town.unit(own, [5], file: true), Town.unit(place, [5]) { $0.parts = [Town.unit(place + "/fakefox-1555", [5]) { $0.parts = [Town.unit(place + "/fakefox-1555/fakefox", [5])] }] }]) {
            $0.elsewhere = ["org.fakefox.nightlyunofficial": Town.home + "/" + place + "/fakefox-1555/fakefox/Nightly.app"]
        }
        t.check(own, "app:org.fakefox.nightlyunofficial", "kept", "shared", "unknown"); t.check("Library/Preferences/org.fakefox.fakefox.plist", "app:org.fakefox.fakefox")
        // What lies in the browser's own folder is its.
        let part = Town([a], Town.usual(a.id, "m1") + [Town.unit(own, [5], file: true), Town.unit("Library/Application Support/Fakefox", [0, 30, 90], "m1")]) { $0.elsewhere = ["org.fakefox.nightlyunofficial": Town.home + "/Library/Application Support/Fakefox/Nightly.app"] }
        part.check(own, "app:org.fakefox.fakefox")
    }

    /// Nothing with an inner name is left of it, but its folder says itself from which app it ran. Everything that makes this doubtful makes it stay.
    @Test(arguments: ["gone", "here", "other place", "moved", "renamed", "two apps", "once", "other name", "yesterday", "successor", "of macOS"]) func aFolderThatSaysWhereItRan(_ how: String) {
        let place = "Library/Application Support/Zephyrus", app = "/Applications/Zephyrus.app", day = { (h: Int) in Date(timeIntervalSince1970: Double(Town.start + h * 3600)) }
        var said = [app: [day(30), day(90)]], more: [OriginFacts.Program] = [], units: [OriginFacts.Unit] = [], name = place
        switch how {
        case "here": more = [Town.other("org.faketwo.zephyrus", "Zephyrus")]
        case "other place": more = [Town.other("org.faketwo.zephyrus", "Zephyrus", path: Town.home + "/Applications/Zephyrus.app")]
        case "renamed": more = [Town.other("org.faketwo.windy", "Fakewindy", names: ["zephyrus"])]
        case "two apps": said["/Applications/Fakewindy.app"] = [day(80)]
        case "once": said[app] = [day(90)]
        case "other name": name = "Library/Application Support/Fakewindy"
        case "yesterday": said[app] = [day(30), day(380)]
        case "successor": let b = Town.other("org.faketwo.windy", "Fakewindy"); more = [b]; units = Town.usual(b.id, "m9", [5, 41, 77])
        default: break
        }
        let t = Town(more, units + [Town.unit(name, [30, 60, 90], "m9") { $0.runsFrom = said }, Town.unit(".zephyrus", [31, 61], "m9"), Town.unit("Library/Caches/Zephyrus-notes", [500])]) {
            if how == "moved" { $0.moved = [app] }; if how == "of macOS" { $0.ofSystem = ["zephyrus"] }
        }
        guard how == "gone" else { return t.check(name, "app:org.faketwo.zephyrus", "app:org.faketwo.windy", "shared", "kept", "unknown", "macOS") }
        t.check(name, "leftover"); t.check(".zephyrus", "leftover"); t.check("Library/Caches/Zephyrus-notes", "unknown", "kept", "shared")
        #expect(OriginJudge(t.facts).everything().first { $0.path.hasSuffix(place) }?.owner?.was == app)
    }
    /// Where a name of an app stands in a file decides whether it counts.
    @Test func theInsideOfAnAppInAFile() {
        func named(_ s: String) -> Set<String> { OwnCode.named(in: Data(s.utf8)) }
        #expect(named("x file:///Applications/Fake%20Studio.app/Contents/Resources/a.js y") == ["/Applications/Fake Studio.app"])
        #expect(named("\u{0}\u{12}/Applications/Fake/Fakepaint.app/Contents/MacOS/Fakepaint\u{0}") == ["/Applications/Fake/Fakepaint.app"])
        for s in ["/System/Applications/Notes.app/Contents/a", "/Volumes/Old/Applications/Fakepaint.app/Contents/a", "/Users/ali/Applications/Fakepaint.app/Contents/a", "opened /Applications/Fakepaint.app", "/Applications/a\nb.app/Contents/x", "/Applications/A.app and /Applications/B.app/Contents", "/Applications/"] { #expect(named(s).isEmpty, "\(s)") }
    }

    @Test func theOrderDoesNotMatter() {
        var f = Town([paint, draw], both + [Town.unit("Library/Application Support/Fakemaker", [0, 5], "m1"), Town.unit("Library/Application Support/Zzpacks", [0, 30], "m2")]).facts
        func answers() -> [String] { OriginJudge(f).everything().map { "\($0.path) \($0.verdict) \($0.owner?.id ?? "") \(($0.score * 100).rounded())" }.sorted() }
        let first = answers(); f.programs.reverse(); f.units.reverse()
        #expect(answers() == first)
    }
}

/// What the judge decided, asked for by a place or by a name.
struct OriginBookTests {
    private let paint = Town.app("com.fakemaker.paint", "Fakepaint"), draw = Town.other("com.othermaker.draw", "Fakedraw")
    private var book: OriginBook {
        let shared = "Library/Group Containers/group.com.fakemaker.common", a = Town.app("com.fakemaker.paint", "Fakepaint", groups: ["group.com.fakemaker.common"]), c = Town.app("com.fakemaker.cut", "Fakecut", groups: ["group.com.fakemaker.common"])
        let units = Town.usual(a.id, "m1") + Town.usual(c.id, "m3", [9, 50, 81]) + Town.usual("com.gonemaker.write", "m4", [-800, -790, -770])
            + [Town.unit(shared, [0, 5], "m1"), Town.unit("Library/Application Support/Qqqqq", [-3000]), Town.unit("Library/Caches/com.apple.zzz", [0]), Town.unit(".fakectl", [-2000])]
        return OriginBook(OriginJudge(Town([a, c], units) { $0.tools["fakectl"] = "/opt/homebrew/bin/fakectl" }.facts))
    }
    @Test func everyPlaceHasOneAnswer() {
        let b = book, home = Town.home + "/"
        #expect(b.at(home + "Library/Caches/com.fakemaker.paint")?.whose == .app("Fakepaint"))
        #expect(b.at(home + "Library/Caches/com.fakemaker.paint/deep/inside")?.id == "com.fakemaker.paint")
        #expect(b.at(home + "Library/Caches/com.fakemaker.paint")?.proof.contains(.innerName) == true)
        if case .gone? = b.at(home + "Library/Caches/com.gonemaker.write")?.whose {} else { Issue.record("\(String(describing: b.at(home + "Library/Caches/com.gonemaker.write")))") }
        #expect(b.at(home + "Library/Caches/com.apple.zzz")?.whose == .macOS)
        #expect(b.at(home + ".fakectl")?.whose == .tool("fakectl"))
        guard case .shared(let names)? = b.at(home + "Library/Group Containers/group.com.fakemaker.common")?.whose else { Issue.record("not shared"); return }
        #expect(Set(names) == ["Fakepaint", "Fakecut"])
    }
    /// Without a proof nobody is named as the owner.
    @Test func whatNobodyCanProveIsSaid() {
        let a = book.at(Town.home + "/Library/Application Support/Qqqqq")
        if case .unknown? = a?.whose { #expect(a?.id == nil && a?.proof.isEmpty == true) } else { Issue.record("\(String(describing: a))") }
        #expect(book.at(Town.home + "/Documents/Diplom") == nil && book.named("Diplom") == nil)
    }
    @Test func byNameOnlyWhereOneOwnerIsMeant() {
        guard case .one(let a)? = book.named("com.fakemaker.paint") else { Issue.record("\(String(describing: book.named("com.fakemaker.paint")))"); return }
        #expect(a.whose == .app("Fakepaint") && a.paths.count == 4)
        let two = Town([paint, draw], Town.usual(paint.id, "m1") + Town.usual(draw.id, "m2", [5, 41, 77]) + [Town.unit("Library/Application Support/com.fakemaker.paint/Zcache", [0, 30], "m1"), Town.unit("Library/Application Support/com.othermaker.draw/Zcache", [5, 41], "m2")])
        guard case .several(let all)? = OriginBook(OriginJudge(two.facts)).named("Zcache") else { Issue.record("one of two was picked"); return }
        #expect(all.count == 2)
    }
    @Test func aFolderOfManyIsNobodys() {
        #expect(book.isShelf(Town.home + "/Library/Caches") && !book.isShelf(Town.home + "/Library/Caches/com.fakemaker.paint"))
    }
}
