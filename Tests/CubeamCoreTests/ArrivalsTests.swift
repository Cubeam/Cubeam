import Foundation
import Testing
@testable import CubeamCore

/// What is known of a section before all of it has been read.
@Suite struct ArrivalsTests {
    private func item(_ name: String, _ verdict: Verdict = .safe, size: Int64 = 10, in worktree: String? = nil) -> CleanItem {
        CleanItem(url: URL(filePath: "/x/\(name)"), kind: worktree.map { .buildCache(worktree: URL(filePath: "/x/\($0)")) } ?? .junk, name: name, group: "", note: "", size: size, verdict: verdict, preselected: verdict == .safe)
    }

    @Test func onlyWhatIsSafeGoes() {
        var a = Arrivals()
        a.add([item("bir"), item("shubhali", .review)], old: [], ticks: [])
        a.add([item("ikki", size: 5)], old: [], ticks: [])
        #expect(a.items.count == 3 && a.going.map(\.name) == ["bir", "ikki"] && a.size == 15)
    }

    /// Told twice, it still counts once.
    @Test func nothingCountsTwice() {
        var a = Arrivals()
        a.add([item("bir")], old: [], ticks: [])
        a.add([item("bir"), item("ikki")], old: [], ticks: [])
        #expect(a.items.count == 2 && a.size == 20)
    }

    /// What the person decided on the old list holds for what has just been found again.
    @Test func ticksOfTheOldListHold() {
        let off = item("olinmasin"), on = item("olinsin", .review)
        var a = Arrivals()
        a.add([off, on], old: [off, on], ticks: [on.id])
        #expect(a.ticked == [on.id])
        a.turn(on.id, old: [off, on], ticks: [on.id])
        #expect(a.ticked.isEmpty)
        // And for the rest of the reading too.
        a.add([item("yangi")], old: [off, on], ticks: [on.id])
        #expect(a.going.map(\.name) == ["yangi"])
    }

    /// Cleaned while the reading goes on: it does not come up again, whoever tells of it late.
    @Test func whatWasCleanedStaysAway() {
        let gone = item("ketgan")
        var a = Arrivals()
        a.add([gone], old: [], ticks: [])
        a.leave([gone.id], old: [], ticks: [])
        #expect(a.size == 0)
        a.add([gone, item("yangi")], old: [], ticks: [])
        #expect(a.going.map(\.name) == ["yangi"])
        a.comeBack([gone.id], old: [], ticks: [])
        #expect(a.size == 20)
    }

    /// A stopped reading: what it found takes the place of the same rows, the rest of the old list stays.
    @Test func aStoppedReadingLosesNothing() {
        var a = Arrivals()
        a.add([item("bir", size: 7)], old: [], ticks: [])
        let all = a.merged(into: [item("bir", size: 3), item("ikki")])
        #expect(all.count == 2 && all.first { $0.name == "bir" }?.size == 7)
    }

    @MainActor @Test func theFeedKeepsEverythingAndSparesTheScreen() async throws {
        var told: [[CleanItem]] = []
        let feed = ArrivalFeed(every: .milliseconds(60)) { told.append($0) }
        for i in 0..<200 { feed.add([item("\(i)")]) }
        for _ in 0..<100 where told.joined().count < 200 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(Set(told.joined().map(\.id)).count == 200 && told.joined().count == 200 && told.count < 10)
        feed.add([item("keyin")])
        for _ in 0..<100 where told.joined().count < 201 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(told.last?.map(\.name) == ["keyin"])
    }
}
