import Foundation
import simd

/// The disk map: a folder stands in the middle as the sun, and what lies in it goes around it on orbits of its own. Where every cube stands, and how large it is.
///
/// The face of a cube is as large as the folder: the eye compares faces and not volumes. The large ones stand further out and nearer to the reader.
/// Places are tried out with chances that always fall the same way, so the same folders always stand the same way.
public struct Orbits: Equatable, Sendable {
    /// One cube on its way around the middle.
    public struct Seat: Equatable, Sendable {
        /// Which one of the list it is, or nil for the cube that holds the small ones together.
        public let index: Int?
        public let edge: Double
        /// From the reader to the right, and how far from the middle.
        public let angle, radius: Double
    }
    /// What stands under a cube: half its width and half its height, in points.
    public struct Name: Equatable, Sendable {
        public let wide, high: Double
        public init(wide: Double, high: Double) { (self.wide, self.high) = (wide, high) }
    }

    /// The edge of the cube in the middle.
    public let core: Double
    /// Largest first.
    public let seats: [Seat]
    /// Those that stand together in one cube.
    public let gathered: Range<Int>?
    /// For so many seconds they can go on before two names or two cubes would touch.
    public let time: Double

    // MARK: Measures

    /// The most cubes a page has, without the one for the small ones.
    public static let most = 8
    static let edge = 1.32, near = 1.62, far = 4.05
    /// How much further the lids lean to the reader than those of the cube of the first page.
    public static let tilt = 0.28
    /// From the middle to the edges of the scene.
    static let side = 4.62, top = 2.85, low = 3.85
    /// How steep the plane of the orbits is seen and how much it leans, in radians, and how far the eye is from its middle.
    static let high = 31 * Double.pi / 180, roll = -7 * Double.pi / 180
    public static let distance = 8.6
    /// What the innermost folder goes in a second, in radians, and for how long at the most.
    static let speed = 0.5 * Double.pi / 180, last = 60.0
    /// While a place is looked for, edges are taken by steps: if a size changes a little, no cube jumps.
    static let step = 1.10

    /// How steep a lid is seen: so much lower it looks.
    public static let lid = sin(asin(0.8 / 2.64.squareRoot()) + tilt)
    /// The half height of a cube in the picture, for an edge of 1.
    public static let tall = 0.707 * lid + 0.5 * (1 - lid * lid).squareRoot()

    // MARK: The plane

    /// The plane of the orbits as the window sees it: to its right, towards the reader, and up from it. Each is told as right, up and near.
    public struct Plane: Equatable, Sendable {
        public let x, y, z: SIMD3<Double>
        /// Turned about the upright axis.
        public let turn: Double
        /// `turn` and `rise`: the pointer or the first flight looks at it from elsewhere.
        public init(turn: Double = 0, rise: Double = 0) {
            let p = Orbits.high + rise, a = cos(p), b = sin(p), c = cos(Orbits.roll), d = sin(Orbits.roll)
            (x, y, z) = ([c, d, 0], [d * b, -c * b, a], [-d * a, c * a, b])
            self.turn = turn
        }
        /// Where something is in the plane: to the right and towards the reader.
        public func flat(_ angle: Double, _ radius: Double) -> SIMD2<Double> { [sin(angle + turn) * radius, cos(angle + turn) * radius] }
        /// Where it is seen, from the middle: to the right, up, and how near to the reader. What is near spreads out, and what is far draws together.
        public func seen(_ angle: Double, _ radius: Double) -> SIMD3<Double> {
            let f = flat(angle, radius), p = x * f.x + y * f.y, k = Orbits.distance / (Orbits.distance - p.z)
            return [p.x * k, p.y * k, p.z]
        }
    }

    // MARK: The way

    /// As the planets do: what is further in goes faster. Radians in a second.
    public static func pace(_ radius: Double) -> Double { speed * pow(near / radius, 1.5) }
    /// How much of its time it has gone after `age` seconds: evenly, and slowly to a halt.
    public static func gone(_ age: Double, of time: Double) -> Double {
        guard time > 0 else { return 0 }
        let full = time / 0.8, x = min(1, age / full), u = (x - 0.6) / 0.4
        return full * (x < 0.6 ? x : 0.6 + 0.4 * (1 - (1 - u) * (1 - u)) * 0.5)
    }

