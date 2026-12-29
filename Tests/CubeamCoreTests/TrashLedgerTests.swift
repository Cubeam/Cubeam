import Foundation
import Testing
@testable import CubeamCore

@Suite struct TrashLedgerTests {
    private func trashed(_ s: Sandbox, _ name: String) async throws -> Removed {
        let file = try s.file("Library/Caches/\(name)/a.txt", bytes: 300)
        return try await s.remover().moveToTrash(CleanItem(url: file.deletingLastPathComponent(), kind: .junk, name: name, group: "", size: 300, verdict: .safe))
    }

    @Test func remembersUntilTheTrashIsEmptied() async throws {
        let s = try Sandbox(), file = TrashLedger.file(in: s.workspace, id: "sinov")
        let one = try await trashed(s, "bir"), two = try await trashed(s, "ikki")
        TrashLedger.save([one, two], to: file)
        let back = TrashLedger.load(file)
        #expect(back.map(\.item.name) == ["bir", "ikki"] && back.map(\.moves) == [one.moves, two.moves] && back.allSatisfy(\.isThere))
        try s.remover().erase(back[0])
        #expect(!s.exists(one.trashed) && s.exists(two.trashed))
        #expect(TrashLedger.load(file).map(\.item.name) == ["ikki"])
        TrashLedger.save([], to: file)
        #expect(!s.exists(file) && TrashLedger.load(file).isEmpty)
    }

    /// The Trash was emptied, and later the person threw away something of their own under the same name.
    @Test func neverErasesAnotherFileOfThatName() async throws {
        let s = try Sandbox(), file = TrashLedger.file(in: s.workspace, id: "sinov"), one = try await trashed(s, "bir")
        TrashLedger.save([one], to: file)
        let kept = try #require(TrashLedger.load(file).first), place = try #require(one.trashed)
        try FileManager.default.removeItem(at: place)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try Data("meniki".utf8).write(to: place.appending(path: "muhim.txt"))
        #expect(kept.isGone && !kept.isThere && TrashLedger.load(file).isEmpty)
        try s.remover().erase(kept)
        #expect(throws: SafetyError.missing) { try s.remover().putBack(kept) }
        #expect(s.exists(place.appending(path: "muhim.txt")))
    }

    /// A cache cleaned twice lies in the Trash twice, and both go.
    @Test func cleanedTwiceIsOneLine() async throws {
        let s = try Sandbox(), file = TrashLedger.file(in: s.workspace, id: "sinov"), one = try await trashed(s, "bir"), two = try await trashed(s, "bir")
        TrashLedger.save([one, two], to: file)
        let both = TrashLedger.load(file)
        #expect(both.count == 1 && both[0].item.size == 600 && both[0].moves.count == 2)
        #expect(TrashLedger.merged(both + both) == both)
        try s.remover().erase(both[0])
        #expect(!s.exists(one.trashed) && !s.exists(two.trashed))
    }

    @Test func aBrokenFileIsNoTrouble() throws {
        let s = try Sandbox(), file = TrashLedger.file(in: s.workspace, id: "sinov")
        #expect(TrashLedger.load(file).isEmpty)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{".utf8).write(to: file)
        #expect(TrashLedger.load(file).isEmpty)
    }

    /// Nobody was there to write the list when a clean-up was cut off, and its things are remembered all the same.
    @Test func aCleanUpThatWasCutOffIsRemembered() async throws {
        let s = try Sandbox(), id = "sinov", file = TrashLedger.file(in: s.workspace, id: id), folder = file.deletingLastPathComponent()
        func notes() throws -> [String] { (try? s.fm.contentsOfDirectory(atPath: folder.path))?.filter { $0 != "trash.json" } ?? [] }
        let before = try await trashed(s, "avval"), one = try await trashed(s, "bir"), two = try await trashed(s, "ikki"), other = try await trashed(s, "uç"), back = try await trashed(s, "qaytgan")
        TrashLedger.save([before], to: file)
        // Two at once. Neither ends, and the last line is only half written.
        let first = TrashLedger.Notes(in: s.workspace, id: id), second = TrashLedger.Notes(in: s.workspace, id: id)
        for r in [one, two, back] { first.add(r) }
        second.add(other); second.add(one)
        let half = try #require(try notes().first).description, writer = try FileHandle(forWritingTo: folder.appending(path: half))
        try writer.seekToEnd(); try writer.write(contentsOf: Data("{\"name\":\"yar".utf8)); try writer.close()
        try s.remover().putBack(back)

        let found = TrashLedger.load(in: s.workspace, id: id)
        #expect(Set(found.map(\.item.name)) == ["avval", "bir", "ikki", "uç"] && found.count == 4 && found.allSatisfy(\.isThere))
        // In the list from now on, each once, and what was noted is not read a second time.
        #expect(try notes().isEmpty && TrashLedger.load(file) == found && TrashLedger.load(in: s.workspace, id: id) == found)

        // One that came to its end leaves nothing.
        let third = TrashLedger.Notes(in: s.workspace, id: id)
        third.add(one)
        #expect(try notes().count == 1)
        third.end()
        #expect(try notes().isEmpty)
    }
}
