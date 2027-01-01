import Foundation
import simd

/// How the intro begins: a drop of light falls where the pointer stands, its ring wakes the edges of the open windows, and the dust on the glass lights up.
/// Lengths are heights of the screen, the middle is 0 and up is plus. Times are bars.
struct IntroOpening {
    /// The middle of a window and half its size.
    typealias Box = SIMD4<Double>
    struct Edge { var box: Box, corner: Double, start: Double, lights: Double }
    static let falls = 0.68, hits = 1.0, reach = 1.25, most = 12, grains = 5200

    let aspect: Double, at: SIMD2<Double>, far: Double, edges: [Edge]

    /// `windows` go from front to back. The edge of the screen is always the last.
    init(aspect: Double, corner: Double, at: SIMD2<Double>, windows: [Box]) {
        (self.aspect, self.at) = (aspect, at)
        let dx = abs(at.x) + aspect / 2, dy = abs(at.y) + 0.5, far = (dx * dx + dy * dy).squareRoot() * 1.04
        var all = windows.prefix(Self.most).map { w in Edge(box: w, corner: corner, start: Self.along(at - SIMD2(w.x, w.y), w.z, w.w), lights: Self.hits + Self.reach * abs(Self.away(at, w)) / far) }
        all.append(Edge(box: Box(0, 0, aspect / 2, 0.5), corner: 0.001, start: Self.along(at, aspect / 2, 0.5), lights: Self.hits + Self.reach * 0.86))
        // Each on a sixteenth of the bar and no two together, so that they ring as a tune.
        var last = Self.hits
        for i in all.indices.sorted(by: { (all[$0].lights, $0) < (all[$1].lights, $1) }) {
            last = max(last + 1 / 16, (all[i].lights * 16).rounded(.toNearestOrAwayFromZero) / 16)
            all[i].lights = last
        }
        (edges, self.far) = (all, far)
    }

    /// How far a point is from a window, and less than nothing within it.
    private static func away(_ p: SIMD2<Double>, _ w: Box) -> Double {
        let a = abs(p.x - w.x) - w.z, b = abs(p.y - w.y) - w.w, x = max(a, 0), y = max(b, 0)
        return (x * x + y * y).squareRoot() + min(max(a, b), 0)
    }
    /// Where along the edge of a window the light begins, counted as the shader does.
    private static func along(_ q: SIMD2<Double>, _ w: Double, _ h: Double) -> Double {
        let x = IntroFilm.cl(q.x, -w, w), y = IntroFilm.cl(q.y, -h, h)
        if abs(q.y) - h > abs(q.x) - w { return y > 0 ? x + w : 3 * w + 2 * h - x }
        return x > 0 ? 2 * w + h - y : 4 * w + 3 * h + y
    }

    /// The drop, the ring and the pointer, and then the edges, as `Scene` in the shader has them.
    func values(_ time: Double, pointer: SIMD3<Double>) -> [Double] {
        let hit = Self.hits, isHit = time >= hit, isThere = time > Self.falls && time < IntroFilm.parts + 0.9, since = time - hit, sm = IntroFilm.sm
        var all = [at.x, at.y, isHit ? 1 : IntroFilm.cl((time - Self.falls) / (hit - Self.falls)) * 0.9998, isHit ? exp(-since * 5) : 0]
        all += [isThere ? 1 : 0, isHit ? far * since / Self.reach : -1, isHit ? (1 - 0.45 * IntroFilm.cl(since / Self.reach)) * (1 - sm((since - Self.reach) / 0.45)) : 0, isHit ? 1 - sm((time - IntroFilm.parts - 0.1) / 0.7) : 0]
        all += [pointer.x, pointer.y, pointer.z, time * IntroFilm.bar]
        return all
    }
    func edges(_ time: Double) -> [Double] {
        (0...Self.most).flatMap { i -> [Double] in
            guard i < edges.count else { return [Double](repeating: 0, count: 8) }
            let e = edges[i], x = time - e.lights
            return [e.box.x, e.box.y, e.box.z, e.box.w, e.corner, e.start, x < 0 ? 0 : 1.2 * IntroFilm.sm(x / 0.62), x < 0 ? 0 : 1 - IntroFilm.sm((x - 0.5) / 0.9)]
        }
    }

