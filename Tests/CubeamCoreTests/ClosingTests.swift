import Foundation
import Synchronization
import Testing
@testable import CubeamCore

/// An open app is no reason to send the person away: it is closed first, and what waited for it is free as soon as it has ended.
@Suite struct ClosingTests {
    static let id = "com.fakemaker.fakestudio", other = "net.othermaker.other"

    /// Programs that run, and whether they quit when they are asked.
    final class Running: Sendable {
        let open: Mutex<Set<String>>, asked = Mutex<[String]>([]), late = Mutex<[Set<String>]>([]), stubborn: Set<String>
        init(_ open: Set<String>, stubborn: Set<String> = []) { self.open = Mutex(open); self.stubborn = stubborn }
        var closing: Closing {
            Closing(ask: { id in
                self.asked.withLock { $0.append(id) }
                if !self.stubborn.contains(id) { self.open.withLock { all in all = all.filter { $0.lowercased() != id } } }
            }, late: { left in self.late.withLock { $0.append(left) } }, running: { self.open.withLock { $0 } })
        }
    }
    private func item(_ name: String, _ kind: CleanItem.Kind, group: Phrase = "") -> CleanItem { CleanItem(url: URL(filePath: "/h/\(name)"), kind: kind, name: name, group: group, size: 5, verdict: .review) }

    @Test func onlyOpenAppsThatLoseSomethingAreClosed() {
        let gone = Trace(bundleID: Self.other, sort: .files, isGone: true, team: nil, ids: [], packages: [], parts: [.init(path: "/h/b", size: 1)])
        let app = item("Fakestudio", .application(bundleID: "com.fakemaker.FakeStudio")), files = item("Vaqtinça fayllar", .trace(Trace(Self.id, ["/h/a"], size: 1)), group: "Fakestudio")
        let left = item("Other", .trace(gone)), cache = item(Self.other, .junk), running: Set = ["com.fakemaker.FakeStudio", Self.other, "com.apple.finder"]
        #expect(Closing.needed(for: [app, files, left, cache], running: running) == [Self.id: "Fakestudio"])
        // Only its temporary files: those too go while it is closed, and it is called by its own name.
        #expect(Closing.needed(for: [files], running: running) == [Self.id: "Fakestudio"])
        #expect(Closing.needed(for: [app, files], running: [Self.other]).isEmpty)
    }

    /// Figma's agent starts at every login from the folder the app left, so without this its leftovers are "in use" for ever.
    @Test func aHelperThatOutlivedItsAppIsClosed() throws {
        let s = try Sandbox(), agent = "com.fakemaker.agent", folder = "Library/Application Support/Fakestudio"
        let plist = try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": "com.fakemaker.Agent"], format: .xml, options: 0)
        let app = s.workspace.home.appending(path: "\(folder)/Agent.app"); try s.fm.createDirectory(at: app.appending(path: "Contents"), withIntermediateDirectories: true); try plist.write(to: app.appending(path: "Contents/Info.plist"))
        func left(_ path: String) -> CleanItem { item("Hammasi", .trace(Trace(bundleID: Self.id, sort: .all, isGone: true, team: nil, ids: [Self.id, "com.fakemaker.Agent"], packages: [], parts: [.init(path: path, size: 1)])), group: "Fakestudio") }
        let open: Set = ["com.fakemaker.Agent"], there = [agent: Set([app.path])], elsewhere = [agent: Set(["/Applications/Other.app/Contents/Library/Agent.app"])]
        #expect(Closing.needed(for: [left(app.path)], running: open, at: there) == [agent: "Agent"])
        // The folder of the app is one row with everything in it.
        #expect(Closing.needed(for: [left(s.workspace.home.path + "/" + folder)], running: open, at: there) == [agent: "Agent"])
        #expect(Closing.needed(for: [left(app.path)], running: [], at: [:]).isEmpty)
        // The same helper runs for an app that stays: only the copy among the leftovers is asked.
        #expect(Closing.needed(for: [left(app.path)], running: open, at: elsewhere).isEmpty)
        #expect(Closing.leftBehind([left(app.path)], at: [agent: there[agent]!.union(elsewhere[agent]!)], in: s.workspace) == there)
        #expect(Closing.needed(for: [left(s.workspace.home.path + "/" + folder + "/Cache")], running: open, at: there).isEmpty)
        // One that the app fetched later is in no list and bears its name. A stranger among the leftovers is not asked.
        #expect(Closing.leftBehind([left(app.path)], at: [Self.id + ".helper": [app.path], Self.id + "x": [app.path], Self.other: [app.path]], in: s.workspace) == [Self.id + ".helper": [app.path]])
        // Put in again since the reading: the helper is of that one now.
        let back = try #require(s.workspace.applicationFolders.first).appending(path: "Fakestudio.app/Contents"); try s.fm.createDirectory(at: back, withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": Self.id], format: .xml, options: 0).write(to: back.appending(path: "Info.plist"))
        #expect(Closing.leftBehind([left(app.path)], at: there, in: s.workspace).isEmpty)
    }

