import Foundation
import simd

/// One layer of the cube turned by a quarter: about which axis, which of its two layers, and which way round.
public struct LayerTurn: Hashable, Sendable {
    public var axis: Int, side: Int, way: Int
    public init(_ axis: Int, _ side: Int, _ way: Int) { (self.axis, self.side, self.way) = (axis, side, way) }
    var back: LayerTurn { .init(axis, side, -way) }

    /// The layer under the hand and the way it is pushed, as with a cube that is held. `face` is the axis the touched face looks along and `out` to which side of it,
    /// `seat` the corner of the cube that was touched, 0 or 1 along each axis, and `push` the way of the hand in the cube's own frame.
    public static func under(face: Int, out: Float, seat: SIMD3<Float>, push: SIMD3<Float>) -> LayerTurn {
        let others = [0, 1, 2].filter { $0 != face }, along = abs(push[others[1]]) > abs(push[others[0]]) ? others[1] : others[0], axis = 3 - face - along
        var n = SIMD3<Float>(), d = SIMD3<Float>()
        n[face] = out
        d[along] = push[along] < 0 ? -1 : 1
        return .init(axis, seat[axis] > 0.5 ? 1 : -1, simd_cross(n, d)[axis] < 0 ? -1 : 1)
    }
}

/// How the cube moves under a hand. It gives way a little and swings back. Thrown hard it turns once as a whole, and its layers turn with it.
///
/// The eight pieces are the corners of a cube of two by two by two, so whole layers can turn and every piece lands on a seat.
/// A walk is five turns away from home and five other turns back: nothing is played backwards, and the last turn ends in the very cube it began with.
public struct CubeTurn: Sendable {
    /// The layer that is on its way: by what angle, and how far the two layers stand apart, 0...1.
    public struct Now: Equatable, Sendable { public var axis: Int, side: Int, angle: Float, open: Float }

    private struct Run: Sendable {
        var walk: [LayerTurn], n = 0, u: Float = 0, t: Float = 0, from: Float, to: Float, at: Float, tilt: Float, wait = CubeTurn.wait
        /// How long all of it still takes, once somebody has something else to do.
        var short: Float?
    }

    /// How far it is turned from where it stands, about the upright axis and about the one across the window.
    public private(set) var yaw: Float = 0, pitch: Float = 0
    public private(set) var now: Now?
    /// How each piece is turned, for the eight seats in the order of `seat(_:)`.
    private var turns = [simd_quatf](repeating: .still, count: 8)
    private var speed = SIMD2<Float>(), held: SIMD2<Float>?, run: Run?, hasLanded = false

    /// Between the layers while one of them turns, where a piece is 1 high.
    public static let slit: Float = 0.085
    private static let pace: [Float] = [0.26, 0.25, 0.24, 0.24, 0.25, 0.27, 0.29, 0.32, 0.36, 0.44], wait: Float = 0.24, quick: Float = 0.055
    private static let whole = wait + pace.reduce(0, +) + 0.12

    public init() {}

    public var isRunning: Bool { run != nil }
    public var isHeld: Bool { held != nil }
    /// Away from its place in any way.
    public var isBusy: Bool { run != nil || held != nil || yaw != 0 || pitch != 0 }
    /// Too far away for the names beside it.
    public var isAway: Bool { run != nil || abs(yaw) + abs(pitch) > 0.1 }

    /// The hand has pulled it so many points to the right and down. The further, the less it gives way.
    public mutating func pull(_ by: SIMD2<Float>) {
        guard run == nil else { return }
        held = [0.75 * tanh(by.x / 260), 0.34 * tanh(by.y / 260)]
    }
    public mutating func drop() { held = nil }

    /// Thrown. `first` is the layer under the hand, `way` where the whole cube turns, 1 to the right. `walk` is for tests.
    public mutating func start(_ first: LayerTurn, way: Float, walk: [LayerTurn]? = nil) {
        guard run == nil, let walk = walk ?? Self.walks(from: first).randomElement() else { return }
        held = nil
        speed = .zero
        run = Run(walk: walk, from: yaw, to: 2 * .pi * way, at: yaw, tilt: pitch)
    }

