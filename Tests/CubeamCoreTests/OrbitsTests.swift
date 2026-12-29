import Foundation
import simd
import Testing
@testable import CubeamCore

/// Where the cubes of the disk map stand: nothing may hide a name, nothing may be lost, and a face may not lie about its folder.
@Suite struct OrbitsTests {
    static let kinds: [String: @Sendable (Int) -> Double] = [
        "even": { _ in 40 }, "halves": { 400 / pow(2, Double($0)) }, "thirds": { 300 / Double($0 + 1) }, "giant": { $0 == 0 ? 900 : 900 / 40 / Double($0) },
        "twins": { $0 < 2 ? 220 : 60 / Double($0) }, "steps": { 90 * pow(0.93, Double($0)) }, "roots": { 120 / Double($0 + 1).squareRoot() },
    ]
    private static let counts = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 15, 33, 120, 500], unit = 82.857142857
    static let cases = kinds.keys.sorted().flatMap { k in counts.map { (k, $0) } }

    private func sizes(_ kind: String, _ n: Int) -> [Double] { (0..<n).map(Self.kinds[kind]!) }
    private func need(_ gb: Double) -> Double { gb >= 1000 ? 37 : gb >= 100 ? 29 : 21.2 }
    private func name(_ i: Int?) -> Orbits.Name { .init(wide: i.map { $0 % 5 == 0 ? 63 : $0 % 3 == 0 ? 24 : 45 } ?? 30, high: 10) }
    private func made(_ sizes: [Double], own: Double = 46, unit: Double = unit) -> Orbits {
        Orbits(sizes, whole: sizes.reduce(0, +), unit: unit, own: .init(wide: own, high: 18), fits: { $1 >= need(sizes[$0]) }, name: { i, _ in name(i) })
    }

    @Test(arguments: cases) func everyFolderIsSomewhere(_ kind: String, _ n: Int) {
        let sizes = sizes(kind, n), o = made(sizes), alone = o.seats.compactMap(\.index).sorted(), rest = o.gathered ?? n..<n
        #expect(!o.seats.isEmpty && alone == Array(0..<rest.lowerBound) && rest.upperBound == n)
        #expect(rest.count != 1, "one alone is no crowd")
        #expect(o.seats.count(where: { $0.index == nil }) == (rest.isEmpty ? 0 : 1))
        #expect(alone.count <= (rest.isEmpty ? Orbits.most + 2 : Orbits.most))
        #expect(o == made(sizes), "the same folders stand the same way")
    }

    /// The larger folder has the larger face, and while differences are not softened a face is as large as its folder.
    @Test(arguments: cases) func facesTellTheTruth(_ kind: String, _ n: Int) {
        let sizes = sizes(kind, n), o = made(sizes)
        #expect(o.seats.map(\.edge) == o.seats.map(\.edge).sorted(by: >) && (o.seats.first?.edge ?? 0) < 0.75 * o.core)
        let all = o.seats.map { (size: $0.index.map { sizes[$0] } ?? sizes[o.gathered!].reduce(0, +), edge: $0.edge) }
        for (a, b) in zip(all, all.dropFirst()) where b.edge > 0.05 {
            let power = log(a.edge / b.edge) / log(a.size / b.size)
            #expect(a.size >= b.size && (a.size == b.size || (0.33...0.51).contains(power)), "\(a) \(b)")
        }
    }

    /// While they travel no name touches another one or a cube, none goes behind the middle, and all stay in the scene.
    @Test(arguments: cases) func nothingTouches(_ kind: String, _ n: Int) {
        // What can be freed makes the words of the middle wide in some languages.
        for wide in [46.0, 72] { stand(made(sizes(kind, n), own: wide), wide) }
    }
    private func stand(_ o: Orbits, _ wide: Double) {
        let plane = Orbits.Plane(), own = 18 / Self.unit
        let middle = Orbits.Area(x: 0, y: -Orbits.tall * o.core - 0.05 - own, wide: wide / Self.unit, high: own)
        for t in stride(from: 0, through: o.time, by: 4) {
            var full: [Orbits.Area] = []
            for s in o.seats {
                let w = name(s.index), c = Orbits.Cube(edge: s.edge, wide: w.wide / Self.unit, high: w.high / Self.unit)
                let a = Orbits.areas(plane.seen(s.angle + Orbits.pace(s.radius) * t, s.radius), c)
                for one in [a.cube, a.name] {
                    #expect(one.gap(toMiddle: o.core, middle) > 0 && full.allSatisfy { one.gap(to: $0) > 0 }, "after \(t) seconds")
                    #expect(abs(one.x) + one.wide < Orbits.side && one.y + one.high < Orbits.top && one.y - one.high > -Orbits.low)
                }
                full += [a.cube, a.name]
            }
        }
    }

    /// The light a cube draws behind it does not run into the names of others: near its cube, where it is bright, hardly any lies on it. Without that rule there were twice as many.
    @Test func lightKeepsOffTheNames() {
        let plane = Orbits.Plane()
        var hits = 0, names = 0
        for (kind, n) in Self.cases {
            let o = made(sizes(kind, n)), under = o.seats.map { s in let w = name(s.index); return Orbits.areas(plane.seen(s.angle, s.radius), .init(edge: s.edge, wide: w.wide / Self.unit, high: w.high / Self.unit)).name }
            names += under.count
            for (i, s) in o.seats.enumerated() {
                hits += under.indices.count { j in j != i && stride(from: 0.1, through: 0.6, by: 0.05).contains { let p = plane.seen(s.angle - $0, s.radius); return abs(p.x - under[j].x) < under[j].wide && abs(p.y - under[j].y) < under[j].high } }
            }
        }
        #expect(hits * 20 < names, "\(hits) of \(names)")
    }

    /// The cubes are on their way when a folder opens, in the smallest window too. Only in a few full ones no place lets them go for long.
    @Test(arguments: kinds.keys.sorted(), [71.875, unit]) func theyTravel(_ kind: String, _ unit: Double) {
        let short = Self.counts.flatMap { n in [46.0, 72].map { (word: "\(n) \($0)", time: made(sizes(kind, n), own: $0, unit: unit).time) } }.filter { $0.time < 8 }
        #expect(short.count < 4, "\(short.map { "\($0.word): \(Int($0.time))" })")
    }

    /// The same disk stands the same way in every version, until somebody means to change it.
    @Test(arguments: [
        ("thirds", 1, "60 0,973,-1103,3085"),
        ("twins", 4, "60 0,977,-433,3272 1,977,768,2754 2,361,2328,3791 3,295,-1739,2057"),
        ("steps", 8, "12 0,715,624,3894 1,690,-933,2961 2,665,1799,3272 3,641,619,2650 4,618,-43,3583 5,596,-418,2349 6,575,2154,2057 7,555,-1671,1766"),
        ("giant", 12, "60 0,977,-867,2442 +,361,763,3728 1,286,1595,3085"),
        ("roots", 20, "40 +,977,-495,3920 0,544,685,2884 1,457,142,3402 2,413,1318,3661 3,385,-294,3143 4,364,-1608,2624 5,348,1785,2349 6,334,-2066,1766 7,323,-725,2057"),
        ("thirds", 60, "48 +,977,-278,3583 0,654,628,2650 1,463,1567,3894 2,378,-1700,2961 3,327,94,3272 4,293,-910,1839 5,267,1763,2276"),
        ("even", 500, "60 +,977,-707,2603 0,50,2246,3568"),
    ]) func theyStandWhereTheyStood(_ kind: String, _ n: Int, _ places: String) {
        let o = made(sizes(kind, n))
        #expect("\(Int(o.time)) " + o.seats.map { s in "\(s.index.map(String.init) ?? "+"),\(whole(s.edge)),\(whole(s.angle)),\(whole(s.radius))" }.joined(separator: " ") == places)
    }
    private func whole(_ x: Double) -> Int { Int((x * 1000).rounded()) }

    // MARK: The way

    @Test func theySlowDownAndHalt() {
        for time in [4.0, 32, 60] {
            let way = stride(from: 0, through: 3 * time, by: 0.1).map { Orbits.gone($0, of: time) }
            #expect(way[0] == 0 && abs(way.last! - time) < 1e-9 && zip(way, way.dropFirst()).allSatisfy { $0 <= $1 && $1 - $0 < 0.1001 })
        }
        #expect(Orbits.gone(5, of: 0) == 0)
        #expect(Orbits.pace(1.62) > Orbits.pace(4))
    }

    /// A closed cube has no trail, and one that would run into another cube fades before it.
    @Test func trailsEndBeforeOtherCubes() {
        let plane = Orbits.Plane(), ways = Orbits.stops([(0.6, 3, 0.8, false), (0.2, 3, 0.8, true), (-2.6, 3, 0.8, false)], plane)
        #expect(ways[1] == [9, 0, 9, 0])
        #expect(ways[0].x < 0.4 && ways[0].y == 1)
        #expect(ways[2].x > 1)
    }

    @Test func anEmptyFolderHasNoCubes() {
        let o = made([])
        #expect(o.seats.isEmpty && o.gathered == nil && o.time == 0 && o.core > 1)
        #expect(made([0, 0, 0]).seats.map(\.index) == [0, nil], "nothing of any size: all but one stand together")
    }

    /// Entering a folder may not be felt.
    @Test func itIsFoundAtOnce() {
        let sizes = sizes("steps", 500), clock = ContinuousClock()
        #expect((0..<3).map { _ in clock.measure { _ = made(sizes) } }.min()! < .milliseconds(900))
    }
}
