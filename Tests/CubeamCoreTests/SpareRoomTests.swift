import Foundation
import Testing
@testable import CubeamCore

/// What the disk map promises to free has to be there, once, and nowhere else.
@Suite struct SpareRoomTests {
    private func item(_ path: String, _ size: Int64, _ verdict: Verdict = .safe, _ kind: CleanItem.Kind = .junk, ticked: Bool? = nil) -> CleanItem {
        CleanItem(url: URL(filePath: path), kind: kind, name: path, group: "", size: size, verdict: verdict, preselected: ticked ?? (verdict == .safe))
    }

    @Test func aFolderKnowsWhatLiesInIt() {
        let s = SpareRoom([item("/u/a/Library/Caches/x", 5), item("/u/a/Library/Caches/y", 7), item("/u/a/Library Old/z", 100), item("/u/a/Libra", 1000)])
        #expect(s.total == 1112)
        #expect(s.size(in: "/u/a/Library", of: 50) == 12)
        #expect(s.size(in: "/u/a/Library/Caches/x", of: 5) == 5)
        #expect(s.size(in: "/u/a", of: 5000) == 1112)
        #expect(s.size(in: "/", of: 5000) == 1112)
        #expect(s.size(in: "/u/a/Library/Cache", of: 5000) == 0 && s.size(in: "/u/b", of: 9) == 0 && s.size(in: "", of: 9) == 0)
    }
    /// A folder and what lies in it are found by two sections: it can go only once.
    @Test func nothingIsCountedTwice() {
        let s = SpareRoom([item("/p/build/deep/a", 3), item("/p/build", 10), item("/p/build", 10), item("/p/build-2", 4)])
        #expect(s.total == 14 && s.size(in: "/p", of: 99) == 14)
        #expect(s.size(in: "/p/build/deep", of: 6) == 6, "all of it goes with the folder around it")
    }
    @Test func onlyWhatIsSureIsPromised() {
        let s = SpareRoom([item("/a", 1, .review), item("/b", 2, .blocked), item("/c", 4)])
        #expect(s.total == 4)
        #expect(SpareRoom.none.total == 0 && SpareRoom.none.size(in: "/", of: 5) == 0)
    }
    /// What waits for the person stands beside what surely goes, and nothing is in both.
    @Test func whatWaitsIsCountedApart() {
        let all = [item("/p/copy", 10, .review), item("/p/copy/build", 4), item("/p/old", 7, .review), item("/q", 5), item("/q/in", 2, .review), item("/r", 9, .blocked)]
        let sure = SpareRoom(all), left = SpareRoom(all, byHand: true).without(sure)
        #expect(sure.total == 9 && left.total == 13, "of the copy only what is not counted already, and nothing of a folder that goes as a whole")
        #expect(left.size(in: "/p", of: 99) == 13 && left.size(in: "/p/copy", of: 10) == 6 && left.size(in: "/q", of: 5) == 0 && left.size(in: "/r", of: 9) == 0)
        #expect(left.without(.none) == left && left.without(left) == .none)
    }
    /// Safe and still not ticked by itself: the home page does not count it, and here it waits for the person too.
    @Test func onlyWhatIsTickedIsSure() {
        let all = [item("/p/done", 8, ticked: false), item("/p/old", 5), item("/p/open", 3, .review)]
        #expect(SpareRoom(all).total == 5 && SpareRoom(all, byHand: true).total == 11)
    }
    @Test func noMoreThanThereIs() { #expect(SpareRoom([item("/a/b", 90)]).size(in: "/a", of: 40) == 40) }

    /// Files of one sort lie in many places and count where they lie.
    @Test func piecesCountWhereTheyLie() {
        let p = Pieces(.chats, id: "chats", [.init(path: "/h/.agent/one/1", size: 2), .init(path: "/h/.agent/two/1", size: 3)])
        let s = SpareRoom([item("/h/.agent", 5, .safe, .pieces(p))])
        #expect(s.total == 5 && s.size(in: "/h/.agent/two", of: 30) == 3 && s.size(in: "/h/.agent", of: 30) == 5)
    }

    /// The page "can be freed": a folder that goes as a whole is one cube, and of a mixed one only the part.
    @Test func looseThingsComeOutOfTheirFolders() async throws {
        let s = try Sandbox()
        try s.file("Projects/app/build/a.bin", bytes: 4_000_000)
        try s.file("Projects/app/code/b.bin", bytes: 3_000_000)
        try s.file("Movies/c.mov", bytes: 2_000_000)
        let map = try await DiskMapScanner(s.workspace, fullAccess: true).scan(disk: nil) { _ in }
        let build = s.workspace.home.appending(path: "Projects/app/build").path, spare = SpareRoom([item(build, 4_000_000)]), all = map.names.loose(in: map.names.disk(map), spare)
        #expect(all.map(\.paths) == [[build]] && all.map(\.size) == [4_000_000])
        #expect(map.names.loose(in: map.names.disk(map), .none).isEmpty)
        let one = DiskThing(gathering: map.names.things(in: map.names.disk(map)))
        #expect(one.canOpen && map.names.things(in: one).map(\.id) == one.gathered.map(\.id) && !one.gathered.map(\.id).contains(one.id))
    }

    // MARK: The number in a lid

    @Test func aNumberIsInTheUnitOfTheWhole() {
        let gb: Int64 = 1_000_000_000
        #expect(Language.uz.number(300_000_000, inUnitOf: 2_400_000_000) == "0,3")
        #expect(Language.en.number(300_000_000, inUnitOf: 2_400_000_000) == "0.3")
        #expect(Language.uz.number(148 * gb, inUnitOf: 494 * gb) == "148")
        #expect(Language.uz.number(98_200_000_000, inUnitOf: 494 * gb) == "98")
        #expect(Language.uz.number(2_440_000_000, inUnitOf: 494 * gb) == "2,4")
        #expect(Language.uz.number(9_960_000_000, inUnitOf: 494 * gb) == "10")
        // The list beside it says "24,5", "24,5", "24,4" and "148".
        for (size, told) in [(24_500_000_000, "25"), (24_460_000_000, "25"), (24_430_000_000, "24"), (148_460_000_000, "148")] as [(Int64, String)] { #expect(Language.uz.number(size, inUnitOf: 494 * gb) == told) }
        #expect(Language.uz.number(40_000_000, inUnitOf: 494 * gb) == "0,04")
        #expect(Language.uz.number(148 * gb, inUnitOf: 1_800 * gb) == "0,15")
        #expect(Language.uz.number(1_240 * gb, inUnitOf: 1_800 * gb) == "1,2")
        #expect(Language.uz.number(52_300_000, inUnitOf: 900_000_000) == "52")
    }
}