    @Test func nobodyIsForcedAndTheRestGoesOn() async throws {
        let s = try Sandbox(), all = Running(["com.fakemaker.FakeStudio", Self.other, "com.apple.finder"], stubborn: [Self.other])
        let left = await all.closing.close([Self.id, Self.other], in: s.workspace, patience: .seconds(2), lateAfter: .zero)
        #expect(left == [Self.other])
        // Each is asked once. The one with a question on its window is shown once.
        #expect(all.asked.withLock { $0.sorted() } == [Self.id, Self.other] && all.late.withLock { $0 } == [[Self.other]])
        #expect(all.open.withLock { $0 } == [Self.other, "com.apple.finder"])
    }

    @Test func aStopEndsTheWaiting() async throws {
        let s = try Sandbox(), all = Running([Self.id], stubborn: [Self.id]), began = ContinuousClock.now
        #expect(await all.closing.close([Self.id], in: s.workspace, isStopped: { true }) == [Self.id])
        #expect(ContinuousClock.now - began < .seconds(5) && all.late.withLock { $0.isEmpty })
        let why = RemovalFailure(item: item("a", .application(bundleID: Self.id)), SafetyError.notClosed)
        #expect(why.canRetry)
    }

    @Test func whatWaitedForAnAppIsFreeOnceItIsClosed() async throws {
        let s = try Sandbox(), w = s.workspace, xcode = "com.apple.dt.Xcode", cursor = "com.todesktop.230313mzl4w4u92"
        try s.file("Library/Caches/com.foo/d", bytes: 1_500_000)
        try s.file("Library/Caches/com.bar/d", bytes: 1_500_000)
        try s.file("Library/Developer/Xcode/DerivedData/A/d", bytes: 1_500_000)
        try s.file("Library/Application Support/Cursor/Cache/a", bytes: 1_500_000)
        let running: Set = ["com.foo", "com.bar", xcode, cursor]
        func all(_ running: Set<String>) async throws -> [CleanItem] {
            try await JunkScanner(w, runningApps: running).scan { _ in } + DeveloperScanner(w, runningApps: running).scan { _ in } + AgentScanner(w, runningApps: running).scan { _ in }
        }
        let waiting = try await all(running)
        #expect(waiting.count == 4 && waiting.allSatisfy { $0.verdict == .review && !$0.preselected && $0.whenFree != nil })
        #expect(CleanItem.freed(waiting, in: w, running: running).isEmpty)
        // One stays open, and only its row goes on waiting.
        let freed = CleanItem.freed(waiting, in: w, running: ["com.bar"])
        #expect(freed.count == 3 && !freed.contains { $0.url.lastPathComponent == "com.bar" })
        // They stand as if the apps had never been open, but nothing is ticked behind the person's back.
        let fresh = Dictionary(uniqueKeysWithValues: try await all([]).map { ($0.id, $0) })
        for i in freed {
            #expect(!i.preselected && i.whenFree == nil && i.note == fresh[i.id]?.note && i.verdict == .safe && fresh[i.id]?.verdict == .safe)
            #expect(s.exists(try await s.remover().moveToTrash(i).trashed))
        }
        // A list kept from the last time knows it as well.
        #expect(try JSONDecoder().decode([CleanItem].self, from: JSONEncoder().encode(waiting)) == waiting)
    }

    /// A service without a window holds it by its open file, not by a name.
    @Test func aFileThatIsWrittenToWaitsForItsWriter() async throws {
        let s = try Sandbox(), log = try s.file("Library/Logs/service/web.log", bytes: 1_500_000), service = try FileHandle(forUpdating: log)
        let items = try await JunkScanner(s.workspace, runningApps: []).scan { _ in }
        #expect(items.count == 1 && CleanItem.freed(items, in: s.workspace, running: []).isEmpty)
        try service.close()
        #expect(CleanItem.freed(items, in: s.workspace, running: []).map(\.verdict) == [.safe])
    }
}
