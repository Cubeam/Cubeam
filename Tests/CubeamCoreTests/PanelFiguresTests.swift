import Foundation
import Testing
@testable import CubeamCore

/// What the panel of the menu bar shows: when a figure may change, where the line goes, who is named.
@Suite struct PanelFiguresTests {
    private func second(_ ago: Double, load: Double = 0.1, swapped: Double = 0) -> Second {
        var s = Second()
        s.at = Self.now.addingTimeInterval(-ago); s.load = load; s.swapped = swapped
        return s
    }
    private static let now = Date(timeIntervalSince1970: 1_798_000_000)

    @Test func smallTremblingDoesNotReachTheScreen() {
        var s = Steady.processor, shown: Set<Double> = []
        // The very first reading may be off the middle and is put right once.
        for i in 0..<120 { s.take(20 + (i % 2 == 0 ? 1.5 : -1.5), at: Double(i) / 2); if i > 10 { shown.insert(s.shown) } }
        #expect(shown.count == 1)
        // A real change is seen at once, and a lasting small one within some seconds.
        s.take(60, at: 60)
        #expect(s.shown == 60)
        for i in 1...40 { s.take(64, at: 60 + Double(i) / 2) }
        #expect(abs(s.shown - 64) <= 2)
        s.forget()
        s.take(7, at: 90)
        #expect(s.shown == 7)
    }

    /// Two fans that keep their pace: the words "2 410" do not jump about, a real change is seen at once.
    @Test func aFanDoesNotTremble() {
        var s = Steady.fan, shown: Set<Double> = []
        for i in 0..<60 { s.take(2400 + (i % 2 == 0 ? 30 : -30), at: Double(i)); if i > 10 { shown.insert(s.shown) } }
        #expect(shown.count == 1)
        s.take(4800, at: 60)
        #expect(s.shown == 4800)
        s.take(0, at: 62)
        #expect(s.shown == 0)
    }

    /// A download that has ended does not stand at "0,3 MB/s" for ever, and a thin one is not shown as nothing.
    @Test func aFigureFallsToNothing() {
        for start in [0.3, 1, 5] {
            var s = Steady.down
            for i in 0..<20 { s.take(start, at: Double(i) / 2) }
            #expect(s.shown == start)
            for i in 20..<60 { s.take(0, at: Double(i) / 2) }
            #expect(s.shown < 0.05)
            for i in 60..<80 { s.take(0.3, at: Double(i) / 2) }
            #expect(abs(s.shown - 0.3) < 0.16)
        }
    }

    @Test func aFigureChangesNoMoreThanOnceASecondWhileItDrifts() {
        var s = Steady.memory, changes: [Double] = [], old = 0.0
        for i in 0..<60 { let t = Double(i) / 2; s.take(10 + t * 0.2, at: t); if s.shown != old { changes.append(t); old = s.shown } }
        #expect(zip(changes, changes.dropFirst()).allSatisfy { $1 - $0 >= 1 } && changes.count > 5)
    }

    @Test func theLineNeverGoesPastItsGoalNorChangesItsPast() {
        var l = LoadTrace(at: 0, value: 0.2)
        l.take(0.8, at: 1)
        l.take(0.8, at: 3)
        let past = l.points
        #expect(past.allSatisfy { $0 >= 0.2 - 1e-9 && $0 <= 0.8 + 1e-9 } && past.last! > 0.7)
        #expect(zip(past, past.dropFirst()).allSatisfy { $1 >= $0 - 1e-9 })
        l.take(0.1, at: 5)
        #expect(Array(l.points.prefix(past.count)) == past)
        #expect(abs(l.value(at: 1) - 0.2) < 1e-9 && l.value(at: 4.5) > 0.75)
        // What is drawn ahead is where the line really goes when nothing new comes.
        let ahead = l.ahead(1)
        l.take(0.1, at: 6)
        #expect(zip(l.points.suffix(ahead.count), ahead).allSatisfy { abs($0 - $1) < 1e-9 })
    }

