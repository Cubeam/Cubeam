import Foundation
import simd

/// The disk map while the disk is being read: which cubes stand there, where, and how large they are by now. Sizes only grow, the largest of them changes, and nobody knows
/// yet how it will end, so a cube takes the widest free place and makes room slowly along its orbit. Where the last reading left it, it stands at once.
public struct Growing: Sendable {
    /// What has been counted of one thing.
    public struct Entry: Sendable {
        public let id: Int, paths: [String], size: Double, isDone: Bool
        public init(id: Int, paths: [String], size: Double, isDone: Bool) { (self.id, self.paths, self.size, self.isDone) = (id, paths, size, isDone) }
    }
    public enum Key: Hashable, Sendable {
        case thing(Int)
        /// The small ones, together in one cube.
        case rest
    }
    /// How a cube looks on its way in or out, in parts of what it will be: how large, how far from the middle, how far behind its place on the orbit, how much of its name.
    public struct Look: Sendable {
        public var edge, radius, turn, name: Double
        static let whole = Look(edge: 1, radius: 1, turn: 0, name: 1)
        /// From the middle out, along a bend.
        static func coming(_ e: Double) -> Look {
            func unit(_ x: Double) -> Double { min(1, max(0, x)) }
            let k = unit((e - 0.25) / 0.75)
            return Look(edge: k * k * (3 - 2 * k), radius: 1 - pow(1 - e, 3), turn: (e - 1) * 0.8, name: unit((e - 0.6) / 0.35))
        }
    }
    public struct Cube: Sendable, Identifiable {
        public let id: Key
        public internal(set) var size: Double, isDone: Bool
        /// What of it is shown: 0 is not there yet.
        public internal(set) var come = 0.0
        /// How far its number is engraved, and how far its seam shines because it is being read.
        public internal(set) var ink = 0.0, lit = 0.0
        public internal(set) var edge: Double, angle = 0.0, radius = 0.0
        /// It gives its place to a larger one.
        public private(set) var leaves = false
        /// Where it was when it changed its mind the last time. From there it goes on, or it would jump.
        private var turned: (come: Double, look: Look)?
        mutating func leave(_ now: Bool) {
            guard now != leaves else { return }
            (turned, leaves) = ((come, look), now)
        }
        public var look: Look {
            guard let was = turned else { return .coming(come) }
            let a = was.look
            if leaves {
                // It begins slowly and grows small nearly where it stands. Off to the middle at full speed it was seen to jump: the page draws only 30 pictures a second until something goes.
                let part = was.come > 0 ? min(1, come / was.come) : 0, k = part * part * (3 - 2 * part)
                return Look(edge: a.edge * k, radius: a.radius * (0.8 + 0.2 * k), turn: a.turn, name: a.name * k * k * k)
            }
            let k = was.come < 1 ? min(1, max(0, (come - was.come) / (1 - was.come))) : 1, b = Look.whole
            return Look(edge: a.edge + (b.edge - a.edge) * k, radius: a.radius + (b.radius - a.radius) * k, turn: a.turn * (1 - k), name: a.name + (b.name - a.name) * k)
        }
        var isBusy: Bool, isHome = false, turn = 0.0, slide = 0.0, wide: Double, high: Double
    }

    /// The bar and the button stand under the scene: cubes stay above them.
    static let low = 3.80, high = Orbits.top - 0.1
    public let core: Double
    public private(set) var cubes: [Cube] = []
    /// Largest first: those that stand together in one cube.
    public private(set) var rest: [Entry] = []
    private let whole: Double, isStill: Bool, homes: [String: OrbitHomes.Home]
    private var of: Double, unit: Double, name: Orbits.Area

