import CubeamCore
import Foundation
import simd

/// The disk on its own page. The cube turns its top to the reader and divides into columns, each as high as its thing is large, with the name on top.
/// It has a measure of its own: a column is 1 wide, the ground is at 0, and while all of them are one cube that is 3 high.
@MainActor final class ColumnsBody {
    typealias Layer = InsideFacts.Layer
    struct Shape {
        var x: Float, z: Float, wide: Float, deep: Float, high: Float
        /// Its share of another column, or of the whole cube.
        init(_ t: DiskColumns.Tile, of whole: Shape) {
            (x, z, wide, deep, high) = (whole.x + t.x / 3 * whole.wide, whole.z + t.z / 3 * whole.deep, t.wide / 3 * whole.wide, t.deep / 3 * whole.deep, whole.high)
        }
        init(x: Float, z: Float, wide: Float, deep: Float, high: Float) { (self.x, self.z, self.wide, self.deep, self.high) = (x, z, wide, deep, high) }
        static let cube = Shape(x: 0, z: 0, wide: 3, deep: 3, high: 3)
    }
    private struct Column {
        var layer: Layer
        var now: Shape
        /// Where it stands in the block, and its share of the shut cube.
        var seat: Shape, tile: Shape
        var gap: Float = 0, wait: Float = 0, heat: Float = 0, pale: Float = 0, dip: Float = 0
        /// 1 while it is only a part of a whole and has the blue of it.
        var plain: Float = 0
        /// Not to be seen before the columns that make it have met.
        var isLate = false
    }
    /// One of the folder that was left: it sinks away, or goes back into the column it came out of.
    private struct Leaving { var column: Column, goal: Shape, isBack: Bool, since: Float = 0 }

    /// Of a cube 2 wide, as `InsideBody` counts.
    static let unit: Float = 2 / 3
    /// How high the block looks at its page, and the point of it that stands in the middle of the window. In the frame of `InsideBody`.
    static let size: Float = 1.848, middle: Float = 0.53 * unit - 1

    private var columns: [Column] = [], leaving: [Leaving] = [], plan = DiskColumns(shares: []), way: [Int] = []
    /// 0 as the cube of the home page stands, 1 with its top to the reader.
    private(set) var turn: Float = 0
    /// How far it has the white of a disk nobody has read yet.
    private(set) var veil: Float = 0
    /// Of the light under it.
    private var lit: Float = 0
    private var since: Float = 9, isRising = false, moves = false

    var isEmpty: Bool { columns.isEmpty }
    /// Smooth at both ends.
    var turned: Float { turn * turn * (3 - 2 * turn) }
    /// Names can stand on it.
    var canRead: Bool { turn > 0.8 }
    var isResting: Bool { !moves && leaving.isEmpty }

    func clear() { (columns, leaving, way, turn, veil, lit, moves) = ([], [], [], 0, 0, 0, false) }

    // MARK: What stands there

    /// `way`: the folders from the disk down to the open one. `isBare`: the cube was there already, but nothing was known of it.
    func take(_ layers: [Layer], way: [Int], isBare: Bool) {
        guard !layers.isEmpty else { return }
        let was = self.way, before = plan, old = columns
        plan = DiskColumns(shares: layers.map(\.share), hasRest: layers.last?.isRest == true)
        self.way = way
        func seat(_ i: Int) -> Shape { Shape(x: plan.seats[i].x, z: plan.seats[i].z, wide: 1, deep: 1, high: plan.heights[i]) }
        func new(_ i: Int, _ now: Shape) -> Column { Column(layer: layers[i], now: now, seat: seat(i), tile: Shape(plan.tiles[i], of: .cube), wait: 0.02 * Float(i)) }
        /// The column of that thing, or the one of all that have none.
        func find(_ id: Int, _ all: [Layer]) -> Int? { all.firstIndex { $0.id == id } ?? all.firstIndex(where: \.isRest) }

        if was == way, Set(old.map(\.layer.id)) == Set(layers.map(\.id)) {
            // The same things, only their sizes are others.
            columns = layers.indices.map { i in
                var c = old.first { $0.layer.id == layers[i].id }!
                (c.layer, c.seat, c.tile) = (layers[i], seat(i), Shape(plan.tiles[i], of: .cube))
                return c
            }
            return
        }
        (since, isRising, leaving) = (0, false, [])
        if way.count > was.count, way.starts(with: was), !old.isEmpty, let into = find(way[was.count], old.map(\.layer)) {
            // The one that was pressed divides, and the others make room.
            let whole = old[into].now
            columns = layers.indices.map { new($0, Shape(plan.tiles[$0], of: whole)) }
            for i in columns.indices { columns[i].plain = 1 }
            leaving = old.indices.filter { $0 != into }.map { i in
                let s = old[i].seat
                return Leaving(column: old[i], goal: Shape(x: s.x, z: s.z, wide: 0.02, deep: 0.02, high: 0.02), isBack: false)
            }
        } else if was.count > way.count, was.starts(with: way), !old.isEmpty, let back = find(was[way.count], layers) {
            // They go back into the column they came out of, and the others rise around it again.
            isRising = true
            lit = 0
            columns = layers.indices.map { i in
                let s = seat(i)
                var c = new(i, i == back ? s : Shape(x: s.x, z: s.z, wide: 0.3, deep: 0.3, high: 0.02))
                (c.gap, c.isLate, c.plain) = (DiskColumns.gap, i == back, i == back ? 1 : 0)
                return c
            }
            leaving = old.indices.map { Leaving(column: old[$0], goal: Shape(before.tiles[$0], of: seat(back)), isBack: true) }
        } else {
            columns = layers.indices.map { new($0, Shape(plan.tiles[$0], of: .cube)) }
            for i in columns.indices { columns[i].plain = 1 }
            veil = isBare ? 1 : 0
        }
    }

