import Foundation
import simd
import Testing
@testable import Cubeam
@testable import CubeamCore

/// The page of the disk while the disk is read, picture by picture: whatever changes its mind on the way goes on from where it is seen.
@MainActor @Suite struct OrbitRiseTests {
    private static let frame = OrbitFrame(CGSize(width: 1120, height: 740)), picture = 1.0 / 60
    private struct Seen { var at: CGPoint, edge: Double, name: Double }
    /// The furthest any cube that can be seen went from one picture to the next, in points; how much of its size it won or lost; and how suddenly its name came or went.
    private struct Watch {
        var way = 0.0, size = 0.0, name = 0.0
        /// The same way for those whose name can be read: a jump of these is what a person sees.
        var read = 0.0
        var was: [Int: Seen] = [:]
    }
    private func thing(_ id: Int, _ gb: Double, isDone: Bool = false) -> Rising.Item {
        let node = DiskNode(id: id, kind: .folder, name: "Papka \(id)", path: "/uydirma/\(id)", size: Int64(gb * 1e9))
        return .init(thing: DiskThing(places: [node], name: .plain(node.name), size: node.size, count: 1, isWhole: true, about: nil, spots: []), isDone: isDone, id: id)
    }
    private func told(_ items: [Rising.Item], entries: Int, isCounted: Bool = false) -> OrbitRising {
        var r = Rising()
        (r.items, r.sum, r.entries) = (items.sorted { $0.thing.size > $1.thing.size }, items.reduce(0) { $0 + $1.thing.size }, entries)
        r.isCounted = isCounted
        return OrbitRising(now: r, language: .uz, whole: 500_000_000_000, number: "500", name: "Disk", wide: 20)
    }
    private func begin(_ items: [Rising.Item]) -> OrbitRise {
        let rise = OrbitRise(told([], entries: 0), step: Self.frame.step, isStill: false)
        rise.take(told(items, entries: 1))
        return rise
    }
    private func run(_ rise: OrbitRise, _ pictures: Int, _ w: inout Watch, _ picture: Double = OrbitRiseTests.picture) {
        for _ in 0..<pictures {
            _ = rise.step(picture)
            let s = rise.scene(Self.frame.eye, Orbits.Plane(), Self.frame), names = s.names.dropFirst()
            var now: [Int: Seen] = [:]
            for (c, n) in zip(s.scene.cubes, names) { if let id = n.id { now[id] = Seen(at: s.eye.point(of: c.at), edge: Double(c.edge) * Self.frame.unit, name: n.alpha) } }
            for (id, a) in w.was {
                // One that has gone altogether was too small to be seen.
                let b = now[id] ?? Seen(at: a.at, edge: 0, name: 0)
                if max(a.edge, b.edge) > 7 { w.way = max(w.way, hypot(a.at.x - b.at.x, a.at.y - b.at.y)); w.size = max(w.size, abs(a.edge - b.edge)) }
                w.name = max(w.name, abs(a.name - b.name))
                if min(a.name, b.name) > 0.5 { w.read = max(w.read, hypot(a.at.x - b.at.x, a.at.y - b.at.y)) }
            }
            w.was = now
        }
    }
    private func isCalm(_ w: Watch, _ text: String, way: Double = 17) { #expect(w.way < way && w.size < 7 && w.name < 0.35, "\(text): \(w.way) points, size \(w.size), name \(w.name)") }

    private nonisolated static let moments = [2, 5, 9, 13, 18, 22, 27, 32, 38, 45, 60, 90]
    /// Two small ones stand together in one cube. One of them grows, so nothing is left to stand together. This happens in the first seconds of a first reading.
    private var early: [Rising.Item] { [thing(1, 90), thing(2, 5), thing(3, 5), thing(4, 5)] }
    private var late: [Rising.Item] { [thing(1, 90), thing(2, 40), thing(3, 45), thing(4, 5)] }

    @Test(arguments: moments) func theSmallOnesLeaveFromWhereTheyAre(_ moment: Int) throws {
        let rise = begin(early)
        var w = Watch()
        run(rise, moment, &w)
        #expect(w.was[OrbitFacts.group] != nil, "the small ones are on their way")
        rise.take(told(late, entries: 2))
        run(rise, 90, &w)
        #expect(w.was[OrbitFacts.group] == nil)
        isCalm(w, "left after \(moment) pictures")
    }
    @Test(arguments: moments, [1, 4, 8, 14, 25]) func theSmallOnesComeBackFromWhereTheyAre(_ moment: Int, _ away: Int) throws {
        let rise = begin(early)
        var w = Watch()
        run(rise, moment, &w)
        rise.take(told(late, entries: 2))
        run(rise, away, &w)
        rise.take(told(late + [thing(5, 5), thing(6, 5)], entries: 3))
        run(rise, 120, &w)
        #expect(try #require(w.was[OrbitFacts.group]).name > 0.95)
        isCalm(w, "left after \(moment), back after \(away)")
    }
    /// While nothing is quick the page draws only 30 pictures a second, so a cube that begins to leave is seen a thirtieth of a second later: on a real disk it had gone 34 points by then.
    @Test(arguments: [8, 14, 20, 30, 60, 100], [1, 3, 6, 40]) func nobodyIsSeenToJumpInSlowPictures(_ moment: Int, _ away: Int) {
        let rise = begin(early)
        var w = Watch()
        run(rise, moment, &w, 1.0 / 30)
        rise.take(told(late, entries: 2))
        run(rise, away, &w, 1.0 / 30)
        rise.take(told(late + [thing(5, 5), thing(6, 5)], entries: 3))
        run(rise, 60, &w, 1.0 / 30)
        #expect(w.read < 10 && w.name < 0.45, "left after \(moment), back after \(away): \(w.read) points, name \(w.name)")
    }

    /// More things than there is room for: one that has just come gives its place to a larger one.
    @Test(arguments: moments) func aThingLeavesFromWhereItIs(_ moment: Int) {
        let few = (1...8).map { thing($0, $0 == 8 ? 12 : 30 + Double($0)) }
        let rise = begin(few)
        var w = Watch()
        run(rise, moment, &w)
        #expect(w.was[8] != nil)
        rise.take(told(few + [thing(9, 60)], entries: 2))
        run(rise, 90, &w)
        #expect(w.was[8] == nil && w.was[9] != nil)
        isCalm(w, "left after \(moment)")
    }
    /// Between the last folder and the map the light of the middle swells and sinks. It begins and ends without a step, and with less motion it stands still.
    @Test(arguments: [false, true], [20, 70, 130, 200]) func theLightLivesUntilTheMapIsThere(_ isStill: Bool, _ moment: Int) {
        let rise = OrbitRise(told([], entries: 0), step: Self.frame.step, isStill: isStill), all = [thing(1, 90, isDone: true), thing(2, 40, isDone: true)]
        var stars: [Double] = []
        func run(_ n: Int) { for _ in 0..<n { _ = rise.step(Self.picture); stars.append(Double(rise.scene(Self.frame.eye, Orbits.Plane(), Self.frame).scene.star)) } }
        rise.take(told(all, entries: 1))
        run(60)
        let before = stars.count
        rise.take(told(all, entries: 2, isCounted: true))
        run(moment)
        let counted = Array(stars[before...])
        #expect(isStill ? Set(counted).count == 1 : moment < 70 || counted.max()! - counted.min()! > 0.15, "\(counted.min()!) to \(counted.max()!)")
        var f = OrbitFacts(way: [0], size: 500_000_000_000, number: "500", name: "Disk", things: [(1, 90), (2, 40)].map { id, gb in
            var t = OrbitFacts.Thing(id: id, size: Int64(gb) * 1_000_000_000, number: "\(gb)")
            t.places = ["/uydirma/\(id)"]
            return t
        })
        f.gathered = [30, 30]
        rise.finish(f, had: OrbitBody.Level(f, Self.frame.step))
        run(200)
        #expect(rise.landed != nil)
        if !isStill { #expect(zip(stars[before...], stars[(before + 1)...]).allSatisfy { abs($0 - $1) < 0.02 }) }
    }

    /// The reading ends while some have just come: they go over into the finished map from where they are seen.
    @Test(arguments: moments) func theEndTakesThemWhereTheyAre(_ moment: Int) {
        let rise = begin(early), step = Self.frame.step
        var w = Watch()
        run(rise, 60, &w)
        rise.take(told(late, entries: 2))
        run(rise, moment, &w)
        let sizes = [1: 90, 3: 45, 2: 40, 4: 5].sorted { $0.value > $1.value }
        var f = OrbitFacts(way: [0], size: 500_000_000_000, number: "500", name: "Disk", things: sizes.map { id, gb in
            var t = OrbitFacts.Thing(id: id, size: Int64(gb) * 1_000_000_000, number: "\(gb)", opens: true)
            (t.name, t.wide, t.places) = ("Papka \(id)", 30, ["/uydirma/\(id)"])
            return t
        })
        f.wide = 20
        f.gathered = sizes.map { _ in 30 }
        rise.finish(f, had: OrbitBody.Level(f, step))
        run(rise, 200, &w)
        #expect(rise.landed != nil)
        // Now they travel to other places, and that is quicker than growing.
        isCalm(w, "ended after \(moment)", way: 22)
    }
}