    /// `whole`: all that is taken on the disk. `own`: the name under the middle, in points. `isStill`: nothing moves, and a cube comes when all of it is counted.
    public init(whole: Double, unit: Double, own: Orbits.Name, homes: [String: OrbitHomes.Home] = [:], isStill: Bool = false) {
        (self.whole, self.unit, self.homes, self.isStill, of) = (max(whole, 1), unit, homes, isStill, 0.22 * max(whole, 1))
        core = min(Orbits.edge, 1.86 / (0.707 * (1 + cbrt(0.3))))
        name = Orbits.under(core, own, unit)
    }

    /// The window has another size. Everybody stays, and makes room where that is needed.
    public mutating func fit(unit: Double, own: Orbits.Name) { (self.unit, name) = (unit, Orbits.under(core, own, unit)) }

    func edge(_ size: Double) -> Double { max(0.05, min(core * cbrt(min(1, of / whole)), 0.74 * core) * (size / of).squareRoot()) }

    /// News of the reading. `fits`: can the number of this size be read on a lid that wide, in points? `name`: what stands under a cube, in points,
    /// told with how many the small ones are.
    public mutating func take(_ list: [Entry], fits: (Double, Double) -> Bool, name: (Key, Int) -> Orbits.Name) {
        let list = list.sorted { ($0.size, $1.id) > ($1.size, $0.id) }, shown = Set(cubes.filter { !$0.leaves }.map(\.id))
        // One that stands there stays, until another one is clearly larger. One that had a place the last time will most likely need it again.
        func rank(_ e: Entry) -> Double { e.size * (shown.contains(.thing(e.id)) ? 1.25 : 1) * (home(of: e) == nil ? 1 : 1.6) }
        let able = list.filter { (!isStill || $0.isDone) && fits($0.size, edge($0.size) * unit) }.map { (rank($0), $0) }.sorted { ($0.0, $1.1.id) > ($1.0, $0.1.id) }
        let big = able.prefix(Orbits.most).map(\.1), taken = Set(big.map(\.id))
        rest = list.filter { !taken.contains($0.id) }
        let sum = rest.reduce(0) { $0 + $1.size }, isBusy = rest.contains { !$0.isDone }
        var want = big.map { (key: Key.thing($0.id), size: $0.size, isDone: $0.isDone, isBusy: !$0.isDone, home: home(of: $0)) }
        if rest.count > 1, fits(sum, edge(sum) * unit), !(isStill && isBusy && !shown.contains(.rest)) { want.append((.rest, sum, false, isBusy, homes[OrbitHomes.rest])) }
        let wanted = Set(want.map(\.key))
        for i in cubes.indices where !wanted.contains(cubes[i].id) { cubes[i].leave(true) }
        for w in want {
            let n = name(w.key, rest.count), wide = n.wide / unit + 0.05, high = n.high / unit
            if let i = cubes.firstIndex(where: { $0.id == w.key }) {
                (cubes[i].size, cubes[i].isDone, cubes[i].isBusy, cubes[i].wide, cubes[i].high) = (w.size, w.isDone, w.isBusy, wide, high)
                cubes[i].leave(false)
                continue
            }
            var c = Cube(id: w.key, size: w.size, isDone: w.isDone, edge: edge(w.size), isBusy: w.isBusy, wide: wide, high: high)
            if let h = w.home { (c.angle, c.radius, c.isHome) = (h.angle, h.radius, true) } else if let at = place(c) { (c.angle, c.radius) = at } else { continue }
            cubes.append(c)
        }
    }
    private func home(of e: Entry) -> OrbitHomes.Home? {
        guard !homes.isEmpty else { return nil }
        for p in e.paths { if let h = homes[p] { return h } }
        return nil
    }

    // MARK: Room