    @Test func aHillIsNamedOnce() {
        var h = Hills(), named: [Double] = []
        for i in 0..<120 {
            let load = (30..<45).contains(i) || (80..<95).contains(i) ? 0.6 : 0.15 + (i % 3 == 0 ? 0.03 : 0)
            if let s = h.take(second(Double(120 - i), load: load)) { named.append(s.at.timeIntervalSince(Self.now) + 120) }
        }
        #expect(named.count == 2 && (30...34).contains(named[0]) && (80...84).contains(named[1]))
    }

    /// The size of the swap stays after the need is gone, so only its movement counts.
    @Test func swapIsActiveOnlyWhileItMoves() {
        #expect((0..<30).map { second(Double($0), swapped: 9e6) }.isSwapping(now: Self.now))
        #expect(!(0..<30).map { second(Double($0), swapped: 1e6) }.isSwapping(now: Self.now))
        #expect(!(12..<30).map { second(Double($0), swapped: 9e7) }.isSwapping(now: Self.now))
        #expect(![Second]().isSwapping(now: Self.now))
    }

    @Test func aWeakChargerIsOneThatLosesCharge() {
        func battery(_ watts: Double?, plugged: Bool = true, charge: Int = 60) -> BatteryState { BatteryState(charge: charge, isPluggedIn: plugged, isCharging: false, minutes: nil, cycles: 1, watts: watts) }
        #expect(battery(-8).isUnderfed)
        #expect(!battery(-8, plugged: false).isUnderfed && !battery(12).isUnderfed && !battery(-0.2).isUnderfed && !battery(nil).isUnderfed)
    }

    /// Columns of `arp -an -l`: address, hardware, heard until (out), heard until (in), card, references, tries.
    @Test func theRouterIsJudgedByWhatMacOSHasHeard() {
        let table = """
        Neighbor                Linklayer Address Expire(O) Expire(I)    Netif Refs Prbs
        192.168.1.1             aa:bb:cc:0:11:22  1m3s      19m2s         en0    1
        192.168.1.7             (incomplete)      expired   expired       en0    1
        192.168.1.8             aa:bb:cc:0:11:33  expired   expired       en0    1    5
        192.168.1.9             aa:bb:cc:0:11:44  expired   expired       en0    1
        """
        #expect(Outage.answers("192.168.1.1", in: table) == true)
        #expect(Outage.answers("192.168.1.7", in: table) == false && Outage.answers("192.168.1.8", in: table) == false)
        #expect(Outage.answers("192.168.1.9", in: table) == nil && Outage.answers("192.168.1.10", in: table) == nil && Outage.answers("192.168.1.1", in: "") == nil)
    }

    @Test func noByteOfTheDiskIsCountedTwice() {
        let gb: Int64 = 1_000_000_000
        let owners: [(owner: DiskOwner, size: Int64)] = [(.program("Xcode"), 100 * gb), (.worktrees, 40 * gb), (.photos, 30 * gb), (.place("~/Desktop"), 20 * gb), (.place("~/Projects/shop"), 10 * gb)]
        let p = DiskParts(used: 260 * gb, owners: owners, junk: [.apps: 15 * gb, .projects: 5 * gb]) { _ in true }
        #expect(p.all.map(\.kind) == [.junk, .apps, .projects, .media, .rest])
        #expect(p.all.map { $0.bytes / gb } == [20, 85, 45, 30, 80] && p.all.reduce(0) { $0 + $1.bytes } == 260 * gb)
        // Read some hours ago, and much has been erased since: nothing is made up to fill the gap.
        #expect(DiskParts(used: 100 * gb, owners: owners, junk: nil) { _ in false }.all.allSatisfy { $0.kind != .rest && $0.kind != .junk })
    }
}

/// The menu bar listens to the main program line by line.
@Suite struct FollowTests {
    private func lines(_ script: String, limit: Double? = nil) -> (all: [String], isFine: Bool) {
        var all: [String] = []
        let isFine = OwnName.follow("/bin/sh", ["-c", script], limit: limit) { all.append($0) }
        return (all, isFine)
    }
    /// The answer of an erasing is the last line, and an older program does not end it.
    @Test func hearsTheLastLineToo() {
        #expect(lines("printf '1\\n2\\n{}'") == (["1", "2", "{}"], true))
        #expect(lines("printf '1\\n2\\n'") == (["1", "2"], true))
        #expect(lines("printf ''; exit 3") == ([], false))
    }
    @Test func aProgramThatHangsIsStopped() {
        let began = Date.now, out = lines("echo 1; exec sleep 30", limit: 0.5)
        #expect(out == (["1"], false) && Date.now.timeIntervalSince(began) < 15)
    }
}

