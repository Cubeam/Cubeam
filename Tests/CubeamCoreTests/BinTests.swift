import Foundation
import Testing
@testable import CubeamCore

/// The panel said "Savat 549 KB" while Finder showed an empty Trash: only Finder's own notes lay in it.
@Suite struct BinTests {
    private func bin(_ s: Sandbox) throws -> URL {
        let folder = try #require(s.workspace.trashOverride)
        try s.fm.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @Test func theNotesOfFinderAreNoContents() throws {
        let s = try Sandbox(), trash = try bin(s)
        #expect(Bin.look(in: s.workspace) == Bin(isEmpty: true))
        try s.file(".DS_Store", bytes: 544_772, in: trash)
        #expect(Bin.look(in: s.workspace) == Bin(isEmpty: true))
        // Beside something else they are left out as well, and what lies deeper goes with its folder.
        try s.file("eski/a.bin", bytes: 40_000, in: trash)
        try s.file("eski/.DS_Store", bytes: 8_000, in: trash)
        #expect(Bin.look(in: s.workspace) == Bin(size: try TreeWalker.measure(trash.appending(path: "eski")).size, isEmpty: false))
    }

    /// Emptying takes these too, so they are counted like anything else.
    @Test func otherHiddenFilesCount() throws {
        let s = try Sandbox(), file = try s.file(".env", bytes: 40_000, in: try bin(s))
        #expect(Bin.look(in: s.workspace) == Bin(size: try TreeWalker.measure(file).size, isEmpty: false))
    }

    @Test func whatTakesNoRoomStillLiesThere() throws {
        let s = try Sandbox(), trash = try bin(s)
        try s.fm.createDirectory(at: trash.appending(path: "bosh"), withIntermediateDirectories: true)
        #expect(Bin.look(in: s.workspace) == Bin(size: 0, isEmpty: false))
    }

    @Test func aClosedTrashIsNotAnEmptyOne() throws {
        let s = try Sandbox()
        #expect(Bin.look(in: s.workspace) == nil)
    }
}