    private func areas(_ c: Cube, _ at: Orbits.Place, _ edge: Double) -> [Orbits.Area] {
        let a = Orbits.areas(Orbits.Plane().seen(at.angle, at.radius), .init(edge: edge, wide: c.wide, high: c.high))
        return [a.cube, a.name]
    }
    /// How wide the free room around it is: from the other cubes and their names, from the middle and from the edges of the scene.
    private func gap(_ c: Cube, _ at: Orbits.Place, _ edge: Double, _ others: [Orbits.Area]) -> Double {
        var g = 9.0
        for x in areas(c, at, edge) {
            g = min(g, x.gap(toMiddle: core, name), Orbits.side - abs(x.x) - x.wide, Self.high - x.y - x.high, Self.low + x.y - x.high)
            for o in others { g = min(g, x.gap(to: o)) }
        }
        return g
    }
    private func others(than id: Key) -> [Orbits.Area] { cubes.filter { $0.id != id && !$0.leaves }.flatMap { areas($0, ($0.angle, $0.radius), $0.edge) } }

    /// The widest free place. It will still grow, so it is taken for a large one.
    private func place(_ c: Cube) -> Orbits.Place? {
        let there = cubes.filter { !$0.leaves }, edge = isStill ? c.edge : max(c.edge, 0.62)
        // The places of those that have not come yet are kept free: later nobody has to move for them.
        let kept = homes.values.filter { h in !there.contains { $0.isHome && $0.angle == h.angle && $0.radius == h.radius } }
            .flatMap { h in let a = Orbits.areas(Orbits.Plane().seen(h.angle, h.radius), .init(edge: h.edge, wide: h.wide, high: h.high)); return [a.cube, a.name] }
        let others = others(than: c.id) + kept
        var best: Orbits.Place?, high = isStill ? 0.04 : -9
        for k in 0..<10 {
            let r = Orbits.near + (Orbits.far - Orbits.near) * (Double(k) + 0.5) / 10
            guard !there.contains(where: { abs($0.radius - r) < 0.07 }) else { continue }
            for i in 0..<72 {
                let a = Double(i) / 72 * 2 * .pi - .pi, g = gap(c, (a, r), edge, others), s = min(g, 0.5) + 0.05 * cos(a)
                if g > (isStill ? 0.04 : -9), s > high { (high, best) = (s, (a, r)) }
            }
        }
        return best
    }

    /// `dt` seconds go by.
    public mutating func step(_ dt: Double) {
        func near(_ rate: Double) -> Double { isStill ? 1 : 1 - exp(-dt * rate) }
        of += (max(0.22 * whole, cubes.map(\.size).max() ?? 0) - of) * near(2.5)
        for i in cubes.indices {
            let c = cubes[i]
            cubes[i].come += ((c.leaves ? 0 : 1) - c.come) * near(c.leaves ? 5 : 3.2)
            cubes[i].edge += (edge(c.size) - c.edge) * near(5)
            cubes[i].ink += ((c.isDone && c.come > 0.9 || c.isDone && isStill ? 1 : 0) - c.ink) * near(4)
            cubes[i].lit += ((c.isBusy ? 1 : 0) - c.lit) * near(4)
        }
        cubes.removeAll { $0.leaves && $0.come < 0.03 }
        guard !isStill else { return }
        // Those that come near each other slide apart along their orbits: no jump, and never fast.
        for i in cubes.indices where !cubes[i].leaves && !cubes[i].isHome {
            var c = cubes[i]
            let others = others(than: c.id), h = 0.05
            func cost(_ a: Double, _ r: Double) -> Double { max(0, 0.22 - gap(c, (a, r), c.edge, others)) }
            let now = cost(c.angle, c.radius)
            var push = 0.0, out = 0.0
            if now > 0 {
                push = -(cost(c.angle + h, c.radius) - cost(c.angle - h, c.radius)) / (2 * h)
                out = -(cost(c.angle, c.radius + h) - cost(c.angle, c.radius - h)) / (2 * h)
                if now > 0.2, abs(push) < 0.05 { push = 0.4 }
            }
            let most = 0.34 / c.radius
            c.turn += (min(most, max(-most, push * (1 + now * 3) * 0.9 / c.radius)) - c.turn) * near(3)
            c.slide += (min(0.16, max(-0.16, out * 0.4)) - c.slide) * near(3)
            c.angle += (c.turn + (homes.isEmpty ? Orbits.pace(c.radius) : 0)) * dt
            c.radius = min(Orbits.far, max(Orbits.near, c.radius + c.slide * dt))
            cubes[i] = c
        }
    }
}