    // MARK: Moving

    /// `isOpen`: it may turn and divide. Otherwise it closes to the cube it was, and `isBare` tells that nobody knows what is in it any more.
    func step(_ dt: Float, isOpen: Bool, isBare: Bool, hover: Int?, held: Int?, picked: Int?, snap: Bool) {
        guard !columns.isEmpty else { return }
        moves = false
        func ease(_ v: inout Float, _ to: Float, _ rate: Float) {
            guard v != to else { return }
            guard abs(to - v) > 0.0005 else { v = to; return }
            v += (to - v) * (snap ? 1 : 1 - exp(-dt * rate))
            moves = true
        }
        func ease(_ v: inout Shape, _ to: Shape, _ rate: Float, high: Float) {
            ease(&v.x, to.x, rate); ease(&v.z, to.z, rate); ease(&v.wide, to.wide, rate); ease(&v.deep, to.deep, rate); ease(&v.high, to.high, high)
        }
        since = snap ? 9 : since + dt
        let before = turn
        turn = snap ? (isOpen ? 1 : 0) : isOpen ? min(1, turn + dt / 0.75) : max(0, turn - dt / 0.5)
        if turn != before { moves = true }
        ease(&veil, isBare ? 1 : 0, 6)
        // One cube while it turns: it divides once its top can be seen.
        let isWhole = !isOpen || turn < 0.45
        for i in columns.indices {
            var c = columns[i]
            if c.wait > 0 {
                if snap { c.wait = 0 } else { if !isWhole { c.wait -= dt }; moves = true }
            }
            if isWhole { ease(&c.now, c.tile, 12, high: 12) } else { ease(&c.now, c.seat, 8.5, high: c.wait > 0 ? 0 : 7) }
            ease(&c.gap, isWhole ? 0 : DiskColumns.gap, isWhole ? 12 : 8)
            ease(&c.plain, isWhole ? 1 : 0, isWhole ? 12 : 5)
            let id = c.layer.id
            ease(&c.pale, picked != nil && picked != id ? 1 : 0, 9)
            ease(&c.heat, picked == id ? 1 : hover == id && !c.layer.isFree ? 0.75 : 0, 13)
            ease(&c.dip, held == id && !c.layer.isFree ? 1 : 0, 26)
            columns[i] = c
        }
        for i in leaving.indices {
            var l = leaving[i]
            l.since += dt
            ease(&l.column.now, l.goal, 11, high: l.isBack ? 11 : 16)
            ease(&l.column.gap, l.isBack ? 0 : DiskColumns.gap, 12)
            ease(&l.column.plain, l.isBack ? 1 : 0, 9)
            ease(&l.column.pale, 0, 9)
            ease(&l.column.heat, 0, 13)
            leaving[i] = l
        }
        leaving.removeAll { snap || $0.since > ($0.isBack ? 0.32 : 0.34) }
        // The light lies under the columns, and there is none under a cube that is shut.
        ease(&lit, isWhole || isRising && since < 0.4 ? 0 : 1, 7)
        // Shut and white it is the same as the cube that stands there while the disk is read.
        if isBare, turn == 0, !moves { clear() }
    }

    // MARK: Standing

    var stands: [InsideBody.Stand] {
        columns.filter { !$0.isLate || since > 0.3 }.map { stand($0, isHere: true) }
            + leaving.filter { $0.isBack || $0.column.now.wide > 0.2 }.map { stand($0.column, isHere: false) }
    }
    private func stand(_ c: Column, isHere: Bool) -> InsideBody.Stand {
        let u = Self.unit, s = c.now, high = max(0.02, s.high - 0.07 * c.dip), half = SIMD3(max(0.005, (s.wide - c.gap) / 2), high / 2, max(0.005, (s.deep - c.gap) / 2)) * u, foot = SIMD3(s.x * u, -1, s.z * u)
        // A thin light under each one, so that never a plate shows where no column stands. A light is told by its foot and its height, and none of it reaches up beside the round corners.
        let deep = 0.045 * lit, light = InsideBody.Solid(at: foot - [0, deep, 0], half: [max(0.002, half.x - 0.016), deep, max(0.002, half.z - 0.012)])
        return InsideBody.Stand(spot: isHere ? .layer(c.layer.id) : nil, seat: [1, 0, 1], top: .init(at: foot + [0, half.y, 0], half: half, radius: min(InsideBody.round, half.min() / 1.1)),
                                light: isHere && lit > 0.07 ? light : nil, act: 1.1 * lit, heat: c.heat, pale: c.pale, plain: c.plain, veil: veil, isWhole: true, isLayer: true, isFree: c.layer.isFree, isRest: c.layer.isRest)
    }

    /// Where the names stand once the block has come to rest: in the middle of each top, and how wide that is there. In the order of the layers.
    struct Top: Equatable { let id: Int, at: CGPoint, width: CGFloat }
    static func tops(_ facts: InsideFacts, size: CGSize) -> [Top] {
        var facts = facts
        (facts.view, facts.picked) = (.page, nil)
        let body = InsideBody.rest(facts, size: size), camera = CubeCamera(size: size), root = body.root
        return body.stands.compactMap { s in
            guard case .layer(let id) = s.spot else { return nil }
            func seen(_ x: Float) -> CGPoint {
                let w = root * SIMD4(s.top.at + [x * s.top.half.x, s.top.half.y, 0], 1)
                return camera.point(of: [w.x, w.y, w.z])
            }
            return Top(id: id, at: seen(0), width: seen(1).x - seen(-1).x)
        }
    }
}