/// One press in the panel, and what comes after it.
@Suite struct QuickCleanTests {
    private func item(_ s: Sandbox, _ name: String, verdict: Verdict = .safe, kind: CleanItem.Kind = .junk) throws -> CleanItem {
        let file = try s.file("Library/Caches/\(name)/a.txt", bytes: 300)
        return CleanItem(url: file.deletingLastPathComponent(), kind: kind, name: name, group: "", size: 300, verdict: verdict)
    }
    private func quick(_ s: Sandbox, version: String = "1") -> QuickClean { QuickClean(s.workspace, id: "sinov", version: version, git: nil, runningApps: { [] }) }

    @Test func movesPutsBackAndErases() async throws {
        let s = try Sandbox(), all = [try item(s, "bir"), try item(s, "ikki")], q = quick(s)
        q.leave(all, at: .now)
        let moved = await q.clean(all, EraseMeter(all, at: 0))
        #expect(moved.done == 600 && moved.total == 600 && moved.isOver && moved.moved == 600 && moved.freed == 0 && moved.count == 2 && moved.waits == 600 && !s.exists(all[0].url) && !s.exists(all[1].url))
        #expect(q.items.isEmpty && q.waiting.count == 2 && QuickClean.waiting(in: s.workspace, id: "sinov").count == 2 && all.allSatisfy(QuickClean.hasGone))
        // Everything as it was, the list too.
        #expect(q.putBack().failed == 0 && s.exists(all[0].url) && s.exists(all[1].url) && q.waiting.isEmpty)
        #expect(Set(q.items.map(\.id)) == Set(all.map(\.id)))
        _ = await q.clean(all, EraseMeter(all, at: 0))
        let trashed = q.waiting.compactMap(\.trashed)
        #expect(await q.erase(EraseMeter(all, at: 0)).failed == 0 && trashed.count == 2 && trashed.allSatisfy { !s.exists($0) } && q.waiting.isEmpty)
    }

    /// It is pressed with a look at the reasons only, so nothing that needs a look, a password or an open app may be on it.
    @Test func takesOnlyWhatIsSurelySafe() async throws {
        let s = try Sandbox(), safe = try item(s, "bir"), unsure = try item(s, "ikki", verdict: .review), own = try item(s, "uç", kind: .largeFile), app = try item(s, "tört", kind: .application(bundleID: "a.b"))
        let tool = CleanItem(url: safe.url, kind: .tool(.dockerBuildCache), name: "tool", group: "", size: 5, verdict: .safe)
        #expect(QuickClean.fits(safe) && ![unsure, own, app, tool].contains(where: QuickClean.fits))
        let q = quick(s)
        q.leave([safe, unsure, own, app, tool], at: .now)
        #expect(q.items.map(\.id) == [safe.id])
        _ = await q.clean([safe], EraseMeter([safe], at: 0))
        #expect(!s.exists(safe.url) && s.exists(unsure.url) && s.exists(own.url) && s.exists(app.url))
    }

    /// The question before an erasing names everything that would go, not only what the last press has moved.
    @Test func saysAllThatWaitsAndNotOnlyTheLastPress() async throws {
        let s = try Sandbox(), first = try item(s, "bir"), second = try item(s, "ikki"), q = quick(s)
        q.leave([first], at: .now)
        #expect(await q.clean([first], EraseMeter([first], at: 0)).waits == 300)
        q.leave([second], at: .now)
        let moved = await q.clean([second], EraseMeter([second], at: 0))
        #expect(moved.done == 300 && moved.waits == 600)
        // One of them stopped before it began: nothing failed, and all of it still waits.
        let meter = EraseMeter([first, second], at: 0)
        meter.stop()
        let stopped = await q.erase(meter)
        #expect(stopped.failed == 0 && stopped.waits == 600)
        #expect(await q.erase(EraseMeter([first, second], at: 0)).waits == 0)
    }