// MARK: The end

extension Orbits {
    /// The name under the cube in the middle.
    static func under(_ core: Double, _ own: Name, _ unit: Double) -> Area {
        Area(x: 0, y: -tall * core - 0.05 - own.high / unit, wide: max(0.62, own.wide / unit + 0.05), high: own.high / unit)
    }
    private init(_ o: Orbits, _ at: [Place], _ time: Double) {
        self.init(core: o.core, seats: zip(o.seats, at).map { Seat(index: $0.index, edge: $0.edge, angle: $1.angle, radius: $1.radius) }, gathered: o.gathered, time: time)
    }
    private init(core: Double, seats: [Seat], gathered: Range<Int>?, time: Double) { (self.core, self.seats, self.gathered, self.time) = (core, seats, gathered, time) }

    /// The same cubes, as near as can be to where they are now: `from` tells it for a seat, or nil for one that is new. When the reading ends nobody crosses the way of another.
    /// Without room for that the cubes stay where they were found.
    public func settled(unit: Double, own: Name, name: (Int?) -> Name, from: (Int?) -> (angle: Double, radius: Double)?) -> Orbits {
        let cubes = seats.map { s in let n = name(s.index); return Cube(edge: s.edge, wide: n.wide / unit + 0.05, high: n.high / unit) }
        let from = seats.map { from($0.index) }
        guard from.contains(where: { $0 != nil }), let found = Self.settle(cubes, from, core, Self.under(core, own, unit)) else { return self }
        return Orbits(self, found.at, found.time)
    }

    /// Nobody moves further than needed. The rules are those of the page: 0.09 between cubes and names, and nothing touches while they travel.
    static func settle(_ list: [Cube], _ from: [Place?], _ core: Double, _ name: Area) -> (at: [Place], time: Double)? {
        let plane = Plane(), n = list.count
        func box(_ k: Int, _ at: Place) -> [Area] { let a = areas(plane.seen(at.angle, at.radius), list[k]); return [a.cube, a.name] }
        func between(_ a: [Area], _ b: [Area]) -> Double { var g = 9.0; for x in a { for y in b { g = min(g, x.gap(to: y)) } }; return g }
        func alone(_ b: [Area]) -> Double { b.reduce(9) { min($0, $1.gap(toMiddle: core, name), side - abs($1.x) - $1.wide, top - $1.y - $1.high, low + $1.y - $1.high) } }
        func gap(_ k: Int, _ at: Place, _ full: [[Area]?]) -> Double {
            let b = box(k, at)
            var g = alone(b)
            for (j, o) in full.enumerated() where j != k { if let o { g = min(g, between(b, o)) } }
            return g
        }
        func free(_ at: [Place]) -> Double {
            var good = 0.0
            for t in stride(from: 0, through: last, by: 4) {
                let all = at.enumerated().map { box($0, ($1.angle + pace($1.radius) * t, $1.radius)) }
                guard all.indices.allSatisfy({ i in alone(all[i]) >= 0.05 && all[..<i].allSatisfy { between(all[i], $0) >= 0.05 } }) else { break }
                good = t
            }
            return good
        }
        func worst(_ at: [Place], _ full: [[Area]?]) -> Double { at.indices.map { gap($0, at[$0], full) }.min() ?? 9 }
        // Nothing has to move when all stand well already: opened again, the page looks as it did.
        let known = from.compactMap { $0 }
        if known.count == n, worst(known, known.enumerated().map { box($0, $1) }) >= 0.09 {
            let time = free(known)
            if time >= 8 { return (known, time) }
        }
        var roll = Chance(seed: 5), best: (score: Double, at: [Place], time: Double)?
        for round in 0..<14 {
            let wild = Double(round) * 0.05
            var at: [Place?] = from.map { f in f.map { ($0.angle + (roll.next() - 0.5) * wild * 2, min(far, max(near, $0.radius + (roll.next() - 0.5) * wild))) } }
            var full: [[Area]?] = at.enumerated().map { i, p in p.map { box(i, $0) } }
            for k in 0..<n where at[k] == nil {
                var high = -9.0
                for i in 0..<9 {
                    let r = near + (far - near) * (Double(i) + 0.5) / 9
                    for j in 0..<48 {
                        let a = Double(j) / 48 * 2 * .pi - .pi + Double(round) * 0.03, g = min(gap(k, (a, r), full), 0.5) + 0.08 * list[k].edge * cos(a)
                        if g > high { (high, at[k]) = (g, (a, r)) }
                    }
                }
                full[k] = at[k].map { box(k, $0) }
            }
            var now = at.compactMap { $0 }
            guard now.count == n else { continue }
            for _ in 0..<160 {
                var least = 9.0
                for k in 0..<n {
                    let g = gap(k, now[k], full)
                    least = min(least, g)
                    guard g <= 0.2 else { continue }
                    var high = g, to: Place?
                    for (da, dr) in [(1.0, 0.0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)] {
                        let p = (now[k].angle + da * 0.05, min(far, max(near, now[k].radius + dr * 0.05))), q = gap(k, p, full)
                        if q > high + 1e-4 { (high, to) = (q, p) }
                    }
                    if let to { (now[k], full[k]) = (to, box(k, to)) }
                }
                if least > 0.2 { break }
            }
            let room = worst(now, full)
            guard room >= 0.09 else { continue }
            var way = 0.0
            for (f, p) in zip(from, now) { if let f { way += abs(p.angle - f.angle) * p.radius + abs(p.radius - f.radius) } }
            let time = free(now), score = min(time, 24) / 24 - 0.8 * way / Double(n) + min(room, 0.2)
            if score > best?.score ?? -.infinity { best = (score, now, time) }
        }
        return best.map { ($0.at, $0.time) }
    }
}

