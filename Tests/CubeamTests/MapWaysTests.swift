import CubeamCore
import Foundation
import Testing
@testable import Cubeam

/// What the page of the disk says can go, what it leaves to the person, and where it leads.
@MainActor @Suite struct MapWaysTests {
    private static let gb: Int64 = 1_000_000_000, chats = "/private/tmp/claude-501", cache = "/private/var/folders/ab/cd/C/org.blender"

    private func model() -> MapModel {
        var next = 0
        func node(_ path: String, _ size: Int64, _ kids: [DiskNode] = [], kind: DiskNode.Kind = .folder) -> DiskNode {
            next += 1
            return DiskNode(id: next, kind: kind, name: (path as NSString).lastPathComponent, path: path, size: size, count: 1, children: kids)
        }
        let claude = node(Self.chats, 10 * Self.gb, [node(Self.chats + "/a", 6 * Self.gb), node(Self.chats + "/b", 4 * Self.gb)])
        let blender = ["/private/var/folders/ab/cd/C", "/private/var/folders/ab/cd", "/private/var/folders/ab", "/private/var/folders"].reduce(node(Self.cache, 5 * Self.gb)) { node($1, 5 * Self.gb, [$0]) }
        let system = node("", 15 * Self.gb, [node("/private/tmp", 10 * Self.gb, [claude]), blender], kind: .system)
        let home = node("/Users/a", 30 * Self.gb, [node("/Users/a/Projects", 30 * Self.gb, [node("/Users/a/Projects/build", 20 * Self.gb), node("/Users/a/Projects/code", 10 * Self.gb)])], kind: .home)
        let map = MapModel()
        map.show(DiskMap(root: node("", 45 * Self.gb, [home, system], kind: .disk), closed: 0, names: DiskNames(home: "/Users/a", installed: ["org.blender": "Blender"], places: ["org.blender": "/Applications/Blender.app"])))
        return map
    }
    private func item(_ path: String, _ size: Int64, _ verdict: Verdict) -> CleanItem { CleanItem(url: URL(filePath: path), kind: .junk, name: path, group: "", size: size, verdict: verdict, preselected: verdict == .safe) }
    /// The things among the passing files.
    private func passing(_ map: MapModel) throws -> [DiskThing] {
        let names = try #require(map.map?.names), system = try #require(map.path.first.flatMap { names.things(in: $0).first { $0.kind == .system } })
        return names.things(in: try #require(names.things(in: system).first))
    }

    @Test func bothAmountsStandApart() throws {
        let map = model()
        map.know([(.agents, [item(Self.chats + "/a", 6 * Self.gb, .review), item(Self.chats + "/b", 4 * Self.gb, .safe)]), (.developer, [item("/Users/a/Projects/build", 20 * Self.gb, .review)])])
        #expect(map.spare.total == 4 * Self.gb && map.byHand.total == 26 * Self.gb)
        let claude = try #require(try passing(map).first { $0.paths == [Self.chats] }), way = try #require(map.found(in: claude))
        #expect(way == .init(section: .agents, size: 4 * Self.gb, path: Self.chats, isAll: false, byHand: 6 * Self.gb))

        map.showSpare()
        #expect(map.isSpare && !map.isByHand && map.focus?.size == 4 * Self.gb && map.things.map(\.size) == [4 * Self.gb])
        map.showSpare(isByHand: true)
        #expect(map.isSpare && map.isByHand && map.focus?.size == 26 * Self.gb && map.things.reduce(0) { $0 + $1.size } == 26 * Self.gb)
        #expect(Set(map.things.compactMap { map.way(on: $0)?.section }) == [.agents, .developer])
        // What was chosen has gone, and the page shows what is left.
        map.know([(.agents, [item(Self.chats + "/a", 6 * Self.gb, .review)]), (.developer, [])])
        #expect(map.isByHand && map.focus?.size == 6 * Self.gb)
        map.know([(.agents, []), (.developer, [])])
        #expect(!map.isSpare && !map.isByHand && map.path.count == 1)
    }

    /// Nobody has read the page of the apps yet: the name is enough. Once it is read, its list decides.
    @Test func aCacheLeadsToItsApp() throws {
        let map = model(), all = try passing(map), blender = try #require(all.first { $0.paths == [Self.cache] })
        #expect(map.keeper(of: blender, among: nil) == .init(section: .apps, size: 5 * Self.gb, path: "/Applications/Blender.app", isAll: true))
        #expect(map.keeper(of: blender, among: []) == nil)
        #expect(try map.keeper(of: #require(all.first { $0.paths == [Self.chats] }), among: nil) == nil)
    }

    #if DEBUG
    /// After every update the lists of the last look are gone, and an empty place above the disk would say that nothing can go.
    @Test func offersToLookWhereNobodyHas() throws {
        let mac = try PretendMac()
        setenv("CUBEAM_SANDBOX", mac.root.path, 1)
        defer { unsetenv("CUBEAM_SANDBOX") }
        let app = AppModel()
        try #require(app.workspace.trashOverride != nil)
        #expect(app.asksToLook)
        app.map.know([(.junk, [item("/Users/a/x", 2 * Self.gb, .safe)])])
        #expect(!app.asksToLook, "what is known is told, even before all is read")
        app.map.know([])
        #expect(app.asksToLook)
        for s in [Cubeam.Section.junk, .agents, .developer] { app[s].readAt = .now }
        #expect(!app.asksToLook, "all was read, and there is nothing")
    }
    #endif
}
