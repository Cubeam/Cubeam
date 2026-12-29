import CubeamCore
import Foundation
import simd

/// What an opened piece has to show. It is a cube again, cut by the reasons why something could go, or on the disk by its folders.
struct InsideFacts: Equatable {
    enum Spot: Hashable { case part(Int), rest, ice, layer(Int) }
    struct Part: Equatable {
        var sign: CubeSign
        /// Nothing is left of it when this is 0. The piece keeps its place all the same.
        var gb: Float
        /// Something in it goes.
        var isTicked = false
    }
    struct Layer: Equatable {
        var id: Int
        /// Of the largest one, 0...1.
        var share: Float
        var isFree = false
        /// All that has no column of its own.
        var isRest = false
    }
    enum View: Equatable {
        /// In the middle of the window.
        case page
        /// Small beside a list: the whole of it, or only the piece the list is about.
        case all, one(Spot)
    }

    /// The piece it was.
    var from: CubePart
    /// The largest first. At most four, or the pieces would be too small to tell apart.
    var parts: [Part] = []
    /// What stays: a plain pillar at the back, without light.
    var hasRest = false
    /// In the freezer the pillar in front is of ice.
    var hasIce = false
    /// The columns of the disk: the largest first, and the rest last.
    var layers: [Layer] = []
    var isLocked = false
    /// There is nothing of its kind on this Mac: the piece itself, shut and without light.
    var isBare = false
    /// Nothing is left of any reason: the pieces close, and the corner that stood open is filled.
    var isWhole = false
    var view = View.page
    /// The folders from the disk down to the one that is open.
    var way: [Int] = []
    /// The column that is spoken of, while the others go pale.
    var picked: Int?
    var isAlone: Bool { if case .one = view { true } else { false } }

    /// Wider than on the cube of the Mac: here the light is what the page is about.
    static func height(_ gb: Float) -> Float { 1.6 * CubeFacts.height(gb) }
    /// Never so wide that a name would meet the words above or below in the smallest window.
    var opens: [Float] {
        let all = parts.map { Self.height($0.gb) }, s = InsideBody.sums(all), squeeze = min(1, (parts.count > 3 ? 0.95 : 0.57) / max(0.001, s.low + s.top))
        return all.map { $0 * squeeze }
    }
}

/// A cube of its own kind at one moment: an opened piece in the window.
struct CubeOpening {
    let stands: [InsideBody.Stand], place: InsideBody.Frame, out: Float
    var isLocked = false
    /// The middle of what is to be seen, and how far around it a shadow can fall.
    let middle: SIMD3<Float>
    var reach: Float = 2.3
    /// How far it has turned its top to the reader, to stand as columns.
    var columns: Float = 0
    var root: float4x4 { place.matrix }
}

extension InsideBody.Stand {
    typealias Solid = InsideBody.Solid
    /// Two halves with light between them. `all` is how much higher than 2 the whole cube is: the outline is the same on both sides, so a pillar takes
    /// the difference into its halves, and a quarter leaves it between the rows.
    static func halves(_ spot: InsideFacts.Spot?, seat: SIMD3<Float>, open: Float, all: Float, air: Float, lift: Float, isQuarter: Bool = false, isWhole: Bool = false,
                       act: Float, scale: Float = 1, sign: CubeSign?, isBright: Bool) -> Self {
        let h: Float = isQuarter ? 0.25 : isWhole ? 0.5 : (2 + all - open) / 4, w: Float = isWhole ? 1 : 0.5
        var at = isWhole ? .zero : SIMD3((seat.x - 0.5) * (air + lift), isQuarter ? (seat.y - 0.5) * air : 0, (seat.z - 0.5) * (air + lift))
        if isQuarter, seat.y > 0 { at.y += all - open }
        at.y -= all / 2
        let floor = isQuarter ? -0.5 : Float(-1), slit = floor + 2 * h
        return Self(spot: spot, seat: seat, low: Solid(at: at + [0, floor + h, 0], half: [w, h, w]), top: Solid(at: at + [0, slit + open + h, 0], half: [w, h, w]),
                    light: Solid(at: at + [0, slit, 0], half: [w * CubeBody.wide, open, w * CubeBody.wide]), act: act, scale: scale, isWhole: isWhole, isTall: !isQuarter, sign: sign, isBright: isBright)
    }
    /// One block as high as the whole cube.
    static func post(_ spot: InsideFacts.Spot?, seat: SIMD3<Float>, all: Float, air: Float, lift: Float = 0, scale: Float = 1) -> Self {
        Self(spot: spot, seat: seat, top: Solid(at: [(seat.x - 0.5) * (air + lift), 0, (seat.z - 0.5) * (air + lift)], half: [0.5, 1 + all / 2, 0.5]), scale: scale)
    }

