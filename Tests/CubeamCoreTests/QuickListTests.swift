import Foundation
import Testing
@testable import CubeamCore

/// The list in the panel: what stands on it, its ticks, and what one press does with them.
@Suite struct QuickListTests {
    private func item(_ name: String, _ kind: CleanItem.Kind, _ size: Int64, group: Phrase = "", verdict: Verdict = .safe) -> CleanItem {
        CleanItem(url: URL(filePath: "/x/\(name)"), kind: kind, name: name, group: group, size: size, verdict: verdict)
    }
    private var all: [CleanItem] {
        [item("keş", .junk, 400, group: JunkScanner.appCaches), item("yozuv", .junk, 100, group: JunkScanner.logs), item("nusxa", .worktree(repository: URL(filePath: "/x")), 600),
         item("paket", .developer, 200, group: DeveloperScanner.packages), item("docker", .simulator(id: "d"), 320, verdict: .review),
         item("film", .largeFile, 5_000, verdict: .review), item("rasm", .largeFile, 2_600, verdict: .review), item("tizim", .largeFile, 9_000, verdict: .blocked), item("ilova", .application(bundleID: "a.b"), 700, verdict: .review)]
    }

    @Test func parts() {
        let l = QuickList(all)
        #expect(l.places == [.junk, .agents, .developer] && l.size == 1_300 && l.chosen == 1_300 && l.erased == 600 && l.trashed == 700)
        // The largest reason first, and by hand only what somebody may take at all. Apps are no rubbish.
        #expect(l.parts(of: .junk).map(\.size) == [400, 100])
        #expect(l.rest.map(\.place) == [.developer, .large] && l.rest.map(\.size) == [320, 7_600] && l.rest[0].name == "docker" && l.rest[1].name == nil)
    }

    @Test func ticks() {
        var l = QuickList(all, off: ["/x/yozuv"])
        #expect(l.size == 1_300 && l.chosen == 1_200 && QuickList.tick(l.parts(of: .junk)) == .some && QuickList.tick(l.parts(of: .agents)) == .on)
        let keys = l.set(.junk, to: false)
        #expect(Set(keys) == Set(all.prefix(2).compactMap(QuickList.key)) && QuickList.tick(l.parts(of: .junk)) == .off && l.chosen == 800 && l.erased == 200)
        l.set(.junk, l.parts(of: .junk)[1].reason, to: true)
        #expect(l.chosen == 900 && l.erased == 200 && l.trashed == 700)
    }

