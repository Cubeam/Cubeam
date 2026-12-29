import Foundation
import Testing
@testable import CubeamCore

@Suite struct TicksTests {
    private func item(_ name: String, _ verdict: Verdict = .review, note: Phrase = "", on: Bool = false, in worktree: String? = nil) -> CleanItem {
        let url = URL(filePath: "/x/\(name)")
        return CleanItem(url: url, kind: worktree.map { .buildCache(worktree: URL(filePath: "/x/\($0)")) } ?? .junk, name: name, group: "", note: note, size: 1, verdict: verdict, preselected: on)
    }
    private func id(_ names: String...) -> Set<String> { Set(names.map { item($0).id }) }

    @Test func handMadeTicksStay() {
        let list = [item("safe", .safe, on: true), item("off", .safe, on: true), item("large"), item("other")]
        // "off" was unticked and "large" ticked by hand; "new" was not there before.
        let (ticked, lost) = Ticks.carry(id("safe", "large"), from: list, to: list + [item("new", .safe, on: true)])
        #expect(ticked == id("safe", "large", "new") && lost == 0)
    }

    @Test func firstLookTicksAsUsual() {
        let (ticked, lost) = Ticks.carry([], from: [], to: [item("safe", .safe, on: true), item("large")])
        #expect(ticked == id("safe") && lost == 0)
    }

    @Test func whatChangedNeedsAnotherLook() {
        let old = [item("gone"), item("worse"), item("more", note: "1 ta fayl"), item("better", note: "1 ta fayl"), item("same", note: "1 ta fayl")]
        let new = [item("worse", .blocked), item("more", note: "2 ta fayl"), item("better", .safe), item("same", note: "1 ta fayl")]
        let (ticked, lost) = Ticks.carry(id("gone", "worse", "more", "better", "same"), from: old, to: new)
        #expect(ticked == id("better", "same") && lost == 3)
    }

    /// Something the scan ticked by itself and that is gone now is nothing to report.
    @Test func ownTicksGoQuietly() {
        let (ticked, lost) = Ticks.carry(id("safe"), from: [item("safe", .safe, on: true)], to: [])
        #expect(ticked.isEmpty && lost == 0)
    }

    @Test func neverTheWorktreeAndItsCache() {
        let (ticked, _) = Ticks.carry(id("copy"), from: [item("copy")], to: [item("copy"), item("cache", .safe, on: true, in: "copy")])
        #expect(ticked == id("copy"))
    }

    // MARK: An app and what it keeps

    private func studio() -> (app: InstalledApp, settings: CleanItem, cache: CleanItem, all: [CleanItem]) {
        let id = "com.fakemaker.FakeStudio"
        func row(_ sort: Trace.Sort) -> CleanItem {
            let t = Trace(bundleID: id, sort: sort, isGone: false, team: nil, ids: [], packages: [], parts: [.init(path: "/h/\(sort)", size: 1)])
            return CleanItem(url: URL(filePath: "/h/\(sort)"), kind: .trace(t), name: "\(sort)", group: "Fakestudio", size: 1, verdict: .review)
        }
        let own = CleanItem(url: URL(filePath: "/Applications/Fakestudio.app"), kind: .application(bundleID: id), name: "Fakestudio", group: "Ilovalar", size: 5, verdict: .review)
        let settings = row(.settings), cache = row(.files)
        return (InstalledApp(app: own, leftovers: [settings, cache], bundleID: id), settings, cache, [own, settings, cache])
    }

    /// The question says that the open app will be closed, and the person takes its tick back: nothing of it goes, and nobody closes it.
    @Test func anAppThatIsSparedIsSparedWhole() {
        let (app, _, _, all) = studio(), on = Ticks.turned(app, in: ["else"])
        #expect(on == Set(all.map(\.id)).union(["else"]) && Ticks.going(all, on, with: [app]) == all)
        #expect(Closing.needed(for: Ticks.going(all, on, with: [app]), running: ["com.fakemaker.fakestudio"]).count == 1)
        let off = Ticks.turned(app, in: on), left = Ticks.going(all, off, with: [app])
        #expect(off == ["else"] && left.isEmpty && Closing.needed(for: left, running: ["com.fakemaker.fakestudio"]).isEmpty)
    }
    @Test func settingsNeverGoWithoutTheirApp() {
        let (app, settings, cache, all) = studio()
        // Its cache comes back by itself, so that one may go alone.
        #expect(Ticks.going(all, [settings.id, cache.id], with: [app]) == [cache])
        #expect(!Ticks.isFree(settings, [settings.id], with: [app]) && Ticks.isFree(settings, [app.id], with: [app]) && Ticks.isFree(cache, [], with: [app]))
    }
    /// What the sheet does not show must not get a tick there.
    @Test func onlyWhatIsInSightIsTickedAgain() {
        let (app, settings, cache, _) = studio()
        #expect(Ticks.turned(app, in: [], among: [app.id, settings.id]) == [app.id, settings.id])
        #expect(Ticks.turned(app, in: [app.id, settings.id, cache.id], among: [app.id]).isEmpty)
    }
}