    /// How far it reaches in the picture.
    func reach(in root: float4x4, _ camera: CubeCamera) -> CGRect {
        let a = least, b = most
        var r = CGRect.null
        for x in [a.x, b.x] { for y in [a.y, b.y] { for z in [a.z, b.z] {
            let w = root * SIMD4(x, y, z, 1)
            r = r.union(CGRect(origin: camera.point(of: [w.x, w.y, w.z]), size: .zero))
        } } }
        return r
    }
}
extension [InsideBody.Stand] {
    /// The nearest one on that line of sight.
    func spot(in root: float4x4, from eye: SIMD3<Float>, along ray: SIMD3<Float>) -> InsideFacts.Spot? {
        let back = root.inverse, o4 = back * SIMD4(eye, 1), d4 = back * SIMD4(ray, 0), o = SIMD3(o4.x, o4.y, o4.z), d = SIMD3(d4.x, d4.y, d4.z)
        var best: (InsideFacts.Spot, Float)?
        for s in self where s.scale > 0.5 {
            guard let spot = s.spot else { continue }
            let a = (s.least - o) / d, b = (s.most - o) / d, near = simd_min(a, b).max(), far = simd_max(a, b).min()
            if near <= far, far > 0, near < best?.1 ?? .infinity { best = (spot, near) }
        }
        return best?.0
    }
}

/// How an opened piece stands at this moment. Everything is in one frame of its own, in which the cube is 2 wide.
@MainActor final class InsideBody {
    typealias Spot = InsideFacts.Spot
    struct Solid { var at: SIMD3<Float>, half: SIMD3<Float>, radius = InsideBody.round }
    /// One piece: two halves with light between them, or one block.
    struct Stand {
        let spot: Spot?
        /// Which corner of the cube it is, for its polished inner faces.
        let seat: SIMD3<Float>
        var low: Solid? = nil
        var top: Solid
        var light: Solid? = nil
        var act: Float = 0, heat: Float = 0, scale: Float = 1
        /// Of a column: how far it gives way to the one that is spoken of, how far it is only a part of the whole, and how far that has the white of a disk nobody has read, 0...1.
        var pale: Float = 0, plain: Float = 0, veil: Float = 0
        /// Alone it is the whole cube, and all of its sides are outer ones.
        var isWhole = false, isLayer = false, isFree = false, isRest = false, isTall = true
        var sign: CubeSign? = nil, isBright = false