    /// Eight numbers for each grain, as `Grain` in the shader has them: where it lies, when it lights up, four chances, and its plate.
    func dust() -> [Float] {
        var seed: UInt32 = 7
        func chance() -> Double { seed = seed &* 1_664_525 &+ 1_013_904_223; return Double(seed) / 4_294_967_296 }
        // Much of it lies along the edges of the windows.
        let windows = Array(edges.dropLast())
        var all: [Float] = []
        all.reserveCapacity(Self.grains * 8)
        for _ in 0..<Self.grains {
            var p = SIMD2((chance() - 0.5) * aspect, 0.0), late = 0.0
            p.y = chance() - 0.5
            let pick = chance(), which = chance(), run = chance(), j1 = chance() - 0.5, j2 = chance() - 0.5
            if !windows.isEmpty, pick < 0.42 {
                let k = min(windows.count - 1, Int(which * Double(windows.count))), e = windows[k].box
                var q = Self.point(run * 4 * (e.z + e.w), on: e)
                q.x += j1 * abs(j1) * 0.09
                q.y += j2 * abs(j2) * 0.09
                if !windows[..<k].contains(where: { Self.away(q, $0.box) < 0 }), abs(q.x) < aspect / 2, abs(q.y) < 0.5 { (p, late) = (q, windows[k].lights + 0.22) }
            }
            _ = (chance(), chance())
            let r = [chance(), chance(), chance(), chance()], lights = max(Self.hits + Self.reach * simd_distance(p, at) / far + 0.05, late) + 0.32 * r[3]
            all += [p.x * 10, p.y * 10, lights, r[0], r[1], r[2], r[3], 0].map(Float.init)
        }
        share(&all)
        return all
    }
    private static func point(_ along: Double, on e: Box) -> SIMD2<Double> {
        var u = along
        if u < 2 * e.z { return SIMD2(e.x - e.z + u, e.y + e.w) }
        u -= 2 * e.z
        if u < 2 * e.w { return SIMD2(e.x + e.z, e.y + e.w - u) }
        u -= 2 * e.w
        if u < 2 * e.z { return SIMD2(e.x + e.z - u, e.y - e.w) }
        return SIMD2(e.x - e.z, e.y - e.w + u - 2 * e.z)
    }
    /// Each plate gets as much dust as the others. What is too much for one goes over to the nearest that has room.
    private func share(_ all: inout [Float]) {
        let third = aspect / 3, n = Self.grains, room = (n + 6) / 7
        let middles: [(Double, Double)] = [(-third, -0.25), (third, -0.25), (0, 0), (-third, 0.25), (third, 0.25), (0, -1.0 / 3), (0, 1.0 / 3)]
        func own(_ x: Double, _ y: Double) -> Int {
            let column = min(2, max(0, Int(((x / aspect + 0.5) * 3).rounded(.down)))), rows = column == 1 ? 3 : 2, row = min(rows - 1, max(0, Int(((0.5 - y) * Double(rows)).rounded(.down))))
            return column == 0 ? (row == 1 ? 0 : 3) : column == 2 ? (row == 1 ? 1 : 4) : [6, 2, 5][row]
        }
        func place(_ i: Int) -> (Double, Double) { (Double(all[i * 8]) / 10, Double(all[i * 8 + 1]) / 10) }
        var has = [Int](repeating: 0, count: 7), rest: [Int] = []
        for i in 0..<n {
            let (x, y) = place(i), t = own(x, y)
            guard has[t] < room else { rest.append(i); continue }
            has[t] += 1
            all[i * 8 + 7] = Float(t)
        }
        for i in rest {
            let (x, y) = place(i)
            func far(_ t: Int) -> Double { let a = x - middles[t].0, b = y - middles[t].1; return a * a + b * b }
            guard let t = (0..<7).filter({ has[$0] < room }).min(by: { far($0) < far($1) }) else { return }
            has[t] += 1
            all[i * 8 + 7] = Float(t)
        }
    }
}
