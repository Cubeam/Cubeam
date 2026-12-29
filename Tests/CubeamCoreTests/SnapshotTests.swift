import Foundation
import Testing
@testable import CubeamCore

@Suite struct SnapshotTests {
    private let night = DiskSnapshot(name: "com.apple.TimeMachine.2026-12-27-031500.local", made: Date(timeIntervalSince1970: 1_798_323_300))
    private let update = DiskSnapshot(name: "com.apple.os.update-MSUPrepareUpdate", made: Date(timeIntervalSince1970: 1_798_300_000))
    private let foreign = DiskSnapshot(name: "com.bombich.ccc.7F3A", made: Date(timeIntervalSince1970: 1_798_310_000))

    /// Only of macOS's own is it promised that they go by themselves.
    @Test func whoseItIs() {
        #expect([night, update, foreign].map(\.isByMacOS) == [true, true, false])
        #expect([night, update, foreign].map(\.isDaily) == [true, false, false])
        let both = [HeldRoom(bytes: 8, by: night), HeldRoom(bytes: 5, by: foreign)]
        #expect(both.bytes == 13 && !both.isByMacOS && [both[0]].isByMacOS)
        // One that has gone proves nothing any more, whatever else is still there.
        #expect(both.still(in: [night, update]) == [both[0]] && both.still(in: []).isEmpty)
    }

    /// Clones, second names and small files all end up in the meter, and none of them is ever taken for something a snapshot keeps.
    @Test func withoutSnapshotsNothingIsHeld() async throws {
        let s = try Sandbox(), fm = FileManager.default, root = s.root.appending(path: "papka")
        guard DiskSnapshot.all(at: s.root).isEmpty else { return }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let a = root.appending(path: "a")
        try Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0 &* 31) }).write(to: a)
        try fm.copyItem(at: a, to: root.appending(path: "klon"))
        try fm.linkItem(at: a, to: root.appending(path: "ikkinçi nom"))
        try Data("kiçik".utf8).write(to: root.appending(path: "kiçik"))
        for name in ["a", "klon", "ikkinçi nom", "kiçik"] {
            var st = stat()
            let path = root.appending(path: name).path
            #expect(lstat(path, &st) == 0 && DiskSnapshot.kept(path, st) == 0)
        }
        let meter = EraseMeter([Removed](), at: 0)
        meter.watchSnapshots(at: s.root)
        try Eraser.remove(root, meter)
        #expect(meter.held == nil && meter.watched == nil && !s.exists(root))
    }

    @Test func finderNeverTellsLess() throws {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let free = try #require(DiskSpace.current(at: home)?.free)
        // Other programs write all the time.
        if let finder = DiskSpace.inFinder(at: home) { #expect(finder > free - 500_000_000) }
    }

    /// A folder on a disk that has a snapshot, with things in it that are older than the snapshot and one, `yangi`, that is not. How to make one: docs/architecture.md, "macOS nusxalari".
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CUBEAM_SNAPSHOT_FOLDER"] != nil))
    func heldToTheByte() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["CUBEAM_SNAPSHOT_FOLDER"]!)
        #expect(DiskSnapshot.all(at: folder).count == 1)
        var old: [UInt64: Int64] = [:]
        // Each clone and each second name weighs once.
        try TreeWalker.walk(folder) { e in
            if e.isRegularFile, e.name != "yangi", !e.name.hasPrefix("klon") { old[e.inode] = e.allocated }
            return .go
        }
        let meter = EraseMeter([Removed](), at: 0)
        meter.watchSnapshots(at: folder)
        try Eraser.remove(folder, meter)
        print("held:", meter.held?.bytes ?? 0)
        #expect(meter.held?.bytes == old.values.reduce(0, +))
    }
}