    /// The trail of a cube fades before it meets another one, or the light would seem to come out of that. In front of a closed cube all of it goes, in front of an open one half.
    /// For each: at which angle behind it and how much, for the two nearest. The share grows slowly as the cubes come nearer, so nothing jumps.
    public static func stops(_ all: [(angle: Double, radius: Double, edge: Double, isShut: Bool)], _ plane: Plane) -> [SIMD4<Double>] {
        let tall = 0.5 * (1 - lid * lid).squareRoot(), at = all.map { plane.seen($0.angle, $0.radius) }, step = 0.05
        return all.enumerated().map { i, o in
            guard !o.isShut else { return [9, 0, 9, 0] }
            var hits = [(at: Double, share: Double)](repeating: (9, 0), count: all.count)
            for n in 1..<60 {
                let s = Double(n) * step, p = plane.seen(o.angle - s, o.radius)
                for (j, b) in all.enumerated() where j != i {
                    let dx = abs(p.x - at[j].x), dy = abs(p.y - at[j].y), half = 0.707 * b.edge
                    let d = min(half - dx, lid * max(0, half - dx) + tall * b.edge - dy) + 0.20, k = min(1, max(0, d / (0.14 + 0.10 * b.edge))) * (b.isShut ? 1 : 0.5)
                    guard k > 0 else { continue }
                    if hits[j].share == 0 { hits[j].at = s }
                    hits[j].share = max(hits[j].share, k)
                }
            }
            let found = hits.filter { $0.share > 0 }.sorted { $0.at < $1.at }
            return [found.first?.at ?? 9, found.first?.share ?? 0, found.count > 1 ? found[1].at : 9, found.count > 1 ? found[1].share : 0]
        }
    }

    // MARK: Who stands where

    /// `sizes`: what lies in the folder, largest first, and `whole` all of it. `unit`: points to one unit of the scene.
    /// `fits`: can its number be read on a lid that wide, in points? `name` tells what stands under it, for nil and a range under the cube of the small ones. `own` is the name of the middle.
    public init(_ sizes: [Double], whole: Double, unit: Double, own: Name, fits: (Int, Double) -> Bool, name: (Int?, Range<Int>) -> Name) {
        let top = max(sizes.first ?? 0, 1e-9), all = max(whole, top), n = sizes.count
        // Where one folder holds nearly all, both it and the middle get a little smaller.
        let core = min(Self.edge, 1.86 / (0.707 * (1 + cbrt((sizes.first ?? 0) / all))))
        func sum(from: Int) -> Double { sizes[min(from, n)...].reduce(0, +) }
        /// The edge for a size, when all from `from` on are gathered.
        func edge(_ size: Double, _ power: Double, _ from: Int) -> Double {
            let of = max(top, sum(from: from)), base = min(core * cbrt(of / all), 0.74 * core)
            return max(0.05, base * pow(size / of, power))
        }
        /// How many can stand by themselves with a number that can be read. One alone is never gathered.
        func most(_ power: Double) -> Int {
            for k in stride(from: n <= Self.most + 2 ? n : min(Self.most, n - 2), to: 1, by: -1) where k < n - 1 || k == n {
                if (0..<k).allSatisfy({ fits($0, edge(sizes[$0], power, k) * unit) }) { return k }
            }
            return 1
        }
        // Of many folders of nearly one size the gathered ones would outweigh all: there the difference is told a little softer, so that more of them can stand.
        var power = 0.5, first = most(power)
        for p in [0.42, 1.0 / 3] where first < 5 {
            let k = most(p)
            if k > first { (power, first) = (p, k) }
        }
        for k in stride(from: min(first, n), to: 0, by: -1) where k != n - 1 {
            let rest = k..<n
            var all: [(index: Int?, edge: Double)] = (0..<k).map { ($0, edge(sizes[$0], power, k)) }
            if !rest.isEmpty { all.append((nil, edge(sum(from: k), power, k))) }
            all.sort { $0.edge > $1.edge }
            let cubes = all.map { c in let w = name(c.index, rest); return Cube(edge: c.edge, wide: w.wide / unit + 0.05, high: w.high / unit) }
            guard let found = Self.places(cubes, core, Name(wide: own.wide / unit + 0.05, high: own.high / unit)) else { continue }
            self.core = core
            seats = zip(all, found.at).map { Seat(index: $0.index, edge: $0.edge, angle: $1.angle, radius: $1.radius) }
            gathered = rest.isEmpty ? nil : rest
            time = found.time
            return
        }
        (self.core, seats, gathered, time) = (core, [], nil, 0)
    }