    /// Somebody has something else to do: the shortest way home, in a third of a second.
    public mutating func hurry() {
        held = nil
        guard var r = run, r.short == nil else { return }
        if r.n < 5 {
            var left = r.walk[..<r.n].reversed().map(\.back)
            if r.u > 0 {
                left.insert(r.walk[r.n].back, at: 0)
                r.u = 1 - r.u
                commit(r.walk[r.n])
            }
            r.walk = left
        } else { r.walk = Array(r.walk[r.n...]) }
        r.short = max(0.24, Float(r.walk.count) * Self.quick + 0.04)
        (r.n, r.t, r.wait) = (0, 0, 0)
        (r.from, r.to, r.tilt) = (r.at, 2 * .pi * (r.at / (2 * .pi)).rounded(), pitch)
        run = r
    }

    /// Exactly as it stood before, not nearly.
    public mutating func home() { self = CubeTurn(landed: hasLanded) }
    private init(landed: Bool) { hasLanded = landed }

    /// Once after the last layer has come to rest.
    public mutating func takeLanding() -> Bool { defer { hasLanded = false }; return hasLanded }

    public mutating func step(_ dt: Float) {
        now = nil
        guard var r = run else { return swing(dt) }
        r.t += dt
        let u = min(1, r.t / (r.short ?? Self.whole)), e = 1 - pow(1 - u, r.short == nil ? 2.6 : 2)
        r.at = r.from + (r.to - r.from) * e
        yaw = r.at
        pitch = r.tilt * (r.short == nil ? exp(-r.t * 6) : 1 - e)
        defer { if run != nil { run = r } }
        if r.wait > 0 { r.wait -= dt; return }
        if r.n < r.walk.count {
            r.u += dt / (r.short == nil ? Self.pace[r.n] : Self.quick)
            while r.u >= 1, r.n < r.walk.count {
                commit(r.walk[r.n])
                r.n += 1
                r.u = r.n < r.walk.count ? r.u - 1 : 0
                if r.n == r.walk.count { hasLanded = true }
            }
        }
        if r.n < r.walk.count {
            let m = r.walk[r.n], e = soft(r.u)
            now = Now(axis: m.axis, side: m.side, angle: Float(m.way) * .pi / 2 * e, open: sin(.pi * e))
        } else if u >= 1 { home() }
    }

    private mutating func swing(_ dt: Float) {
        let to = held ?? .zero, k: Float = held == nil ? 120 : 900, c: Float = held == nil ? 17 : 60
        if held == nil, abs(yaw) + abs(pitch) + abs(speed.x) + abs(speed.y) < 0.0015 { (yaw, pitch, speed) = (0, 0, .zero); return }
        for _ in 0..<2 {
            let h = dt / 2
            speed += ((to - SIMD2(yaw, pitch)) * k - speed * c) * h
            yaw += speed.x * h
            pitch += speed.y * h
        }
    }

    // MARK: The pieces

    private static func number(_ seat: SIMD3<Float>) -> Int { (seat.x > 0.5 ? 1 : 0) + (seat.y > 0.5 ? 2 : 0) + (seat.z > 0.5 ? 4 : 0) }
    /// The eight corners of the cube, 0 or 1 along each axis.
    public static func seat(_ i: Int) -> SIMD3<Float> { [Float(i & 1), Float(i >> 1 & 1), Float(i >> 2 & 1)] }

    /// How the piece from this seat is turned by all the layers that have come to rest. Always by whole quarters.
    public func turn(of seat: SIMD3<Float>) -> simd_quatf { turns[Self.number(seat)] }
    /// On which side of the cut it lies now, while a layer turns.
    public func side(of seat: SIMD3<Float>, along axis: Int) -> Int { turn(of: seat).act(seat - 0.5)[axis] > 0 ? 1 : -1 }

    private mutating func commit(_ m: LayerTurn) {
        let q = simd_quatf(angle: Float(m.way) * .pi / 2, axis: Self.axis(m.axis))
        for i in turns.indices where side(of: Self.seat(i), along: m.axis) == m.side { turns[i] = q * turns[i] }
    }
    public static func axis(_ i: Int) -> SIMD3<Float> { var a = SIMD3<Float>(); a[i] = 1; return a }