    /// What macOS does not let go stays where it was and on the list, and the panel can name the reason.
    @Test func tellsWhyAPartStayed() async throws {
        let s = try Sandbox(), free = try item(s, "bir"), held = try item(s, "ikki"), q = quick(s), files = FileManager.default
        q.leave([free, held], at: .now)
        // A folder closed to writing cannot be moved into another one.
        try files.setAttributes([.posixPermissions: 0o500], ofItemAtPath: held.url.path)
        defer { try? files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: held.url.path) }
        let moved = await q.clean([free, held], EraseMeter([free, held], at: 0))
        #expect(moved.done == 300 && moved.failed == 1 && !moved.why.isEmpty && moved.isForbidden)
        #expect(!s.exists(free.url) && s.exists(held.url) && q.items.map(\.id) == [held.id] && moved.name == held.fullName)
        // Locked in Finder: the panel says so, and does not send anybody to the settings.
        try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: held.url.path)
        try files.setAttributes([.immutable: true], ofItemAtPath: held.url.path)
        defer { try? files.setAttributes([.immutable: false], ofItemAtPath: held.url.path) }
        let locked = await q.clean([held], EraseMeter([held], at: 0))
        #expect(locked.failed == 1 && !locked.isForbidden && locked.why == SafetyError.fileLocked.localizedDescription && s.exists(held.url))
    }

    @Test func tellsWhenTheTrashWasEmptiedMeanwhile() async throws {
        let s = try Sandbox(), one = try item(s, "bir"), q = quick(s)
        q.leave([one], at: .now)
        _ = await q.clean([one], EraseMeter([one], at: 0))
        for u in q.waiting.compactMap(\.trashed) { try FileManager.default.removeItem(at: u) }
        #expect(q.putBack() == .init(done: 0, total: 0, isOver: true))
    }

    @Test func onlyOneWorksAtATime() async throws {
        let s = try Sandbox(), order = Order(), first = try #require(QuickClean.turn(in: s.workspace, id: "sinov"))
        let second = Task.detached { let t = QuickClean.turn(in: s.workspace, id: "sinov"); await order.add("second"); t?.end() }
        try await Task.sleep(for: .milliseconds(200))
        await order.add("first")
        first.end()
        await second.value
        #expect(await order.all == ["first", "second"])
    }
    private actor Order { var all: [String] = []; func add(_ s: String) { all.append(s) } }

    @Test func stopsBetweenTwoThings() async throws {
        let s = try Sandbox(), all = [try item(s, "bir"), try item(s, "ikki")], q = quick(s), meter = EraseMeter(all, at: 0)
        q.leave(all, at: .now)
        meter.stop()
        #expect(await q.clean(all, meter).done == 0)
        #expect(q.items.count == 2 && q.waiting.isEmpty && s.exists(all[0].url))
    }

    @Test func aListOfAnotherVersionOrOfLongAgoIsNotUsed() async throws {
        let s = try Sandbox(), one = try item(s, "bir")
        quick(s).leave([one], at: .now)
        #expect(quick(s, version: "2").items.isEmpty)
        #expect(await quick(s, version: "2").clean([one], EraseMeter([one], at: 0)) == .init(done: 0, total: 0, isOver: true) && s.exists(one.url))
        quick(s).leave([one], at: .now.addingTimeInterval(-15 * 86_400))
        #expect(quick(s).items.isEmpty)
    }

    /// Something new stands in the old place: it is not replaced, and the old one goes on waiting in the Trash.
    @Test func whatCannotComeBackStaysInTheTrash() async throws {
        let s = try Sandbox(), one = try item(s, "bir"), q = quick(s)
        q.leave([one], at: .now)
        _ = await q.clean([one], EraseMeter([one], at: 0))
        _ = try item(s, "bir")
        #expect(q.putBack().failed == 1 && q.waiting.count == 1 && q.items.isEmpty)
    }
}
