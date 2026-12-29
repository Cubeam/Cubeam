import Testing
@testable import CubeamCore

/// The columns of the disk: every name in sight, both sides alike, and never more than nine.
@Suite struct DiskColumnsTests {
    private static let skews: [[Float]] = [
        [1, 1, 1, 1, 1, 1, 1, 1, 1], [1, 0.8, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1, 0.05], [1, 0.02, 0.01, 0.01, 0.01, 0, 0, 0, 0], [1, 0.95, 0.9, 0.1, 0.1, 0.1, 0.09, 0.08, 0.07],
    ]

    @Test(arguments: 1...9) func bothSidesAreAlike(_ n: Int) {
        for all in Self.skews {
            let plan = DiskColumns(shares: Array(all.prefix(n)))
            #expect(plan.seats.count == n && plan.tiles.count == n && plan.heights.count == n)
            for s in plan.seats { #expect(plan.seats.contains(.init(x: -s.x, z: s.z))) }
            for (i, a) in plan.seats.enumerated() { for b in plan.seats.dropFirst(i + 1) { #expect(abs(a.x - b.x) >= 1 || abs(a.z - b.z) >= 1) } }
            #expect(plan.seats[0].z == plan.seats.map(\.z).min() && (n == 2 || n == 4 || plan.seats[0].x == 0))
            #expect(DiskColumns.lost(plan.seats, plan.heights) == 0)
        }
    }

    /// Shut they are one cube, without a hole and without a place that two have.
    @Test(arguments: 1...9) func tilesFillTheCube(_ n: Int) {
        for hasRest in [false, true] {
            let tiles = DiskColumns(shares: Array(Self.skews[1].prefix(n)), hasRest: hasRest).tiles
            #expect(abs(tiles.reduce(0) { $0 + $1.wide * $1.deep } - 9) < 0.001)
            for t in tiles { #expect(abs(t.x) + t.wide / 2 < 1.501 && abs(t.z) + t.deep / 2 < 1.501) }
            for (i, a) in tiles.enumerated() { for b in tiles.dropFirst(i + 1) { #expect(abs(a.x - b.x) > (a.wide + b.wide) / 2 - 0.001 || abs(a.z - b.z) > (a.deep + b.deep) / 2 - 0.001) } }
        }
    }

    /// The rest stands at the right, in front where it is low, and further back where it would hide a name.
    @Test func restHidesNothing() {
        let own: [Float] = [1, 0.8, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1]
        for rest: Float in [0, 0.02, 0.1, 0.2, 0.35, 0.5, 0.8, 1] {
            let top = max(1, rest), plan = DiskColumns(shares: own.map { $0 / top } + [rest], hasRest: true)
            #expect(plan.seats[8].x == 1, "\(rest)")
            #expect(DiskColumns.lost(plan.seats, plan.heights) < 0.001, "\(rest) at \(plan.seats[8])")
            #expect(plan.seats[0] == .init(x: 0, z: -1))
            // Its height is as true as that of the others.
            #expect(plan.heights[8] == DiskColumns.low + DiskColumns.high * rest)
        }
        #expect(DiskColumns(shares: own + [0.05], hasRest: true).seats[8].z == 1)
        #expect(DiskColumns(shares: own + [1], hasRest: true).seats[8].z == -1)
        // Even where many small things outweigh everything that has a name.
        let tiny = DiskColumns(shares: [0.03, 0.03, 0.03, 0.03, 0.03, 0.03, 0.03, 0.03, 1], hasRest: true)
        #expect(tiny.seats[8] == .init(x: 1, z: -1) && DiskColumns.lost(tiny.seats, tiny.heights) == 0)
        for n in 2...8 {
            let few = DiskColumns(shares: Array(repeating: 0.1, count: n - 1) + [1], hasRest: true)
            #expect(DiskColumns.lost(few.seats, few.heights) == 0 && few.seats[n - 1].x == few.seats.filter { $0.z == few.seats[n - 1].z }.map(\.x).max(), "\(n)")
        }
    }

    @Test func neverMoreThanNine() {
        #expect(DiskColumns.own(of: 9, hasSmall: false) == 9)
        #expect(DiskColumns.own(of: 9, hasSmall: true) == 8)
        #expect(DiskColumns.own(of: 10, hasSmall: false) == 8)
        #expect(DiskColumns.own(of: 40, hasSmall: true) == 8)
        #expect(DiskColumns.own(of: 3, hasSmall: true) == 3)
        for count in 0...30 { for hasSmall in [false, true] {
            let own = DiskColumns.own(of: count, hasSmall: hasSmall), rest = own < count || hasSmall ? 1 : 0
            #expect(own + rest <= DiskColumns.most)
        } }
    }

    /// The free room has no column, however large it is, and nothing else is lost: the columns are the disk without it.
    @Test(arguments: [3, 9, 10, 40], [false, true]) func freeRoomIsNoColumn(_ count: Int, _ hasSmall: Bool) {
        func node(_ id: Int, _ kind: DiskNode.Kind, _ size: Int64) -> DiskNode { DiskNode(id: id, kind: kind, name: "a\(id)", path: kind == .folder ? "/a\(id)" : "", size: size, count: 1) }
        let top: [DiskNode] = (1..<count).map { node($0, .folder, Int64(100 - $0)) } + [node(100, .system, 60)] + (hasSmall ? [node(101, .small, 5)] : []) + [node(102, .free, 800)]
        let map = DiskMap(root: DiskNode(id: 0, kind: .disk, size: top.reduce(0) { $0 + $1.size }, children: top), closed: 0, names: DiskNames(home: "/Users/a", installed: [:]))
        let things = map.names.things(in: map.names.disk(map)), (own, others) = DiskColumns.parted(things)
        #expect(things.contains { $0.kind == .free })
        #expect(own.count + (others.isEmpty ? 0 : 1) == min(DiskColumns.most, count + (hasSmall ? 1 : 0)))
        #expect(!(own + others).contains { $0.kind == .free })
        #expect((own + others).reduce(0) { $0 + $1.size } == map.root.size - 800)
        #expect(own.map(\.size) == own.map(\.size).sorted(by: >) && own.last!.size >= others.first?.size ?? 0)
    }

    @Test func arrowsWalkTheGrid() throws {
        let plan = DiskColumns(shares: Self.skews[1])
        func at(_ x: Float, _ z: Float) throws -> Int { try #require(plan.seats.firstIndex(of: .init(x: x, z: z))) }
        let middle = try at(0, 0)
        #expect(try plan.next(to: middle, x: 1, z: 0) == at(1, 0))
        #expect(try plan.next(to: middle, x: -1, z: 0) == at(-1, 0))
        #expect(try plan.next(to: middle, x: 0, z: -1) == at(0, -1))
        #expect(try plan.next(to: middle, x: 0, z: 1) == at(0, 1))
        #expect(try plan.next(to: at(1, 1), x: 1, z: 0) == nil)
        #expect(plan.next(to: 20, x: 1, z: 0) == nil)
    }
}