// MARK: Places that are kept

/// Where the things of the disk stood the last time, for every size of the window. Only on this Mac, beside the settings: paths are in it.
public struct OrbitHomes: Codable, Equatable, Sendable {
    public struct Home: Codable, Equatable, Sendable {
        public var angle, radius, edge, wide, high: Double
        public init(angle: Double, radius: Double, edge: Double, wide: Double, high: Double) { (self.angle, self.radius, self.edge, self.wide, self.high) = (angle, radius, edge, wide, high) }
        var isSound: Bool { [angle, radius, edge, wide, high].allSatisfy(\.isFinite) && (Orbits.near...Orbits.far).contains(radius) && (0...2).contains(edge) && (0...5).contains(wide) && (0...5).contains(high) }
    }
    /// The cube of the small ones. No path is written like that.
    public static let rest = "+"
    /// By the step of the window, then by path.
    private var steps: [String: [String: Home]] = [:]
    public init() {}
    public subscript(step: Int) -> [String: Home] {
        get { steps[String(step)] ?? [:] }
        set { steps[String(step)] = newValue }
    }

    static func file(in support: URL, id: String) -> URL { support.appending(components: id, "orbits", "homes.json") }
    /// Missing or broken: places are looked for anew.
    public static func read(in support: URL, id: String) -> OrbitHomes {
        guard let d = try? Data(contentsOf: file(in: support, id: id)), let all = try? JSONDecoder().decode(OrbitHomes.self, from: d), all.steps.values.allSatisfy({ $0.values.allSatisfy(\.isSound) }) else { return .init() }
        return all
    }
    public func save(in support: URL, id: String) {
        let file = Self.file(in: support, id: id), folder = file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        guard let d = try? JSONEncoder().encode(self), (try? d.write(to: file, options: .atomic)) != nil else { return }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}