    // MARK: Walks

    /// Five that are good to look at. Each is seen from 48 sides, in a mirror too, so that it can begin with any layer.
    private static let ways: [[LayerTurn]] = [
        [(1, 1, 1), (2, -1, -1), (0, -1, -1), (2, -1, -1), (1, -1, -1), (0, 1, -1), (2, -1, 1), (0, 1, -1), (1, -1, 1), (0, -1, 1)],
        [(1, 1, 1), (0, -1, -1), (1, -1, -1), (2, -1, -1), (1, -1, -1), (0, -1, 1), (2, -1, 1), (1, 1, -1), (2, -1, 1), (0, 1, -1)],
        [(1, 1, 1), (0, 1, 1), (2, 1, 1), (0, 1, 1), (1, -1, -1), (0, 1, -1), (2, 1, -1), (0, 1, -1), (1, 1, -1), (0, -1, 1)],
        [(1, 1, 1), (2, 1, 1), (1, 1, 1), (0, 1, 1), (1, -1, -1), (0, -1, 1), (2, 1, -1), (1, -1, 1), (2, 1, -1), (0, 1, -1)],
        [(1, 1, 1), (2, 1, 1), (1, -1, -1), (2, 1, 1), (1, 1, 1), (0, 1, -1), (1, 1, -1), (2, 1, -1), (1, 1, -1), (0, -1, 1)],
    ].map { $0.map { LayerTurn($0.0, $0.1, $0.2) } }

    /// All walks that begin with this layer.
    public static func walks(from first: LayerTurn) -> [[LayerTurn]] {
        let orders: [(axes: [Int], isEven: Bool)] = [([0, 1, 2], true), ([0, 2, 1], false), ([1, 0, 2], false), ([1, 2, 0], true), ([2, 0, 1], true), ([2, 1, 0], false)]
        return ways.flatMap { walk in
            orders.flatMap { order in
                (0..<8).compactMap { m -> [LayerTurn]? in
                    let flips = (0..<3).map { m >> $0 & 1 == 1 ? -1 : 1 }, mirror = flips.reduce(order.isEven ? 1 : -1, *)
                    let seen = walk.map { LayerTurn(order.axes[$0.axis], $0.side * flips[$0.axis], $0.way * flips[$0.axis] * mirror) }
                    return seen[0] == first ? seen : nil
                }
            }
        }
    }

    private func soft(_ u: Float) -> Float { u <= 0 ? 0 : u >= 1 ? 1 : u * u * u * (u * (u * 6 - 15) + 10) }
}

private extension simd_quatf { static let still = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1) }

/// Where a hand has been while it held the cube: how fast it was at the moment it let go. Points of the window, seconds of the events themselves.
public struct HandTrail: Sendable {
    /// Both are needed for a throw: points a second at the end, and points altogether.
    public static let fling: Float = 900, reach: Float = 70
    /// Up to here it is a press.
    public static let slip: Float = 5
    private static let look = 0.07

    private let from: SIMD2<Float>
    private var marks: [(time: Double, at: SIMD2<Float>)]

    public init(at p: SIMD2<Float>, time: Double) { from = p; marks = [(time, p)] }

    public mutating func add(_ p: SIMD2<Float>, time: Double) {
        marks.append((time, p))
        while marks.count > 2, marks[1].time < time - 0.3 { marks.removeFirst() }
    }
    /// So far from where it began.
    public var way: SIMD2<Float> { marks[marks.count - 1].at - from }

    /// Over the last moments before the last mark.
    public var end: (speed: Float, way: SIMD2<Float>) {
        let last = marks[marks.count - 1]
        var i = marks.firstIndex { last.time - $0.time <= Self.look } ?? 0
        // Too short a moment tells nothing, so one mark more is taken.
        if last.time - marks[i].time < 0.024 { i = max(0, i - 1) }
        let way = last.at - marks[i].at
        return (simd_length(way) / Float(max(0.016, last.time - marks[i].time)), way)
    }
    public var isThrow: Bool { end.speed >= Self.fling && simd_length(way) >= Self.reach }
}