    /// What the panel must not take has no tick there either.
    @Test func onlyTheSafeOnesHaveAKey() { #expect(all.filter { QuickList.key($0) != nil }.map(\.name) == ["keş", "yozuv", "nusxa", "paket"]) }

    @Test func reading() throws {
        var l = QuickLook([.junk, .large, .apps])
        #expect(l.now == .junk && l.found == 0)
        l.end(.junk, all.filter { QuickList.Place.of($0) == .junk })
        #expect(l.now == .large && l.found == 500 && l.sizes["junk"] == 500)
        l.end(.large, all.filter { QuickList.Place.of($0) == .large })
        l.end(.apps, all.filter { QuickList.Place.of($0) == .apps })
        #expect(l.now == nil && l.found == 500 && l.sizes["large"] == 16_600 && l.sizes["apps"] == nil)
        #expect(try JSONDecoder().decode(QuickLook.self, from: JSONEncoder().encode(l)) == l)
    }

    /// One press: what comes back by itself is gone at once, the rest can be brought back.
    @Test func erasesAtOnceOnlyWhatComesBack() async throws {
        let s = try Sandbox(), q = QuickClean(s.workspace, id: "sinov", version: "1", git: nil, runningApps: { [] })
        func folder(_ path: String, _ group: Phrase, _ name: String) throws -> CleanItem {
            let file = try s.file("\(path)/data_1", bytes: 300)
            return CleanItem(url: file.deletingLastPathComponent(), kind: .junk, name: name, group: group, size: 300, verdict: .safe)
        }
        let cache = try folder("Library/Caches/net.sinov.app", JunkScanner.appCaches, "keş"), logs = try folder("Library/Logs/net.sinov.app", JunkScanner.logs, "yozuv")
        // An older list calls it a cache, but somebody's document lies in it by now, and it stays where it is.
        let mixed = try folder("Library/Caches/net.sinov.boshqa", JunkScanner.appCaches, "aralaş")
        try s.file("Library/Caches/net.sinov.boshqa/Hisobot 2026.docx")
        q.leave([cache, logs, mixed], at: .now)
        let all = q.chosen([:])
        #expect(all.map(\.id) == [logs.id, cache.id, mixed.id])
        #expect(QuickClean.step(all, EraseMeter(all, at: 0).progress).left == ["junk": 900])
        let end = await q.clean(all, EraseMeter(all, at: 0))
        #expect(end.done == 600 && end.moved == 300 && end.failed == 1 && end.name == mixed.fullName && end.waits == 300 && q.items.isEmpty, "\(end)")
        #expect(q.waiting.map(\.item.id) == [logs.id] && !s.exists(cache.url) && s.exists(mixed.url.appending(path: "Hisobot 2026.docx")))
        let back = q.putBack()
        #expect(back.count == 1 && back.failed == 0 && s.exists(logs.url) && !s.exists(cache.url))
    }

    /// The ticks of the panel hold for this press and are kept for the next reading of the list.
    @Test func takesOnlyWhatIsTicked() async throws {
        let s = try Sandbox(), q = QuickClean(s.workspace, id: "sinov", version: "1", git: nil, runningApps: { [] })
        func one(_ name: String, _ group: Phrase) throws -> CleanItem {
            CleanItem(url: try s.file("Library/Logs/\(name)/a.log", bytes: 300).deletingLastPathComponent(), kind: .junk, name: name, group: group, size: 300, verdict: .safe)
        }
        let logs = try one("bir", JunkScanner.logs), cache = try one("ikki", JunkScanner.appCaches), key = try #require(QuickList.key(logs))
        q.leave([logs, cache], at: .now)
        #expect(QuickList.key(cache) != key && q.chosen([key: false]).map(\.id) == [cache.id] && q.off == [logs.id])
        let end = await q.clean(q.chosen([:]), EraseMeter([cache], at: 0))
        #expect(end.done == 300 && s.exists(logs.url) && q.items.map(\.id) == [logs.id] && q.off == [logs.id])
        #expect(q.chosen([key: true]).map(\.id) == [logs.id] && q.off.isEmpty)
    }

    /// The window and the panel never read the Mac at the same time, and whoever waits can be stopped.
    @Test func readsOneAtATime() async throws {
        let s = try Sandbox(), w = s.workspace, first = try #require(try await QuickClean.readingTurn(in: w, id: "sinov"))
        let second = Task { try await QuickClean.readingTurn(in: w, id: "sinov") }
        try await Task.sleep(for: .milliseconds(300))
        second.cancel()
        await #expect(throws: CancellationError.self) { try await second.value }
        first.end()
        let third = try #require(try await QuickClean.readingTurn(in: w, id: "sinov"))
        third.end()
    }
}

/// What the line above the button says, and how the Trash is laid out.
@Suite struct CleanPlanTests {
    private func item(_ name: String, _ kind: CleanItem.Kind, _ size: Int64, group: Phrase = "", verdict: Verdict = .safe) -> CleanItem {
        CleanItem(url: URL(filePath: "/x/\(name)"), kind: kind, name: name, group: group, size: size, verdict: verdict)
    }
    @Test func whatGoesWhere() {
        let cache = item("keş", .junk, 400, group: JunkScanner.appCaches), file = item("film", .largeFile, 50, verdict: .review), tool = item("docker", .tool(.dockerBuildCache), 7, verdict: .review)
        let plan = CleanPlan([cache, file])
        #expect(plan.erased == [cache] && plan.trashed == [file] && plan.goneSize == 400 && plan.trashedSize == 50 && plan.makesRoom && !plan.needsLook)
        // Nothing brings it back, so one press is not enough.
        #expect(CleanPlan([tool]).needsLook && CleanPlan([tool]).lost == [tool] && CleanPlan([tool]).goneSize == 7)
        // A cache somebody had to tick goes to the Trash like everything ticked by hand.
        #expect(CleanPlan([item("keş", .junk, 400, group: JunkScanner.appCaches, verdict: .review)]).trashedSize == 400 && !CleanPlan([file]).makesRoom)
    }
    @Test func groupsOfTheTrash() {
        func gone(_ i: CleanItem, _ reason: Reason?, byHand: Bool = false) -> Removed {
            Removed(item: i, moves: [.init(from: i.url, to: URL(filePath: "/t/\(i.name)"))], why: .init(reason: reason, isByHand: byHand))
        }
        let all = [gone(item("a", .junk, 900), .logs), gone(item("b", .largeFile, 10, verdict: .review), nil, byHand: true), gone(item("c", .junk, 100), .logs), gone(item("d", .application(bundleID: "x"), 500, verdict: .review), nil, byHand: true)]
        let groups = TrashGroup.make(all)
        #expect(groups.map(\.id) == ["apps", "rest", Reason.logs.rawValue] && groups.map(\.size) == [500, 10, 1_000] && groups[2].all.map(\.item.name) == ["a", "c"])
    }
}