    struct Cube { var edge, wide, high: Double }
    typealias Place = (angle: Double, radius: Double)
    /// Something in the picture: its middle and its halves.
    struct Area {
        var x, y, wide, high: Double
        func gap(to o: Area) -> Double { max(abs(x - o.x) - wide - o.wide, abs(y - o.y) - high - o.high) }
        /// From the cube in the middle, whose top and foot are pointed, and from its name.
        func gap(toMiddle core: Double, _ name: Area) -> Double {
            let l = Orbits.lid, out = max(0, abs(x) - wide), h = l * max(0, 0.707 * core - out) + 0.5 * (1 - l * l).squareRoot() * core
            return min(max(abs(x) - wide - 0.707 * core, abs(y) - high - h), gap(to: name))
        }
    }
    /// A cube and the name under it.
    static func areas(_ p: SIMD3<Double>, _ c: Cube) -> (cube: Area, name: Area) {
        let t = tall * c.edge
        return (Area(x: p.x, y: p.y, wide: 0.707 * c.edge, high: t), Area(x: p.x, y: p.y - t - 0.05 - c.high, wide: c.wide, high: c.high))
    }
    private static func isInView(_ x: Double, _ c: Cube, _ a: (cube: Area, name: Area)) -> Bool {
        abs(x) + max(0.707 * c.edge, c.wide) < side && a.cube.y + a.cube.high < top && a.name.y - c.high > -low
    }

    /// Chances that always fall the same way.
    private struct Chance {
        var seed: UInt32
        mutating func next() -> Double {
            seed &+= 0x6D2B79F5
            var t = (seed ^ seed >> 15) &* (1 | seed)
            t = (t &+ (t ^ t >> 7) &* (61 | t)) ^ t
            return Double(t ^ t >> 14) / 4294967296
        }
    }

