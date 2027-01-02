import Foundation
import Testing
@testable import CubeamCore

/// Made-up apps thrown into a made-up Trash. What is watched are real folders, and what macOS says about them.
@Suite struct LeftDeskTests {
    static let id = "com.fakemaker.fakestudio", other = "net.othermaker.other", cube = "uz.cubeam.sinov"

    final class Heard: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [AppWatch.News] = []
        func add(_ n: AppWatch.News) { lock.withLock { all.append(n) } }
        func take<T>(_ what: (AppWatch.News) -> [T]) -> [T] { lock.withLock { all.flatMap(what) } }
        /// Until something of the kind was told, at most ten seconds or so many.
        func wait<T>(_ count: Int = 1, seconds: Int = 10, _ what: (AppWatch.News) -> [T]) async -> [T] {
            for _ in 0..<seconds * 20 where take(what).count < count { try? await Task.sleep(for: .milliseconds(50)) }
            return take(what)
        }
    }
    /// Stands still but for what passes on purpose: on a busy Mac a test itself takes a minute.
    final class Clock: @unchecked Sendable { private let lock = NSLock(); private var time = Date.now; func set(_ d: Date) { lock.withLock { time = d } }; func pass(_ s: Double) { lock.withLock { time += s } }; var now: Date { lock.withLock { time } } }

    struct Town {
        let s: Sandbox, heard = Heard(), clock = Clock()
        var trash: URL { s.workspace.trashOverride! }
        var folder: URL { s.workspace.applicationFolders[0] }
        init() throws { s = try Sandbox(); try s.fm.createDirectory(at: s.workspace.trashOverride!, withIntermediateDirectories: true) }

        func app(_ name: String, _ id: String, in place: URL? = nil, version: String = "1") throws -> URL {
            let url = (place ?? folder).appending(path: "\(name).app"), c = url.appending(path: "Contents")
            try s.fm.createDirectory(at: c.appending(path: "MacOS"), withIntermediateDirectories: true)
            try Data("#!/bin/sh".utf8).write(to: c.appending(path: "MacOS/\(name)"))
            try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": name, "CFBundleVersion": version], format: .xml, options: 0).write(to: c.appending(path: "Info.plist"))
            return url
        }
        static let kinds = ["Library/Caches/ID/Cache.db", "Library/Saved Application State/ID.savedState/windows.plist", "Library/Logs/ID/a.txt"]
        /// What such an app leaves, about two megabytes.
        func leave(_ id: String) throws { for (n, k) in Self.kinds.enumerated() { try s.file(k.replacing("ID", with: id), bytes: n == 0 ? 2_000_000 : 100) } }
        func files(_ id: String) -> Int { Self.kinds.count { s.exists(s.workspace.home.appending(path: $0.replacing("ID", with: id))) } }

        func watch() -> AppWatch { AppWatch(s.workspace) { [heard] in heard.add($0) } }
        func desk(running: Set<String> = [], copies: [String] = [], closing: Closing? = nil) -> LeftDesk { LeftDesk(s.workspace, id: LeftDeskTests.cube, runningApps: { running }, copies: { _ in copies }, now: { [clock] in clock.now }, closing: closing, patience: .milliseconds(300)) }
        func move(_ a: URL, _ b: URL) throws { try s.fm.moveItem(at: a, to: b) }
        /// Thrown away as Finder does it, seen, and a minute later.
        func thrown(_ apps: URL..., wait: Double = 61) async throws -> [ThrownApp] {
            for a in apps { try move(a, trash.appending(path: a.lastPathComponent)) }
            let t = await heard.wait(apps.count) { $0.thrown }
            clock.set(t.map(\.at).max() ?? .now); clock.pass(wait)
            return t
        }
        func order(_ offers: [LeftOffer]) -> LeftOrder { LeftOrder(apps: offers.map(\.app), items: Set(offers.compactMap { $0.files?.item })) }
    }

    // MARK: Seeing it

    @Test func theTrashIsSeenAndOtherPlacesAreNot() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), b = try t.app("Other", Self.other), w = t.watch()
        defer { w.stop() }
        #expect(Set(w.here.map(\.id)) == [Self.id, Self.other])
        let aside = t.s.root.appending(path: "Aside")
        try t.s.fm.createDirectory(at: aside, withIntermediateDirectories: true)
        // Renamed, moved elsewhere and erased outright: nothing was thrown away.
        let renamed = t.folder.appending(path: "Yangi nom.app"), mark = try #require(FileMark(b))
        try t.move(b, renamed); try t.move(a, aside.appending(path: "Fakestudio.app"))
        try? await Task.sleep(for: .seconds(1))
        #expect(t.heard.take { $0.thrown }.isEmpty && t.heard.take { $0.returned }.isEmpty)
        // Under its new name it is still the same.
        try t.move(renamed, t.trash.appending(path: "Yangi nom 12.30.app"))
        let one = await t.heard.wait { $0.thrown }
        #expect(one.map(\.id) == [Self.other] && one.first?.mark == mark && one.first?.name == "Yangi nom" && one.first?.from == renamed.path)
        try t.move(t.trash.appending(path: "Yangi nom 12.30.app"), b)
        #expect(await t.heard.wait { $0.returned }.map(\.mark) == [mark])
        try t.s.fm.removeItem(at: b)
        try? await Task.sleep(for: .seconds(1))
        #expect(t.heard.take { $0.thrown }.count == 1 && w.here.isEmpty)
    }
    /// macOS calls the old one deleted while it only changed places with the new one.
    @Test func anUpdateInPlaceIsNoThrowingAway() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), fresh = try t.app("Fakestudio", Self.id, in: t.s.root.appending(path: "Yangi"), version: "2"), w = t.watch()
        defer { w.stop() }
        let new = try #require(FileMark(fresh))
        #expect(renamex_np(fresh.path, a.path, UInt32(RENAME_SWAP)) == 0)
        #expect(await t.heard.wait { $0.came }.map(\.mark) == [new])
        try t.s.fm.removeItem(at: fresh)
        try? await Task.sleep(for: .seconds(1))
        #expect(t.heard.take { $0.thrown }.isEmpty && w.here.map(\.mark) == [new])
    }
    /// The folder of a vendor goes as a whole, and the app in it with it.
    @Test func anAppInAFolderOfItsMakerIsSeenToo() async throws {
        let t = try Town(), place = t.folder.appending(path: "Fake Maker"), _ = try t.app("Fakestudio", Self.id, in: place), w = t.watch()
        defer { w.stop() }
        try t.move(place, t.trash.appending(path: "Fake Maker"))
        #expect(await t.heard.wait { $0.thrown }.map(\.id) == [Self.id])
    }
    /// One that is still being copied has no inner name at first, and its folder says nothing more when it has.
    @Test func oneThatIsBeingInstalledIsKnownWhenItIsComplete() async throws {
        let t = try Town(), w = t.watch()
        defer { w.stop() }
        try t.s.fm.createDirectory(at: t.folder.appending(path: "Fakestudio.app"), withIntermediateDirectories: true)
        try? await Task.sleep(for: .seconds(1))
        #expect(w.here.isEmpty)
        _ = try t.app("Fakestudio", Self.id)
        // It is looked at again after 6 s, 12, 24 and so on up to 192. A test that a busy Mac holds up misses the first of these.
        #expect(await t.heard.wait(seconds: 200) { $0.came }.map(\.id) == [Self.id])
    }

    // MARK: Offering it

    /// Installed today, never read before, and used until a minute ago.
    @Test func whatAnAppOfTodayLeftIsOfferedAfterAMinute() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), _ = try t.app("Other", Self.other), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id); try t.leave(Self.other)
        let gone = try await t.thrown(a, wait: 0), early = try await t.desk().look(gone)
        #expect(early.offers.isEmpty && early.later == gone)
        t.clock.pass(61)
        let look = try await t.desk().look(gone), offer = try #require(look.offers.first)
        #expect(look.later.isEmpty && offer.app.name == "Fakestudio" && offer.inner == nil && offer.files!.size >= 2_000_000 && offer.files!.places == Town.kinds.count)
        let out = await t.desk().move(t.order(look.offers))
        #expect(out.size == offer.files!.size && out.stayed == 0 && out.apps == gone && t.files(Self.id) == 0 && t.files(Self.other) == Town.kinds.count)
        // Nothing is erased: all of it lies in the Trash, and the main window knows whose it is.
        let waiting = LeftDesk.waiting(in: t.s.workspace, id: Self.cube)
        #expect(waiting.flatMap(\.moves).count == Town.kinds.count && waiting.allSatisfy { r in r.moves.allSatisfy { t.s.exists($0.to) } })
        let back = t.desk().bringBack([gone[0].mark])
        #expect(back.size == out.size && !back.isPartial && t.files(Self.id) == Town.kinds.count && LeftDesk.waiting(in: t.s.workspace, id: Self.cube).isEmpty)
    }
    /// The ten minutes and the three days hold for everybody who has not seen it in the Trash.
    @Test func whoeverDidNotSeeItWaitsAsBefore() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), _ = try t.app("Other", Self.other)
        try t.leave(Self.id)
        let before = try await OriginReader(t.s.workspace).read(after: nil)
        try t.move(a, t.trash.appending(path: "Fakestudio.app"))
        let facts = try await OriginReader(t.s.workspace).read(after: before).facts
        #expect(facts.departed?.map(\.program.id) == [Self.id])
        #expect(try await AppScanner(t.s.workspace, runningApps: []).scan(only: Self.id, facts: facts) { _ in }.isEmpty)
    }
    enum Case: String, CaseIterable { case replaced, replacedLate, secondCopy, onADisk, running, putBack, emptied, another }
    @Test(arguments: Case.allCases) func nothingIsOfferedUnlessAllConditionsHold(_ c: Case) async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id)
        if c == .secondCopy { _ = try t.app("Fakestudio 2", Self.id) }
        let gone = try await t.thrown(a, wait: 0), bin = t.trash.appending(path: "Fakestudio.app")
        var desk = t.desk()
        switch c {
        // The old one by way of the Trash, the new one at once or forty seconds later.
        case .replaced: _ = try t.app("Fakestudio", Self.id, version: "2"); t.clock.pass(61)
        case .replacedLate: t.clock.pass(40); #expect(try await desk.look(gone).offers.isEmpty); _ = try t.app("Fakestudio", Self.id, version: "2"); t.clock.pass(21)
        case .secondCopy: t.clock.pass(61)
        case .onADisk: desk = t.desk(copies: [try t.app("Fakestudio", Self.id, in: t.s.root.appending(path: "Disk")).path]); t.clock.pass(61)
        case .running: desk = t.desk(running: ["com.fakemaker.FakeStudio"]); t.clock.pass(61)
        case .putBack: try t.move(bin, a); t.clock.pass(61)
        case .emptied: try t.s.fm.removeItem(at: bin); t.clock.pass(61)
        // Another thing took its name in the Trash.
        case .another: try t.move(bin, t.s.root.appending(path: "x.app")); _ = try t.app("Fakestudio", Self.id, in: t.trash); try t.s.fm.removeItem(at: t.s.root.appending(path: "x.app")); t.clock.pass(61)
        }
        let look = try await desk.look(gone)
        #expect(look.offers.isEmpty && look.later.isEmpty == (c != .running) && t.files(Self.id) == Town.kinds.count)
    }
    /// In Cubeam's own window it was shown what stays, and that is not asked about a second time.
    @Test func whatCubeamItselfTookAwayIsNotAskedAbout() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id)
        let gone = try await t.thrown(a), app = try #require(gone.first)
        TrashLedger.save([Removed(item: CleanItem(url: a, kind: .junk, name: "Fakestudio", group: "", size: 1, verdict: .review), moves: [.init(from: a, to: URL(filePath: app.to), mark: app.mark)])], to: TrashLedger.file(in: t.s.workspace, id: Self.cube))
        #expect(try await t.desk().look(gone) == LeftDesk.Look() && t.desk().refusal(app) == .notOurs)
    }
    /// Between the window and the press the app came back, or a new one stands there.
    @Test(arguments: [true, false]) func thePressAsksOnceMore(isNew: Bool) async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id)
        let gone = try await t.thrown(a), look = try await t.desk().look(gone)
        #expect(look.offers.count == 1)
        if isNew { _ = try t.app("Fakestudio", Self.id, version: "2") } else { try t.move(URL(filePath: gone[0].to), a) }
        let out = await t.desk().move(t.order(look.offers))
        #expect(out.size == 0 && out.apps.isEmpty && out.stayed > 0 && !out.why.isEmpty && t.files(Self.id) == Town.kinds.count)
    }
    @Test func threeAppsGoTogether() async throws {
        let t = try Town(), ids = ["com.fakemaker.fakestudio", "net.othermaker.other", "org.thirdmaker.third"], names = ["Fakestudio", "Other", "Third"]
        let apps = try zip(names, ids).map { try t.app($0, $1) }, w = t.watch()
        defer { w.stop() }
        for i in ids { try t.leave(i) }
        let gone = try await t.thrown(apps[0], apps[1], apps[2]), look = try await t.desk().look(gone)
        #expect(Set(look.offers.map(\.app.id)) == Set(ids))
        // One of them was unticked.
        var order = t.order(look.offers)
        let stays = try #require(look.offers.first { $0.app.id == ids[1] })
        order.items.remove(stays.files!.item)
        let out = await t.desk().move(order)
        #expect(out.apps.count == 2 && t.files(ids[0]) == 0 && t.files(ids[1]) == Town.kinds.count && t.files(ids[2]) == 0)
    }
    /// Of two apps of one maker one stays, and what they share stays with it.
    @Test func theOtherAppOfTheSameMakerLosesNothing() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), _ = try t.app("Fakepaint", "com.fakemaker.fakepaint"), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id); try t.leave("com.fakemaker.fakepaint")
        let shared = try t.s.file("Library/Application Support/Fakemaker/Shared/state.json", bytes: 3_000_000)
        let look = try await t.desk().look(try await t.thrown(a))
        #expect(look.offers.count == 1)
        _ = await t.desk().move(t.order(look.offers))
        #expect(t.files(Self.id) == 0 && t.files("com.fakemaker.fakepaint") == Town.kinds.count && t.s.exists(shared))
    }
    @Test func littleIsNotAskedAboutAndNeitherAreOurOwn() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), own = try t.app("Cubeam", "uz.cubeam.app"), apple = try t.app("Pages", "com.apple.pages"), w = t.watch()
        defer { w.stop() }
        try t.s.file("Library/Caches/\(Self.id)/Cache.db", bytes: 5000)
        for i in ["uz.cubeam.app", "com.apple.pages"] { try t.leave(i) }
        let gone = try await t.thrown(a, own, apple), look = try await t.desk().look(gone)
        #expect(gone.count == 3 && look.offers.isEmpty && look.later.isEmpty)
    }
    /// The memory of the app is a thing of its own, and the person's work is one that is never ticked by us.
    @Test func innerDataIsApartAndWorkStays() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch(), place = "Library/Application Support/\(Self.id)"
        defer { w.stop() }
        try t.leave(Self.id)
        for f in ["CURRENT", "LOCK", "MANIFEST-000001", "000003.log"] { try t.s.file(place + "/Local Storage/leveldb/" + f, bytes: 700_000) }
        let work = try t.s.file(place + "/Exports/hisobot.docx", bytes: 12_000_000)
        let look = try await t.desk().look(try await t.thrown(a)), offer = try #require(look.offers.first)
        #expect((offer.yours?.size ?? 0) >= 12_000_000 && offer.size > (offer.files?.size ?? 0))
        _ = await t.desk().move(t.order(look.offers))
        #expect(t.files(Self.id) == 0 && t.s.exists(work))
        let out = await t.desk().move(LeftOrder(apps: [offer.app], items: [try #require(offer.yours).item]))
        #expect(out.stayed == 0 && !t.s.exists(work))
        #expect(try #require(offer.inner).item != offer.files?.item && t.s.exists(t.s.workspace.home.appending(path: place + "/Local Storage/leveldb/CURRENT")))
    }

    /// An app made with Electron, thrown away: whoever puts it in again is still signed in.
    @Test func signInsStayUnlessTheyAreTicked() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch(), place = "Library/Application Support/\(Self.id)"
        defer { w.stop() }
        let signIns = [place + "/Cookies", place + "/Cookies-journal", place + "/Network/Cookies", "Library/HTTPStorages/\(Self.id)/httpstorages.sqlite", "Library/HTTPStorages/\(Self.id).binarycookies", "Library/Cookies/\(Self.id).binarycookies"]
        let rest = [place + "/Local State", place + "/Preferences", place + "/GPUCache/data_0", place + "/Network/TransportSecurity", "Library/Caches/\(Self.id)/Cache.db"]
        for x in signIns { try t.s.file(x, bytes: 5000) }
        for x in rest { try t.s.file(x, bytes: 700_000) }
        func there(_ all: [String]) -> Int { all.count { t.s.exists(t.s.workspace.home.appending(path: $0)) } }
        let look = try await t.desk().look(try await t.thrown(a)), offer = try #require(look.offers.first), inner = try #require(offer.inner)
        let out = await t.desk().move(t.order(look.offers))
        #expect(out.stayed == 0 && there(rest) == 0 && there(signIns) == signIns.count)
        let more = await t.desk().move(LeftOrder(apps: [offer.app], items: [inner.item]))
        #expect(more.stayed == 0 && there(signIns) == 0)
        let back = t.desk().bringBack([offer.app.mark])
        #expect(!back.isPartial && there(signIns) == signIns.count && there(rest) == rest.count)
    }
    /// Programs that run, by their place, and what was asked of them.
    final class Helpers: @unchecked Sendable {
        private let lock = NSLock()
        private var open: Set<String>, heard: [String] = []
        let stubborn: Bool, then: @Sendable () -> Void
        init(_ open: [URL], stubborn: Bool = false, then: @escaping @Sendable () -> Void = {}) { self.open = Set(open.map { SafetyGuard.canonical($0).path }); self.stubborn = stubborn; self.then = then }
        var asked: [String] { lock.withLock { heard } }
        var closing: Closing {
            Closing(ask: { place in
                self.lock.withLock { self.heard.append(place); if !self.stubborn { self.open = self.open.filter { $0.lowercased() != place } } }
                self.then()
            }, running: { self.lock.withLock { self.open } })
        }
    }
    /// Found on the virtual Mac on 2026-12-31: `FigmaAgent.app` lies among the leftovers, outlives the app and starts at every login.
    @Test(arguments: [false, true]) func aHelperThatStillRunsIsClosedFirst(isStubborn: Bool) async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), b = try t.app("Other", Self.other), w = t.watch(), support = t.s.workspace.library.appending(path: "Application Support")
        defer { w.stop() }
        try t.leave(Self.id); try t.leave(Self.other)
        // The same helper works for an app that stays, and a third one lies in what was not ticked.
        let agent = try t.app("Fakeagent", Self.id + ".agent", in: t.s.workspace.library.appending(path: "Caches/\(Self.id)")), twin = try t.app("Fakeagent", Self.id + ".agent", in: support.appending(path: "org.thirdmaker.third"))
        let unticked = try t.app("Fakeagent", Self.other + ".agent", in: t.s.workspace.library.appending(path: "Caches/\(Self.other)"))
        let gone = try await t.thrown(a, b), look = try await t.desk().look(gone), helpers = Helpers([agent, twin, unticked], stubborn: isStubborn)
        let mine = try #require(look.offers.first { $0.app.id == Self.id }?.files), others = try #require(look.offers.first { $0.app.id == Self.other })
        #expect(await t.desk(closing: helpers.closing).move(LeftOrder(apps: gone, items: ["yoʻq"])).apps.isEmpty && helpers.asked.isEmpty)
        var out = await t.desk(closing: helpers.closing).move(LeftOrder(apps: gone, items: [mine.item]))
        #expect(helpers.asked == [SafetyGuard.canonical(t.s.workspace.library.appending(path: "Caches/\(Self.id)/Fakeagent.app")).path.lowercased()])
        #expect(t.s.exists(agent) == isStubborn && t.s.exists(twin) && t.s.exists(unticked))
        #expect(isStubborn ? out.apps.isEmpty && out.stayed == mine.places && out.why == SafetyError.notClosed.localizedDescription : out.stayed == 0 && out.apps.map(\.id) == [Self.id])
        // The row of the other app goes on without it.
        guard isStubborn else { return }
        out = await t.desk(closing: Helpers([agent], stubborn: true).closing).move(LeftOrder(apps: gone, items: [mine.item, others.files!.item]))
        #expect(out.apps.map(\.id) == [Self.other] && out.stayed == mine.places && t.s.exists(agent) && !t.s.exists(unticked))
    }
    /// While a helper was closing the app was put back.
    @Test func afterTheClosingAllIsAskedOnceMore() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id)
        let agent = try t.app("Fakeagent", Self.id + ".agent", in: t.s.workspace.library.appending(path: "Caches/\(Self.id)"))
        let gone = try await t.thrown(a), look = try await t.desk().look(gone), bin = URL(filePath: gone[0].to)
        let helpers = Helpers([agent]) { try? FileManager.default.moveItem(at: bin, to: a) }
        let out = await t.desk(closing: helpers.closing).move(t.order(look.offers))
        #expect(helpers.asked.count == 1 && out.apps.isEmpty && out.stayed > 0 && t.files(Self.id) == Town.kinds.count && t.s.exists(agent))
    }

    // MARK: The way back

    /// The app was put back and has made something new meanwhile: that is never replaced, and the rest comes back.
    @Test func anOccupiedPlaceIsNotTouched() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id)
        let gone = try await t.thrown(a), look = try await t.desk().look(gone)
        _ = await t.desk().move(t.order(look.offers))
        #expect(LeftDesk.apps(in: t.s.workspace, id: Self.cube) == gone)
        try t.move(URL(filePath: gone[0].to), a)
        #expect(await t.heard.wait { $0.returned }.map(\.mark) == [gone[0].mark])
        let place = LeftDesk.waiting(in: t.s.workspace, id: Self.cube).flatMap(\.moves).first { $0.from.path.contains("/Caches/") }!.from
        try t.s.fm.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("yangi".utf8).write(to: place)
        let back = t.desk().bringBack([gone[0].mark])
        #expect(back.isPartial && back.apps == gone && back.size > 0)
        #expect(try Data(contentsOf: place) == Data("yangi".utf8))
        // What was there before still lies in the Trash and is still known.
        let left = LeftDesk.waiting(in: t.s.workspace, id: Self.cube)
        #expect(left.flatMap(\.moves).map(\.from.path) == [place.path] && left.allSatisfy(\.isThere) && t.files(Self.id) >= Town.kinds.count - 1)
    }
    @Test func nothingComesBackFromAnEmptiedTrash() async throws {
        let t = try Town(), a = try t.app("Fakestudio", Self.id), w = t.watch()
        defer { w.stop() }
        try t.leave(Self.id)
        let gone = try await t.thrown(a), look = try await t.desk().look(gone)
        _ = await t.desk().move(t.order(look.offers))
        for f in try t.s.fm.contentsOfDirectory(at: t.trash, includingPropertiesForKeys: nil) { try t.s.fm.removeItem(at: f) }
        #expect(await t.heard.wait { $0.erased }.map(\.mark) == [gone[0].mark])
        #expect(t.desk().bringBack([gone[0].mark]) == LeftReturn() && LeftDesk.waiting(in: t.s.workspace, id: Self.cube).isEmpty)
    }
}