        var least: SIMD3<Float> { simd_min(top.at - top.half, low.map { $0.at - $0.half } ?? top.at - top.half) }
        var most: SIMD3<Float> { top.at + top.half }
        var middle: SIMD3<Float> { (least + most) / 2 }
    }
    struct Frame {
        var p = SIMD3<Float>(), q = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1), size: Float = 0.5
        var matrix: float4x4 {
            var m = float4x4(q)
            for i in 0..<3 { m[i] *= size }
            m.columns.3 = SIMD4(p, 1)
            return m
        }
        func mixed(_ other: Frame, _ t: Float) -> Frame { Frame(p: simd_mix(p, other.p, SIMD3(repeating: t)), q: simd_slerp(q, other.q, t), size: size + (other.size - size) * t) }
    }

    /// nil when the cube of the whole Mac is to be seen.
    var facts: InsideFacts? { didSet { if facts != oldValue { take(oldValue) } } }
    var hover: Spot?
    /// The column somebody presses right now. It gives way a little.
    var held: Spot?
    /// Of the window, because beside a list it stands at a fixed distance from the edge.
    var size = CGSize(width: 1200, height: 800)
    /// Still there while it goes home.
    private(set) var shown: InsideFacts?
    /// 0 when it is a piece among the others, 1 when it is open.
    private(set) var out: Float = 0
    private(set) var frame = Frame()
    private(set) var stands: [Stand] = []
    /// What the disk is made of.
    let columns = ColumnsBody()

    private var speed: Float = 0, since: Float = 0, opens: [Float] = [], acts: [Float] = [], near: [Spot: Float] = [:], shows: [Spot: Float] = [:], heal: Float = 0, plain: Float = 1
    /// How far the columns stand small beside a list.
    private var aside: Float = 0
    private var seat = Frame(), aim = Frame()

    nonisolated static let round: Float = 0.032
    static let air: Float = 1.13, raised: Float = 0.09

    /// Two sides, or three of them, or quarters: the largest is always the nearest to the eye.
    static func seats(_ n: Int) -> [SIMD3<Float>] {
        switch n {
        case ...1: [[1, 0, 1]]
        case 2: [[0, 0, 1], [1, 0, 0]]
        case 3: [[1, 0, 1], [0, 0, 1], [1, 0, 0]]
        default: [[0, 0, 1], [1, 0, 0], [0, 1, 1], [1, 1, 0]]
        }
    }
    /// How wide the lower and the upper row stand open.
    nonisolated static func sums(_ opens: [Float]) -> (low: Float, top: Float) {
        opens.count < 4 ? (opens.max() ?? 0, 0) : (max(opens[0], opens[1]), max(opens[2], opens[3]))
    }

    private func take(_ old: InsideFacts?) {
        guard let facts else { return }
        let isNew = shown == nil || shown?.from != facts.from || shown?.parts.count != facts.parts.count
        if isNew {
            opens = facts.parts.map { _ in 0 }
            acts = opens
            shows = [:]
            near = [:]
            heal = 0
            since = out > 0.9 ? 0.25 : 0
        }
        if shown?.from != facts.from { columns.clear(); aside = facts.view == .page ? 0 : 1 }
        columns.take(facts.layers, way: facts.way, isBare: shown?.layers.isEmpty == true && out > 0.5)
        if facts.hasIce, let was = shown, !was.hasIce, !isNew { shows[.ice] = 0 }
        shown = facts
        hover = nil
    }

    // MARK: Moving

    /// `home` is where the piece it was stands, and how the cube is turned.
    func step(_ dt: Float, home: Frame, snap: Bool = false) {
        guard let shown else { return }
        func ease(_ rate: Float) -> Float { snap ? 1 : 1 - exp(-dt * rate) }
        seat = home
        let want: Float = facts == nil ? 0 : 1
        speed += ((want - out) * 42 - 13 * speed) * dt
        out = snap ? want : min(1, max(0, out + speed * dt))
        if snap { speed = 0 }
        since = snap ? 9 : since + dt
        let isOpen = facts != nil && since > 0.3, goals = shown.opens
        for i in opens.indices {
            opens[i] += ((isOpen ? goals[i] : 0) - opens[i]) * ease(facts == nil ? 12 : 5)
            let p = shown.parts[i], lit: Float = p.gb <= 0 ? 0 : p.isTicked ? 1.3 : hover == .part(i) ? 1 : 0.6
            acts[i] += (lit - acts[i]) * ease(9)
        }
        for s in spots {
            near[s, default: 0] += ((hover == s ? 1 : 0) - near[s, default: 0]) * ease(9)
            let isSeen = if case .one(let one) = shown.view, facts != nil { one == s } else { true }
            shows[s, default: 1] += ((isSeen ? 1 : 0) - shows[s, default: 1]) * ease(8)
        }
        heal += ((shown.isWhole ? 1 : 0) - heal) * ease(4)
        // What has no name goes out of sight with the others when one stands alone.
        plain += ((facts?.isAlone == true ? 0 : 1) - plain) * ease(8)
        columns.step(dt, isOpen: isOpen && !shown.layers.isEmpty, isBare: facts != nil && shown.layers.isEmpty, hover: Self.layer(hover), held: Self.layer(held), picked: facts?.picked, snap: snap)
        let beside: Float = shown.view == .page ? 0 : 1
        aside = abs(beside - aside) < 0.0005 ? beside : aside + (beside - aside) * ease(6)
        stands = stand()
        aim = goal(shown, home.q)
        // The columns keep their own time.
        let k = out < 0.02 || !columns.isEmpty ? 1 : ease(6)
        frame.p += (aim.p - frame.p) * k
        frame.q = simd_slerp(frame.q, aim.q, k)
        frame.size += (aim.size - frame.size) * k
        if facts == nil, out < 0.01 { self.shown = nil; out = 0; speed = 0; stands = []; columns.clear() }
    }
    private static func layer(_ spot: Spot?) -> Int? { if case .layer(let id) = spot { id } else { nil } }

    /// Between its place on the cube and the place it is opened at.
    var place: Frame {
        seat.mixed(frame, out * out * (3 - 2 * out))
    }
    var root: float4x4 { place.matrix }
    /// For whoever draws it.
    var opening: CubeOpening? { shown.map { CubeOpening(stands: stands, place: place, out: out, isLocked: $0.isLocked, middle: middle, reach: 2.3 + 0.7 * columns.turned, columns: columns.turned) } }
    /// Of what is to be seen. The columns are lower than the cube they come from.
    var middle: SIMD3<Float> {
        let f = place
        return columns.isEmpty ? f.p : f.p + f.q.act([0, ColumnsBody.middle * columns.turned, 0]) * f.size
    }
    /// The names of the columns wait until they can stand on them.
    var canRead: Bool { facts != nil && (columns.isEmpty || columns.canRead) }
    /// How far the other pieces have given way.
    var away: Float { shown == nil ? 0 : min(1, out * 1.5) }

    var isResting: Bool {
        guard let shown else { return facts == nil }
        guard facts != nil, out > 0.999, abs(speed) < 0.002, since > 0.35, columns.isResting, columns.isEmpty || aside == (shown.view == .page ? 0 : 1) else { return false }
        guard simd_distance(frame.p, aim.p) < 0.001, abs(frame.size - aim.size) < 0.001, simd_length((frame.q.inverse * aim.q).imag) < 0.001 else { return false }
        guard abs(heal - (shown.isWhole ? 1 : 0)) < 0.001, abs(plain - (shown.isAlone ? 0 : 1)) < 0.01 else { return false }
        let goals = shown.opens
        return opens.indices.allSatisfy { i in
            let p = shown.parts[i], lit: Float = p.gb <= 0 ? 0 : p.isTicked ? 1.3 : hover == .part(i) ? 1 : 0.6
            return abs(opens[i] - goals[i]) < 0.0007 && abs(acts[i] - lit) < 0.01
        } && spots.allSatisfy { s in
            let isSeen = if case .one(let one) = shown.view { one == s } else { true }
            return abs(near[s, default: 0] - (hover == s ? 1 : 0)) < 0.01 && abs(shows[s, default: 1] - (isSeen ? 1 : 0)) < 0.01
        }
    }

    private var spots: [Spot] {
        guard let shown else { return [] }
        return shown.parts.indices.map(Spot.part) + (shown.hasRest && shown.parts.count > 1 ? [.rest] : []) + (shown.hasIce ? [.ice] : [])
    }

    // MARK: Standing

    private func stand() -> [Stand] {
        guard let shown else { return [] }
        if !columns.isEmpty { return columns.stands }
        let n = shown.parts.count, (low, top) = Self.sums(opens), all = low + top
        // Shut, the pieces touch.
        let air = Self.air + (1 - Self.air) * heal
        func scale(_ s: Spot) -> Float { shows[s, default: 1] }
        if shown.isBare { return [Stand.halves(nil, seat: [1, 0, 1], open: 0, all: 0, air: 1, lift: 0, isWhole: true, act: 0, sign: shown.from.sign, isBright: false)] }
        guard n > 0 || shown.hasIce else { return [Stand(spot: nil, seat: [1, 0, 1], top: Solid(at: .zero, half: [1, 1, 1], radius: 0.034), isWhole: true)] }
        var out = zip(Self.seats(n), shown.parts.indices).map { seat, i in
            let open = opens[i], isQuarter = n > 3, isWhole = n == 1 && !shown.hasIce, lift = near[.part(i), default: 0] * Self.raised
            return Stand.halves(.part(i), seat: seat, open: open, all: all, air: air, lift: lift, isQuarter: isQuarter, isWhole: isWhole, act: acts[i], scale: scale(.part(i)), sign: shown.parts[i].sign, isBright: shown.parts[i].gb > 0)
        }
        func post(_ seat: SIMD3<Float>, _ spot: Spot?, _ size: Float? = nil) {
            out.append(Stand.post(spot, seat: seat, all: all, air: air, lift: (spot.map { near[$0, default: 0] } ?? 0) * Self.raised, scale: (size ?? 1) * (spot.map(scale) ?? plain)))
        }
        // It is there too when nothing stays: a cube with a hole in it would look broken.
        if n > 1 || shown.hasIce { post([0, 0, 0], shown.hasRest ? .rest : nil) }
        if heal > 0.01, !shown.hasIce, n == 2 || n == 4 { post([1, 0, 1], nil, heal) }
        if shown.hasIce {
            post([1, 0, 1], .ice)
            // Beside the ice the sides are never missing either.
            if n == 0 { post([0, 0, 1], nil); post([1, 0, 0], nil) } else if n == 1 { out[0] = alone(all, air); post([1, 0, 0], nil) }
        }
        return out
    }
    /// One reason beside the ice stands at the left.
    private func alone(_ all: Float, _ air: Float) -> Stand {
        Stand.halves(.part(0), seat: [0, 0, 1], open: opens[0], all: all, air: Self.air, lift: near[.part(0), default: 0] * Self.raised, act: acts[0], scale: shows[.part(0), default: 1],
                     sign: shown?.parts[0].sign, isBright: (shown?.parts[0].gb ?? 0) > 0)
    }

    // MARK: Where it stands

    private func goal(_ f: InsideFacts, _ pose: simd_quatf) -> Frame {
        let camera = CubeCamera(size: size), spot = CGPoint(x: Self.side.x, y: size.height * Self.side.y)
        if !columns.isEmpty {
            // First as the cube of the home page stands, then so that its top can be read.
            let q = CubeCamera.turned(0, DiskColumns.angle)
            func read(_ at: SIMD3<Float>, _ q: simd_quatf, _ size: Float) -> Frame { Frame(p: at - q.act([0, ColumnsBody.middle, 0]) * size, q: q, size: size) }
            // Beside a list it stands far from the middle and would show its side, so there it turns to the eye.
            let there = camera.place(at: spot), toEye = simd_quatf(from: CubeCamera.sight, to: simd_normalize(camera.eye - there))
            let page = read(camera.place(at: CGPoint(x: size.width / 2, y: size.height / 2)), q, ColumnsBody.size), small = read(there, toEye * q, 78 * camera.step)
            return Frame(p: camera.up * -0.16, q: pose, size: 1).mixed(page.mixed(small, aside), columns.turned)
        }
        if facts != nil {
            if f.view == .all { return Frame(p: camera.place(at: spot), q: pose, size: 64 * camera.step) }
            if case .one(let one) = f.view, let s = stands.first(where: { $0.spot == one }) {
                let yaw: Float = one == .rest || s.seat.x == s.seat.z ? .pi / 4 : s.seat.x < s.seat.z ? -.pi / 4 : 3 * .pi / 4
                let q = CubeCamera.turned(yaw, 0.3), size = 150 * camera.step / (s.isWhole ? 2 : s.isTall ? 1.45 : 1)
                return Frame(p: camera.place(at: spot) - q.act(s.middle * size), q: q, size: size)
            }
        }
        if f.isBare { return Frame(p: camera.up * -0.1, q: pose, size: Self.bare / 2 * camera.step) }
        // A little lower than the middle, because the open corner in front lets it look higher than it is.
        let sink: Float = f.parts.count == 3 ? -0.06 : f.parts.count < 2 || f.hasIce || f.isWhole ? -0.16 : -0.32
        return Frame(p: camera.up * sink, q: pose, size: 1)
    }
    /// Beside a list: so far from the left edge, and at this part of the height.
    nonisolated static let side = CGPoint(x: 158, y: 0.53)

    /// How wide a piece with nothing in it is, in points: smaller than what is full.
    nonisolated static let bare: Float = 190

    /// The piece on that line of sight.
    func spot(from eye: SIMD3<Float>, along ray: SIMD3<Float>) -> Spot? {
        guard facts != nil, out > 0.6, columns.isEmpty || columns.canRead else { return nil }
        return stands.spot(in: root, from: eye, along: ray)
    }

    /// How far a piece reaches in the window.
    func reach(_ s: Stand, in camera: CubeCamera) -> CGRect { s.reach(in: root, camera) }

    /// Where a name stands, and from which side it comes to its piece.
    struct Label: Equatable {
        /// `upon` lies on the filled part of a pillar, `clear` on the empty part above it.
        enum Side { case left, right, above, below, upon, clear }
        let spot: Spot
        let at: CGPoint, side: Side
    }
    /// Every name of a cube that has come to rest. The left and the right are always the same, whatever stands open wider.
    static func labels(_ facts: InsideFacts, size: CGSize) -> [Label] {
        var facts = facts
        facts.view = .page
        let body = rest(facts, size: size), camera = CubeCamera(size: size), middle = size.width / 2
        var out: [Label] = []
        for s in body.stands {
            guard let spot = s.spot else { continue }
            let r = body.reach(s, in: camera)
            switch spot {
            case .rest: out.append(Label(spot: spot, at: CGPoint(x: middle, y: r.minY - 8), side: .above))
            case .ice: out.append(Label(spot: spot, at: CGPoint(x: middle, y: r.midY + 34), side: .upon))
            default:
                if s.isWhole || s.seat.x == s.seat.z { out.append(Label(spot: spot, at: CGPoint(x: middle, y: r.maxY + 14), side: .below)) } else {
                    let isLeft = s.seat.x < s.seat.z
                    out.append(Label(spot: spot, at: CGPoint(x: isLeft ? r.minX - 22 : r.maxX + 22, y: r.midY), side: isLeft ? .left : .right))
                }
            }
        }
        // Two in a row stand at one height, and as far from the middle as each other.
        let seats = seats(facts.parts.count)
        for (i, a) in out.enumerated() where a.side == .left {
            guard case .part(let m) = a.spot, let j = out.firstIndex(where: { if case .part(let n) = $0.spot { $0.side == .right && seats[n].y == seats[m].y } else { false } }) else { continue }
            let b = out[j], y = (a.at.y + b.at.y) / 2, away = max(middle - a.at.x, b.at.x - middle)
            out[i] = Label(spot: a.spot, at: CGPoint(x: middle - away, y: y), side: .left)
            out[j] = Label(spot: b.spot, at: CGPoint(x: middle + away, y: y), side: .right)
        }
        return out
    }

    /// As it stands once everything has come to rest.
    static func rest(_ facts: InsideFacts, size: CGSize) -> InsideBody {
        let body = InsideBody()
        body.size = size
        body.facts = facts
        // The second time the place is reckoned from pieces that stand already.
        for _ in 0..<2 { body.step(0, home: Frame(), snap: true) }
        return body
    }
}