    /// Every folder has an orbit and an angle of its own. nil when they do not find room.
    static func places(_ given: [Cube], _ middle: Double, _ own: Name) -> (at: [Place], time: Double)? {
        func calm(_ e: Double) -> Double { pow(step, (log(e) / log(step) - 1e-6).rounded(.up)) }
        let cubes = given.map { Cube(edge: calm($0.edge), wide: $0.wide, high: $0.high) }, core = calm(middle), n = cubes.count, still = Plane()
        guard n > 0 else { return ([], 0) }
        let inner = n < 4 ? 0 : n < 6 ? 1 : n < 8 ? 2 : 3, outer = n - inner
        let name = Area(x: 0, y: -tall * core - 0.05 - own.high, wide: max(0.62, own.wide), high: own.high), mid = near + (far - near) * 0.36
        let bands = inner > 0 ? [(near, mid), (mid, far)] : [(near, mid), (near + 0.5, far)]
        var all: [(score: Double, at: [Place])] = [], roll = Chance(seed: UInt32(11 + n))
        for _ in 0..<260 {
            // Which one goes on which orbit: those inside and those outside change among themselves.
            let lanes = [inner, outer].map { count in (0..<count).map { (roll.next(), $0) }.sorted { $0.0 < $1.0 }.map(\.1) }
            var at: [Place] = [], full: [Area] = [], score = 0.0, pull = 0.0
            for (i, c) in cubes.enumerated() {
                let isDeep = i >= outer, lane = lanes[isDeep ? 0 : 1], k = lane[isDeep ? i - outer : i], band = bands[isDeep ? 0 : 1], r = band.0 + (band.1 - band.0) * (Double(k) + 0.5) / Double(lane.count)
                var mine: (angle: Double, at: (cube: Area, name: Area), gap: Double, x: Double)?, best = -Double.infinity
                for _ in 0..<26 {
                    let a = (roll.next() * 2 - 1) * .pi, p = still.seen(a, r), here = areas(p, c)
                    guard isInView(p.x, c, here) else { continue }
                    var gap = min(here.cube.gap(toMiddle: core, name), here.name.gap(toMiddle: core, name))
                    for b in full { gap = min(gap, here.cube.gap(to: b), here.name.gap(to: b)) }
                    guard gap >= 0.09 else { continue }
                    let good = min(gap, 0.55) + 0.30 * c.edge * cos(a) + 0.12 * roll.next()
                    if good > best { (best, mine) = (good, (a, here, gap, p.x)) }
                }
                guard let mine else { break }
                at.append((mine.angle, r))
                full += [mine.at.cube, mine.at.name]
                score += min(mine.gap, 0.5) + 0.45 * c.edge * cos(mine.angle)
                pull += mine.x * c.edge * c.edge
            }
            guard at.count == n else { continue }
            let ways = at.map(\.angle).sorted(), hole = max(zip(ways.dropFirst(), ways).map { $0 - $1 }.max() ?? 0, ways[0] + 2 * .pi - ways[n - 1])
            let high = full.map { $0.y + $0.high }.max()!, deep = full.map { $0.y - $0.high }.min()!
            all.append((score / Double(n) - 0.16 * abs(pull) - 0.28 * max(0, hole - 2 * .pi / Double(n) * 1.5) - 0.22 * abs(high + deep + 0.9), at))
        }
        /// For how long nothing touches while all of them go.
        func free(_ at: [Place]) -> Double {
            for t in stride(from: 4, through: last, by: 4) {
                var full: [Area] = []
                for (c, o) in zip(cubes, at) {
                    let p = still.seen(o.angle + pace(o.radius) * t, o.radius), own = areas(p, c)
                    guard isInView(p.x, c, own), min(own.cube.gap(toMiddle: core, name), own.name.gap(toMiddle: core, name)) >= 0.05,
                          !full.contains(where: { own.cube.gap(to: $0) < 0.05 || own.name.gap(to: $0) < 0.05 }) else { return t - 4 }
                    full += [own.cube, own.name]
                }
            }
            return last
        }
        /// How much of the light the cubes draw behind them lies on the names of others, or right beside them. Near its cube it is wide and strong.
        func glare(_ at: [Place]) -> Double {
            let names = zip(at, cubes).map { areas(still.seen($0.angle, $0.radius), $1).name } + [name]
            var sum = 0.0
            for (i, o) in at.enumerated() {
                for s in stride(from: 0.10, through: 1.5, by: 0.1) {
                    let p = still.seen(o.angle - s, o.radius), wide = 0.12 + 0.35 * cubes[i].edge * exp(-s * o.radius / cubes[i].edge)
                    for (j, n) in names.enumerated() where j != i { sum += exp(-s / 1.15) * min(1, max(0, 1 - max(abs(p.x - n.x) - n.wide, abs(p.y - n.y) - n.high) / wide)) }
                }
            }
            return 0.1 * sum
        }
        let best = all.sorted { $0.score > $1.score }.prefix(40).map { let time = free($0.at); return (score: $0.score + 0.6 * time / 60 - 2 * glare($0.at), at: $0.at, time: time) }
        // A picture that stands at once is only taken where there is no other: how pretty the light lies does not make up for that.
        let going = best.filter { $0.time >= 8 }
        return (going.isEmpty ? best : going).max { $0.score < $1.score }.map { ($0.at, $0.time) }
    }
}
