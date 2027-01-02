#if DEBUG
import Foundation
import Testing
@testable import Cubeam
@testable import CubeamCore

/// The home page while the Mac is still being read: the figure grows with every thing found, and that much can be cleaned at once.
@MainActor @Suite struct LiveCheckTests {
    /// Every section stays open until its gate is, however busy this computer is.
    private func start(_ mac: PretendMac, _ gate: Gate) throws -> AppModel {
        setenv("CUBEAM_SANDBOX", mac.root.path, 1)
        defer { unsetenv("CUBEAM_SANDBOX") }
        let model = AppModel()
        try #require(model.workspace.trashOverride != nil)
        model.hold = { section in while !Task.isCancelled, await !gate.isOpen(section) { try? await Task.sleep(for: .milliseconds(5)) } }
        return model
    }
    @MainActor final class Gate {
        var open: Set<Cubeam.Section> = [], all = false
        func isOpen(_ s: Cubeam.Section) -> Bool { all || open.contains(s) }
    }
    /// Junk, developer things and what agents left have all come, and none of these sections is over.
    private func arrive(_ model: AppModel) async throws {
        try await wait { model[.junk].arrivals.items.count == 4 && model[.developer].arrivals.items.count == 3 && model[.agents].arrivals.size > 0 }
    }
    /// Caches, logs and developer junk in several sections.
    private func furnish(_ mac: PretendMac) throws {
        for (path, size) in [("Library/Caches/net.sinov.bir/a", 3_000_000), ("Library/Caches/net.sinov.ikki/a", 4_000_000), ("Library/Caches/net.sinov.uch/a", 5_000_000), ("Library/Caches/net.sinov.tort/a", 2_000_000),
                             ("Library/Developer/Xcode/DerivedData/Dokon-abcdefghijklmnopqrstuvwxyzab/a", 6_000_000), (".npm/_cacache/a", 7_000_000), (".gradle/caches/a", 8_000_000),
                             ("Library/Application Support/Cursor/CachedData/a", 9_000_000)] {
            let url = mac.workspace.home.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 7, count: size).write(to: url)
        }
    }
    private func wait(_ seconds: Double = 30, _ what: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(seconds)
        while !what(), .now < end { try await Task.sleep(for: .milliseconds(10)) }
        try #require(what())
    }

    @Test func theFigureOnlyGrows() async throws {
        let mac = try PretendMac(), gate = Gate()
        try furnish(mac)
        let model = try start(mac, gate)
        model.scan(.home)
        var last: Int64 = 0, mid: Set<String> = []
        func look() {
            let size = model.pendingSize
            #expect(size >= last && size == model.pending(.home).reduce(0) { $0 + $1.size })
            last = size
            mid.formUnion(model.pending(.home).map(\.id))
        }
        try await wait { look(); return model[.junk].arrivals.items.count == 4 && model[.developer].arrivals.items.count == 3 && model[.agents].arrivals.size > 0 }
        // No section is over, and all of it is there.
        #expect(model.awaited.count == model.parts.count && model[.home].phase == .scanning && last > 40_000_000)
        #expect((model.homePlan.erased + model.homePlan.trashed).reduce(0) { $0 + $1.size } == last)
        for part in model.parts {
            gate.open.insert(part)
            try await wait { look(); return !model.awaited.contains(part) }
        }
        try await wait { look(); return model[.home].phase == .results }
        // Nothing was promised that the whole list does not have.
        #expect(mid.isSubset(of: model.pending(.home).map(\.id)) && model.pendingSize == last)
    }

    @Test func cleansWhatWasSeenWhileTheReadingGoesOn() async throws {
        let mac = try PretendMac(), gate = Gate()
        try furnish(mac)
        let model = try start(mac, gate)
        model.scan(.home)
        try await arrive(model)
        // Somebody unticks one, and the rest goes.
        let kept = try #require(model[.junk].arrivals.going.first)
        model.turn(kept, in: model[.junk], among: [])
        let seen = Set(model.pending(.home).map(\.id))
        #expect(!seen.contains(kept.id) && !seen.isEmpty)
        model.cleanUp(.home)
        #expect(model[.home].phase == .cleaning && model[.home].meter != nil)
        try await wait { model[.home].phase == .done && !model[.home].isErasing }
        #expect(Set(model[.home].outcome.removed.map(\.item.id)) == seen && model[.home].outcome.failures.isEmpty)
        #expect(model.awaited.count == model.parts.count && model.pending(.home).isEmpty)
        // The result is closed before the reading is over: the page goes on from there.
        model.finish(.home)
        #expect(model[.home].phase == .scanning && model[.junk].arrivals.items.map(\.id) == [kept.id])
        gate.all = true
        try await wait { model[.home].phase == .results }
        #expect(model.pending(.home).isEmpty && model[.junk].items.map(\.id) == [kept.id] && FileManager.default.fileExists(atPath: kept.url.path))
        #expect(model.parts.flatMap { model[$0].items }.allSatisfy { !seen.contains($0.id) })
    }

    /// The reading ends behind the result. That stays, and what was found since waits after it.
    @Test func theResultStaysWhenTheReadingEnds() async throws {
        let mac = try PretendMac(), gate = Gate()
        try furnish(mac)
        let model = try start(mac, gate)
        model.scan(.home)
        try await arrive(model)
        let seen = Set(model.pending(.home).map(\.id)), late = try #require(model[.junk].arrivals.going.last)
        // As if this one had been found only after the press.
        model.turn(late, in: model[.junk], among: [])
        model.cleanUp(.home)
        model.turn(late, in: model[.junk], among: [])
        try await wait { model[.home].phase == .done && !model[.home].isErasing }
        gate.all = true
        try await wait { model.awaited.isEmpty && !model.isReading }
        #expect(model[.home].phase == .done && Set(model[.home].outcome.removed.map(\.item.id)) == seen.subtracting([late.id]))
        model.finish(.home)
        #expect(model[.home].phase == .results && model.pending(.home).map(\.id) == [late.id])
    }

    /// Put back while its section is still open, and it counts again, once.
    @Test func whatIsPutBackCountsAgain() async throws {
        let mac = try PretendMac(), gate = Gate()
        try furnish(mac)
        let model = try start(mac, gate)
        model.scan(.home)
        try await arrive(model)
        let size = model.pendingSize, seen = Set(model.pending(.home).map(\.id))
        // All of it only to the Trash, as for what does not come back by itself.
        model.clean(.home)
        try await wait { model[.home].phase == .done }
        #expect(model.pendingSize == 0)
        model.putBack(.home)
        try await wait { model[.home].phase == .scanning }
        #expect(model.pendingSize == size)
        gate.all = true
        try await wait { model[.home].phase == .results }
        #expect(model.pendingSize == size && Set(model.pending(.home).map(\.id)) == seen)
    }

    @Test func aStopKeepsWhatWasFound() async throws {
        let mac = try PretendMac(), gate = Gate()
        try furnish(mac)
        let model = try start(mac, gate)
        model.scan(.home)
        try await arrive(model)
        let size = model.pendingSize
        model.cancel(.home)
        #expect(model[.home].phase == .results && model.pendingSize == size && model.awaited.isEmpty)
        #expect(model[.junk].isPartial && model[.junk].readAt == nil)
        // Late ones change nothing any more.
        gate.all = true
        try await wait { !model.isLooking(.junk) && !model.isLooking(.developer) }
        #expect(model.pendingSize == size && !model.isReading && model[.junk].isPartial)
        model.scan(.home)
        try await wait { model[.home].phase == .results }
        #expect(model.pendingSize == size && !model.parts.contains { model[$0].isPartial })
    }

    @Test func aStopBeforeAnythingWasFound() async throws {
        let mac = try PretendMac(), model = try start(mac, Gate())
        model.scan(.home)
        model.cancel(.home)
        #expect(model[.home].phase == .intro && model.awaited.isEmpty && model.pendingSize == 0)
    }

    /// Apps are counted as they are seen, and none can be taken before all that belongs to it is known.
    @Test func appsAreOnlyCountedMeanwhile() async throws {
        let mac = try PretendMac(), gate = Gate()
        for n in ["Eskiz", "Taqvim"] {
            let inside = mac.root.appending(path: "Applications/\(n).app/Contents")
            try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
            try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": "uz.sinov.\(n.lowercased())"], format: .xml, options: 0).write(to: inside.appending(path: "Info.plist"))
        }
        let model = try start(mac, gate)
        model.scan(.home)
        try await wait { model[.apps].appsSeen == 2 }
        #expect(model.awaited.contains(.apps) && model.figure(.apps) == tr("\(2) ta ilova") && model[.apps].arrivals.isEmpty && model.going(.apps).isEmpty)
        gate.all = true
        try await wait { model[.home].phase == .results }
        #expect(model[.apps].apps.count == 2)
    }

    /// The panel reads at this moment: the page waits for its turn.
    @Test func waitsForThePanel() async throws {
        let mac = try PretendMac(), gate = Gate()
        try furnish(mac)
        let model = try start(mac, gate), turn = try await QuickClean.readingTurn(in: mac.workspace, id: BarControl.mainID)
        gate.all = true
        model.scan(.home)
        try await Task.sleep(for: .milliseconds(600))
        #expect(model[.home].phase == .scanning && model.pendingSize == 0 && model.awaited.count == model.parts.count)
        turn?.end()
        try await wait { model[.home].phase == .results }
        #expect(model.pendingSize > 0)
    }
}
#endif