extension CubeCamera {
    /// Towards the eye, and to the right of it.
    static let sight = simd_normalize(SIMD3<Float>(1, 0.8, 1)), side = simd_normalize(SIMD3<Float>(1, 0, -1))
    /// The way up in the window.
    var up: SIMD3<Float> { simd_cross(Self.sight, Self.side) }
    /// One point of the window, at the distance of the cube.
    var step: Float { simd_length(place(at: CGPoint(x: size.width / 2 + 1, y: size.height / 2)) - place(at: CGPoint(x: size.width / 2, y: size.height / 2))) }
    /// The place in the plane of the cube that is seen at a point of the window.
    func place(at p: CGPoint) -> SIMD3<Float> {
        let r = ray(at: p)
        return eye - r * (simd_dot(eye, Self.sight) / simd_dot(r, Self.sight))
    }
    /// Turned towards the eye: 0 shows the front face alone, and `pitch` lets one look down on it.
    static func turned(_ yaw: Float, _ pitch: Float) -> simd_quatf {
        let n = SIMD3<Float>(sin(yaw), 0, cos(yaw)), y = SIMD3<Float>(0, 1, 0), r = simd_cross(y, n), up = simd_cross(sight, side)
        let from = float3x3(r, y, n), to = float3x3(side, up, sight), tilt = float3x3(simd_quatf(angle: pitch, axis: [1, 0, 0]))
        return simd_quatf(to * tilt * from.transpose)
    }
}
