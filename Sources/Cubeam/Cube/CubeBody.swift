import CubeamCore
import Foundation
import simd

/// The Mac as one cube in seven pieces, one for each section, and a plain eighth at the back that is never seen whole.
/// A piece is two heavy halves; what does not belong there shines out of the slit it keeps open.
enum CubePart: Int, CaseIterable {
    case back, ice, disk, apps, junk, agents, large, developer

    /// Those with a slit.
    static let mouths: [CubePart] = [.junk, .large, .agents, .developer]
    var isMouth: Bool { Self.mouths.contains(self) }

    /// Which corner of the cube: right and left of the front edge, below and above.
    var seat: SIMD3<Float> {
        switch self {
        case .back: [0, 0, 0]
        case .ice: [0, 1, 0]
        case .disk: [1, 1, 1]
        case .apps: [1, 0, 1]
        case .junk: [0, 1, 1]
        case .agents: [1, 1, 0]
        case .large: [0, 0, 1]
        case .developer: [1, 0, 0]
        }
    }
    /// Whose turn it is to come home, from the ground up.
    var turn: Float {
        switch self { case .developer: 1; case .apps: 2; case .junk: 3; case .agents: 4; case .ice: 5; default: 0 }
    }
    /// The sign cut into its outer faces.
    var sign: CubeSign? {
        switch self { case .junk: .crossed; case .agents: .spark; case .large: .large; case .developer: .code; case .ice: .flake; default: nil }
    }
}

/// What the cube has to show. The figures of the Mac go in here and nothing else does.
struct CubeFacts: Equatable {
    /// One strip of light: gigabytes, and how long nobody needed them, 0 for today and 1 for a year and more.
    struct Strip: Equatable { var gb: Float, age: Float = 0 }
    /// An app on the cube. `path` is where it lies: its picture and its name are found by that.
    struct Tile: Equatable { var path: String, isTicked = false }

    /// The largest first.
    var strips: [CubePart: [Strip]] = [:]
    /// Lit though nothing in them is ticked: signs say where something is, light says what goes.
    var holding: Set<CubePart> = []
    /// How much of the large files is ticked, 0...1.
    var ticked: Float = 0
    /// By their seats, see `AppWall`. Those without one stay plain.
    var apps: [Int: Tile] = [:]
    /// Of the disk, 0...1.
    var full: Float = 0
    /// Gigabytes still taking room: ticked, on their way out or in the Trash.
    var waiting: Float = 0
    /// Read at least once. Before that the pieces stand a little apart, and nothing shines.
    var isChecked = false
    /// The room is free again: the cube heals and turns once.
    var isFree = false
    /// Being looked through now, one after another.
    var looking: [CubePart] = []
    /// Sections this Mac does not show. Their pieces are there, without a sign.
    var hidden: Set<CubePart> = []
    /// Where it stands in the window.
    enum Stand {
        case middle
        /// In the right half, beside words such as the greeting.
        case aside
        /// Small at the left edge, beside a list.
        case beside
    }
    var stand = Stand.middle
    /// Beside a list the only piece to be seen is the one the list is about.
    var lone: CubePart?
    /// Out of sight, because something else is shown in its room.
    var isGone = false

    /// For somebody who has not looked for anything yet: how it is going to look, without a single figure.
    static let greeting = CubeFacts(strips: [.junk: [.init(gb: 6), .init(gb: 2.4, age: 0.3)], .agents: [.init(gb: 4), .init(gb: 1.4, age: 0.5)], .large: [.init(gb: 12)], .developer: [.init(gb: 5, age: 0.2)]],
                                    holding: [.junk, .agents, .large, .developer], full: 0.62, isChecked: true, stand: .aside)

    func sum(_ p: CubePart) -> Float { (strips[p] ?? []).reduce(0) { $0 + $1.gb } }

    /// How high a gap so many gigabytes keep open, where a piece is 1 high.
    static func height(_ gb: Float) -> Float { gb > 0 ? 0.055 * pow(gb, 0.42) : 0 }
    /// A disk full of films must not push the cube out of its window: beyond this all gaps give way alike.
    var squeeze: Float {
        let h = { Self.height(self.sum($0)) }
        return min(1, 0.72 / max(0.001, max(h(.large), h(.developer)) + max(h(.junk), h(.agents))))
    }
}

/// How the cube stands at this moment, and how it moves.
@MainActor final class CubeBody {
    struct Piece {
        /// From the middle of the cube.
        var gap: Float = 0.035
        var speed: Float = 0
        var rest: Float = 0
        var isShut = false
        /// Between its halves.
        var open: Float = 0
        var openSpeed: Float = 0
        /// Towards whoever points at it.
        var lift: Float = 0
        var glow: Float = 0
        var sign: Float = 0
        var at = SIMD3<Float>()
        /// How far it has shrunk out of sight for the one that stands alone, and how far it stands there alone itself, 0...1.
        var away: Float = 0, own: Float = 0
    }

    /// One tile: how much of its picture is there, how far it is ticked, how far it has come out of the cube and how fast it does, and how much of the light within it brings along.
    struct Tile { var there: Float = 0, tick: Float = 0, lift: Float = 0, speed: Float = 0, light: Float = 0 }

    var facts = CubeFacts()
    var hover: CubePart?
    /// The tile that is pointed at.
    var pointed: Int?
    /// Where the pointer is, -1...1 across the window and down it.
    var pointer = SIMD2<Float>()
    /// Whoever asked macOS for less motion gets a still picture of every state.
    var isStill = false
    /// Breathing costs a little, so it goes to sleep when nobody has touched anything for a while.
    var isAsleep = false

    private(set) var pieces = [Piece](repeating: Piece(), count: CubePart.allCases.count)
    /// The tiles of the apps, and those of them whose pictures are ready.
    private(set) var tiles = [Tile](repeating: Tile(), count: AppWall.room)
    var painted: Set<Int> = []
    private(set) var breath: Float = 0
    private(set) var spring: Float = 0
    /// How high the disk stands on what still takes room.
    private(set) var wait: Float = 0
    private(set) var turning: Float = 0
    private(set) var full: Float = 0
    private(set) var sink: Float = 0
    /// The page of a new version, while it is open.
    var news: CubeNews?
    /// How far the cube has gone over to telling the news, 0...1, what it does there, and where.
    private(set) var telling: Float = 0
    private(set) var tale = NewsPose()
    private(set) var room: CubeCamera.Room?
    private var isTelling = false
    /// How far it has gone aside, how far beside a list, and how far out of sight, 0...1.
    private(set) var aside: Float = 0, beside: Float = 0, gone: Float = 0
    /// How much larger it is there, because it is one piece and not the whole cube, 0...1.
    private(set) var lone: Float = 0
    /// What the hand of somebody does with it.
    var turn = CubeTurn()
    /// The light that stands behind it for a while.
    var dawn = CubeDawn()
    /// While its layers turn or the light stands behind it, it is shut: nothing stands between the pieces.
    private var isShut: Bool { turn.isRunning || dawn.isShut }
    /// Whether light comes out where a layer turns. Only where something has been found: a clean cube shows bare metal.
    private(set) var shines = false
    /// How much of that light lies on the faces that look inwards.
    private(set) var shine: Float = 0
    /// How far it holds its breath for that.
    private var calm: Float = 0
    /// Whether a tile still moves.
    private var isWallBusy = false
    private var lean = SIMD2<Float>(), phase: Float = 0, depth: Float = 0, speed: Float = 0, fall: Float = 0, isUp = false, clock: Float = 0

    /// Width and depth of the light in a slit.
    nonisolated static let wide: Float = 0.88
    private static let raised: Float = 0.09

    subscript(p: CubePart) -> Piece {
        get { pieces[p.rawValue] }
        set { pieces[p.rawValue] = newValue }
    }

    private func height(_ p: CubePart) -> Float { CubeFacts.height(facts.sum(p)) * facts.squeeze }
    private var rise: Float { min(0.34, CubeFacts.height(facts.waiting)) }
    /// The piece that leans out: the one pointed at, or while the Mac is being read each in its turn.
    private var forward: CubePart? {
        if turn.isBusy || dawn.isRunning { return nil }
        if let hover { return hover }
        return facts.looking.isEmpty ? nil : facts.looking[Int(clock / 1.1) % facts.looking.count]
    }

    /// Nothing but the breath is left to move.
    var isResting: Bool {
        guard facts.looking.isEmpty, turning == 0, !turn.isBusy, !dawn.isBusy, calm == 0, shine == 0, abs(speed) < 0.002, abs(spring) < 0.0005, simd_distance(lean, isStill ? .zero : pointer) < 0.002, abs(wait - rise) < 0.001, abs(full - facts.full) < 0.001, abs(aside - (facts.stand == .aside ? 1 : 0)) < 0.001, abs(beside - (facts.stand == .beside ? 1 : 0)) < 0.001, abs(lone - (facts.lone == nil ? 0 : 1)) < 0.001, gone == (facts.isGone ? 1 : 0), telling == (news == nil ? 0 : 1), !isTelling, !isWallBusy else { return false }
        return CubePart.allCases.allSatisfy { p in
            let g = self[p]
            return g.away == (isAway(p) ? 1 : 0) && abs(g.own - (facts.lone == p ? 1 : 0)) < 0.001 && abs(g.lift - (forward == p ? Self.raised : 0)) < 0.001 && (spread > 0 ? abs(g.gap - spread) < 0.0005 : g.isShut)
                && (!p.isMouth || abs(g.open - height(p)) < 0.001 && abs(g.sign - (isLit(p) ? 1 : 0)) < 0.01)
        }
    }
    /// Fast asleep: the next picture would be the same as this one.
    var isStanding: Bool { isResting && (isStill || depth < 0.004) }

    private func isAway(_ p: CubePart) -> Bool { facts.lone.map { $0 != p } ?? false }
    private func isLit(_ p: CubePart) -> Bool { facts.holding.contains(p) }
    private var spread: Float { CubePart.mouths.contains { facts.sum($0) > 0 } ? 0.13 : facts.isChecked ? 0 : 0.035 }

    /// `snap` goes straight to where everything ends.
    func step(_ dt: Float, snap: Bool = false) {
        func ease(_ rate: Float) -> Float { snap ? 1 : 1 - exp(-dt * rate) }
        clock = facts.looking.isEmpty ? 0 : clock + dt
        phase += dt * 6.283 * 0.12
        if phase > 6.283 { phase -= 6.283 }
        // A joke is told by a cube that holds its breath.
        depth += ((isAsleep || isStill || news != nil ? 0 : 1) - depth) * ease(news == nil ? 0.9 : 6)
        breath = isStill ? 0 : sin(phase) * depth
        hand(dt, snap, ease)
        lean += ((isStill ? .zero : pointer) - lean) * ease(4)

        let spread = spread
        for p in CubePart.allCases {
            if p.isMouth { jaw(p, isShut ? 0 : height(p), dt, snap) }
            move(p, spread, dt, snap)
            self[p].lift += ((forward == p && turning == 0 ? Self.raised : 0) - self[p].lift) * ease(9)
            // The others are out of the way before the list comes, and take their time on the way back.
            let isAway = isAway(p)
            self[p].away += ((isAway ? 1 : 0) - self[p].away) * ease(isAway ? 26 : 7)
            if abs(self[p].away - (isAway ? 1 : 0)) < 0.004 { self[p].away = isAway ? 1 : 0 }
            self[p].own += ((facts.lone == p ? 1 : 0) - self[p].own) * ease(6)
        }
        wall(dt, snap, ease)
        hold(dt, snap)
        speed += (-150 * spring - 11 * speed) * dt
        spring += speed * dt
        if snap { speed = 0; spring = 0 }
        turning = facts.isFree && !snap ? max(0, turning - dt) : 0
        full += (facts.full - full) * ease(4)
        aside += ((facts.stand == .aside ? 1 : 0) - aside) * ease(5)
        beside += ((facts.stand == .beside ? 1 : 0) - beside) * ease(6)
        lone += ((facts.lone == nil ? 0 : 1) - lone) * ease(6)
        tell(dt, snap, ease)
        gone = snap ? (facts.isGone ? 1 : 0) : min(1, max(0, gone + (facts.isGone ? 1 : -1) * dt / 0.3))
        stand(ease)
    }

    /// How far the tile that is pointed at comes out of the cube, and a ticked one by itself. Any further, and it would hide the picture next to it.
    private static let out: Float = 0.08, ticked: Float = 0.05
    /// The app that is pointed at comes out of the cube, pushed softly as if by a spring behind it, and goes back into it the same way.
    private func wall(_ dt: Float, _ snap: Bool, _ ease: (Float) -> Float) {
        isWallBusy = false
        func go(_ x: inout Float, _ goal: Float, _ rate: Float) {
            x += (goal - x) * ease(rate)
            if abs(goal - x) < 0.004 { x = goal } else { isWallBusy = true }
        }
        for i in tiles.indices {
            let app = facts.apps[i], isHot = hover == .apps && app != nil && pointed == i, isTicked = app?.isTicked == true, goal = isHot ? Self.out + (isTicked ? 0.015 : 0) : isTicked ? Self.ticked : 0
            go(&tiles[i].there, app != nil && painted.contains(i) ? 1 : 0, 9)
            go(&tiles[i].tick, isTicked ? 1 : 0, 13)
            go(&tiles[i].light, goal > 0 ? 1 : 0, isHot ? 16 : 7)
            // In small steps: when the Mac is busy and a picture comes late, a spring this stiff would throw the tile out of the cube.
            let steps = max(1, (dt * 60).rounded(.up)), part = dt / steps
            for _ in 0..<Int(steps) {
                tiles[i].speed += ((goal - tiles[i].lift) * 300 - tiles[i].speed * 27) * part
                tiles[i].lift += tiles[i].speed * part
            }
            if snap || abs(goal - tiles[i].lift) < 0.0004 && abs(tiles[i].speed) < 0.004 { (tiles[i].lift, tiles[i].speed) = (goal, 0) } else { isWallBusy = true }
        }
    }

    private func hand(_ dt: Float, _ snap: Bool, _ ease: (Float) -> Float) {
        if snap { turn.home() }
        turn.step(dt)
        if turn.takeLanding() { speed -= 0.55 }
        func go(_ x: inout Float, _ goal: Float, _ rate: Float) { x += (goal - x) * ease(rate); if abs(goal - x) < 0.001 { x = goal } }
        go(&calm, isShut ? 1 : 0, 10)
        go(&shine, shines ? (turn.now?.open ?? 0) * 0.16 : 0, 5)
    }
    /// It is thrown, by the layer under the hand.
    func fling(_ first: LayerTurn, way: Float, walk: [LayerTurn]? = nil) {
        shines = CubePart.mouths.contains { facts.sum($0) > 0 }
        turn.start(first, way: way, walk: walk)
    }

    private func tell(_ dt: Float, _ snap: Bool, _ ease: (Float) -> Float) {
        let goal: Float = news == nil ? 0 : 1
        isTelling = news?.step(dt, isStill: isStill) ?? false
        if let news {
            tale = news.pose
            if let to = news.room.map(CubeCamera.Room.init) {
                // It comes from wherever it stood, and on the page itself it glides when the list grows.
                if let now = room, telling > 0, !snap {
                    room = .init(middle: now.middle + (to.middle - now.middle) * ease(6), tall: now.tall + (to.tall - now.tall) * ease(6))
                    if abs(to.middle - now.middle) + abs(to.tall - now.tall) < 0.3 { room = to } else { isTelling = true }
                } else { room = to }
            }
        }
        telling += (goal - telling) * ease(6)
        if abs(goal - telling) < 0.002 { telling = goal }
    }

    /// The disk stands on the light of what still takes room. Only when that is gone does it drop.
    private func hold(_ dt: Float, _ snap: Bool) {
        if isShut {
            wait -= wait * (snap ? 1 : 1 - exp(-dt * 16))
        } else if rise > 0 {
            wait += (rise - wait) * (snap ? 1 : 1 - exp(-dt * 4))
            fall = 0
            isUp = true
        } else if isUp {
            if snap { wait = 0 }
            fall += 9 * dt
            wait -= fall * dt
            if wait <= 0 {
                wait = 0
                isUp = false
                speed -= 1.15
                if !snap, !isStill, facts.isFree { turning = 5.4 }
            }
        }
    }

    private func stand(_ ease: (Float) -> Float) {
        let low = max(self[.large].open, self[.developer].open), top = max(self[.junk].open, self[.agents].open)
        sink = (low + top) * 0.42
        for p in CubePart.allCases {
            // The outline is the same on the left and on the right: any difference is taken up between the rows.
            let base: Float = switch p {
            case .junk, .agents: low + top - self[p].open
            case .ice: low + top * 0.5
            case .disk: low + top * 0.5 + wait
            default: 0
            }
            let isAlone = self[p].isShut && self[p].open == 0 && base < 0.0001
            self[p].at = (p.seat - 0.5) * (1 + self[p].gap + self[p].lift + (isAlone ? 0 : breath * 0.014 * (1 - calm))) + [0, base, 0]
            // Its own middle comes to where that of the cube would be, so it is seen straight from the front like the cube itself.
            if self[p].own > 0 { self[p].at = simd_mix(self[p].at, [0, sink - self[p].open / 2, 0], SIMD3(repeating: self[p].own)) }
            if telling > 0 { self[p].at = simd_mix(self[p].at, told(p), SIMD3(repeating: telling)) }
            guard p.isMouth else { continue }
            let strips = facts.strips[p] ?? [], all = max(0.0001, facts.sum(p))
            let act = p == .large ? largeGlow : strips.reduce(0) { $0 + Self.act($1) * $1.gb / all }
            self[p].glow = min(1, self[p].open * 26) * min(1.2, act)
            self[p].sign += ((isLit(p) ? 1 : 0) - self[p].sign) * ease(6)
        }
    }
    /// What nobody has needed for long shines less.
    static func act(_ s: CubeFacts.Strip) -> Float { 1.05 - 0.4 * s.age }
    /// One light for all large files, brighter with every tick.
    var largeGlow: Float { 0.62 + 0.5 * min(1, sqrt(max(0, facts.ticked)) * 1.4) }

    /// Something new between two heavy halves shoves them up. When it goes, the upper one falls on what is left, or shuts.
    private func jaw(_ p: CubePart, _ want: Float, _ dt: Float, _ snap: Bool) {
        var g = self[p]
        defer { self[p] = g }
        if snap { g.open = want; g.openSpeed = 0; return }
        if want > g.open + 0.001 {
            g.openSpeed = (g.openSpeed + (want - g.open) * 210 * dt) * max(0, 1 - 19 * dt)
            g.open += g.openSpeed * dt
            return
        }
        if g.open <= want { g.open = want; g.openSpeed = 0; return }
        g.openSpeed = min(0, g.openSpeed) - (isShut ? 17 : 7.5) * dt
        g.open += g.openSpeed * dt
        guard g.open <= want else { return }
        let hit = -g.openSpeed
        g.open = want
        g.openSpeed = 0
        if hit > 0.3 { speed -= hit * 0.22 }
    }

    /// Out is a soft push. Home is a fall: the piece meets the others, and the whole cube feels it.
    private func move(_ p: CubePart, _ want: Float, _ dt: Float, _ snap: Bool) {
        var g = self[p]
        defer { self[p] = g }
        if isShut {
            g.gap += ((dawn.isShut ? 0 : 0.012) - g.gap) * (snap ? 1 : 1 - exp(-dt * 14))
            g.speed = 0; g.rest = 0; g.isShut = false
            return
        }
        if snap { g.gap = want; g.isShut = want == 0; g.speed = 0; return }
        if want > 0 {
            g.gap += (want - g.gap) * (1 - exp(-dt * 6))
            g.speed = 0; g.rest = 0; g.isShut = false
            return
        }
        guard !g.isShut else { return }
        g.rest += dt
        guard g.rest > 0.25 + p.turn * 0.13 else { return }
        g.speed += 4.2 * dt
        g.gap -= g.speed * dt
        guard g.gap <= 0 else { return }
        g.gap = 0
        g.isShut = true
        if p != .back, p != .disk { speed -= 0.14 }
    }

    func camera(_ size: CGSize) -> CubeCamera { CubeCamera(size: size, aside: aside, beside: beside, lone: lone, telling: telling, room: room, way: dawn.isRunning ? SIMD3<Float>(dawn.way) : nil) }

    /// Follows the pointer a little. After a clean-up one slow turn, so that every side can be seen to be clean.
    var pose: simd_quatf {
        // In the night it does not look round for the pointer.
        let awake = 1 - Float(dawn.dark)
        var q = simd_quatf(angle: lean.x * 0.16 * awake + Float(dawn.yaw), axis: [0, 1, 0]) * simd_quatf(angle: lean.y * 0.06 * awake, axis: CubeCamera.side)
        if telling > 0 {
            // Whole turns do not count when the page is left.
            let yaw = tale.yaw - 2 * .pi * (tale.yaw / (2 * .pi)).rounded()
            q = simd_quatf(angle: tale.roll * telling, axis: CubeCamera.sight) * simd_quatf(angle: tale.pitch * telling, axis: CubeCamera.side) * simd_quatf(angle: yaw * telling, axis: [0, 1, 0]) * q
        }
        if turn.isBusy { q = q * simd_quatf(angle: turn.pitch, axis: CubeCamera.side) * simd_quatf(angle: turn.yaw, axis: [0, 1, 0]) }
        let t = min(1, max(0, 1 - turning / 5))
        guard turning > 0, t > 0 else { return q }
        return q * simd_quatf(angle: -2 * .pi * (t * t * t * (t * (t * 6 - 15) + 10)), axis: [0, 1, 0])
    }
    /// From the cube's own frame to the world.
    var root: float4x4 {
        var m = float4x4(pose)
        m.columns.3 = SIMD4([0, spring - sink, 0] + simd_cross(CubeCamera.sight, CubeCamera.side) * (tale.up * telling), 1)
        return m
    }

    /// The piece on that line of sight, the nearest one, and on the piece of the apps the app.
    func hit(from eye: SIMD3<Float>, along ray: SIMD3<Float>) -> CubeHit? {
        guard let g = grip(from: eye, along: ray), g.part != .back else { return nil }
        guard g.part == .apps, g.out > 0, let tile = facts.apps[Self.seat(g.face, g.spot)] else { return .piece(g.part) }
        return .app(tile.path)
    }
    /// How far it is from the middle of one tile to that of the next.
    nonisolated static let pitch: Float = 0.29
    /// The middle of a tile, from the middle of the piece, so far out.
    nonisolated static func place(_ seat: Int, out: Float = 0.53) -> SIMD3<Float> {
        let c = seat % AppWall.row, x = Float(c % 3 - 1) * pitch, y = Float(1 - seat / AppWall.row) * pitch
        return c > 2 ? [out, y, -x] : [x, y, out]
    }
    /// Which tile lies there on the piece of the apps, or nearest to it: between two of them the pointer must not fall through. -1 on its lid.
    nonisolated static func seat(_ face: Int, _ spot: SIMD3<Float>) -> Int {
        guard face != 1 else { return -1 }
        func third(_ x: Float) -> Int { min(1, max(-1, Int((x / pitch).rounded()))) }
        return (1 - third(spot.y)) * AppWall.row + (face == 0 ? 3 + third(-spot.z) : third(spot.x)) + 1
    }
    /// Where a hand takes hold of it: which piece, which of its faces, and where on that, from the middle of the piece.
    struct Grip { var part: CubePart, face: Int, out: Float, pose: simd_quatf, spot = SIMD3<Float>() }

    /// Nothing while its layers turn, because then no piece is in its place.
    func grip(from eye: SIMD3<Float>, along ray: SIMD3<Float>) -> Grip? {
        guard !turn.isRunning, !dawn.isBusy else { return nil }
        let back = root.inverse, o4 = back * SIMD4(eye, 1), d4 = back * SIMD4(ray, 0)
        let o = SIMD3(o4.x, o4.y, o4.z), d = SIMD3(d4.x, d4.y, d4.z)
        var best: (Grip, Float)?
        for p in CubePart.allCases where self[p].away < 0.5 {
            let g = self[p], tall = SIMD3<Float>(0, g.open / 2, 0), half = SIMD3<Float>(repeating: p == .apps ? 0.56 : 0.5) + tall, middle = g.at + tall
            let a = (middle - half - o) / d, b = (middle + half - o) / d, first = simd_min(a, b), near = first.max(), far = simd_max(a, b).min()
            guard near <= far, far > 0, near < best?.1 ?? .infinity else { continue }
            let face = (0..<3).first { first[$0] == near } ?? 0
            // The tiles end a little before the edge of what can be pointed at, and seen from the side that is a finger's width.
            let there = p == .apps ? near + 0.03 / max(0.05, abs(d[face])) : near
            best = (Grip(part: p, face: face, out: d[face] < 0 ? 1 : -1, pose: pose, spot: o + d * there - middle), near)
        }
        return best?.0
    }
    /// The layer a hand throws that has pulled so far to the right and down.
    func layer(_ g: Grip, thrown way: SIMD2<Float>) -> LayerTurn {
        let push = g.pose.inverse.act(CubeCamera.side * way.x - simd_cross(CubeCamera.sight, CubeCamera.side) * way.y)
        return .under(face: g.face, out: g.out, seat: g.part.seat, push: push)
    }

    /// Where a piece has been taken while layers turn: `own` by those that have come to rest, `layer` by the one that is on its way.
    struct Taken { var own: simd_quatf, layer: float4x4, isMoving: Bool }
    func taken(_ p: CubePart) -> Taken? {
        guard turn.isRunning else { return nil }
        let own = turn.turn(of: p.seat)
        guard let now = turn.now else { return Taken(own: own, layer: matrix_identity_float4x4, isMoving: false) }
        let side = turn.side(of: p.seat, along: now.axis), axis = CubeTurn.axis(now.axis), isMoving = side == now.side
        var m = isMoving ? float4x4(simd_quatf(angle: now.angle, axis: axis)) : matrix_identity_float4x4
        // The two layers make room for each other.
        m.columns.3 = SIMD4(axis * (Float(side) * now.open * CubeTurn.slit / 2), 1)
        return Taken(own: own, layer: m, isMoving: isMoving)
    }

    /// Where the name of a piece belongs, in the cube's own frame.
    func label(_ p: CubePart) -> SIMD3<Float> {
        let g = self[p]
        // Of the two in a row the name stands at the same height, whichever is open wider.
        func middle(_ other: CubePart) -> Float { max(g.open, self[other].open) / 2 }
        switch p {
        // Upon the blue of the disk, or above it where there is little of it.
        case .disk: return g.at + [0.5, (full < 0.4 ? max(0.5, full + 0.15) : min(0.5, full - 0.13)) - 0.5, 0.5]
        case .ice, .back: return g.at + [-0.5, 0.5, -0.5]
        case .apps: return g.at + [0.5, -0.5, 0.5]
        case .junk: return g.at + [-0.5, g.open - middle(.agents), 0.5]
        case .agents: return g.at + [0.5, g.open - middle(.junk), -0.5]
        case .large: return g.at + [-0.5, middle(.developer), 0.5]
        case .developer: return g.at + [0.5, middle(.large), -0.5]
        }
    }

    /// Every label of a cube that has come to rest with these facts.
    static func labels(_ facts: CubeFacts, in camera: CubeCamera) -> [CubePart: CGPoint] {
        let body = CubeBody()
        body.facts = facts
        body.isStill = true
        body.step(0, snap: true)
        let root = body.root
        return Dictionary(uniqueKeysWithValues: CubePart.allCases.map { p in
            let w = root * SIMD4(body.label(p), 1)
            return (p, camera.point(of: SIMD3(w.x, w.y, w.z)))
        })
    }
}

/// From which side the cube is seen, and where on the window it stands.
struct CubeCamera {
    let size: CGSize
    /// World to clip.
    let view: float4x4
    let eye: SIMD3<Float>
    /// Half of the angle of view.
    private static let lens: Float = 12 * .pi / 180
    /// How far aside is, in halves of the window.
    static let right: Float = 0.48
    /// How wide a piece is beside a list, in points.
    static let small: Float = 62
    /// How wide it is there when it is the only one.
    static let single: Float = 120
    /// Where the page of a new version has room for it, in points.
    struct Room { var middle: Float, tall: Float }

    /// `aside` moves the picture to the right half and `beside` to its place at the left of a list, as it is, without turning anything.
    /// `telling` moves it to the middle of its `room`.
    /// `way`: the eye goes elsewhere, see `CubeDawn.way`.
    init(size: CGSize, aside: Float = 0, beside: Float = 0, lone: Float = 0, telling: Float = 0, room: Room? = nil, way: SIMD3<Float>? = nil) {
        self.size = size
        let w = Float(max(1, size.width)), h = Float(max(1, size.height))
        // Moved up a little, because the button below weighs more than the title above.
        let up: Float = 2 * (h < 700 ? 12 : 14) / h + (way.map { 2 * $0.z / 740 } ?? 0)
        // In a wide or a narrow window the cube is as large as its shorter side allows.
        let usual = 6.9 / 2 / tan(Self.lens) * max(1, 1.24 / (w / h)), far = usual * (way?.x ?? 1)
        let e = way.map { let a = $0.y * .pi / 180; return SIMD3(cos(a) * Float(0.5).squareRoot(), sin(a), cos(a) * Float(0.5).squareRoot()) } ?? Self.sight, at = e * far
        let x = simd_normalize(simd_cross([0, 1, 0], e)), y = simd_cross(e, x), near = max(1, far - 5), end = far + 5, k = 1 / tan(Self.lens)
        let look = float4x4(rows: [SIMD4(x, -simd_dot(x, at)), SIMD4(y, -simd_dot(y, at)), SIMD4(e, -simd_dot(e, at)), [0, 0, 0, 1]])
        // Beside a list: at the place where an opened piece stands beside its own.
        let unit = 2 * usual * tan(Self.lens) / h
        var zoom = 1 + ((Self.small + (Self.single - Self.small) * lone) * unit - 1) * beside
        let right = Self.right * aside + (2 * Float(InsideBody.side.x) / w - 1) * beside
        var above = up * (1 - beside) + (1 - 2 * Float(InsideBody.side.y)) * beside
        if let room, telling > 0 {
            zoom += (room.tall / CubeBody.tall * unit - zoom) * telling
            above += (1 - 2 * room.middle / h - above) * telling
        }
        let lens = float4x4(rows: [[k * h / w * zoom, 0, -right, 0], [0, k * zoom, -above, 0], [0, 0, end / (near - end), end * near / (near - end)], [0, 0, -1, 0]])
        view = lens * look
        eye = at
    }

    /// How large a thing of 1 looks so far away, in parts of the height of the window.
    func unit(at far: Float) -> Float { 0.5 / tan(Self.lens) / max(0.001, far) }
    func point(of world: SIMD3<Float>) -> CGPoint {
        let c = view * SIMD4(world, 1)
        return CGPoint(x: CGFloat(c.x / c.w * 0.5 + 0.5) * size.width, y: CGFloat(0.5 - c.y / c.w * 0.5) * size.height)
    }
    /// The direction in which the eye looks at a point of the window.
    func ray(at p: CGPoint) -> SIMD3<Float> {
        let clip = SIMD4<Float>(Float(p.x / size.width) * 2 - 1, 1 - Float(p.y / size.height) * 2, 0.5, 1), w = view.inverse * clip
        return simd_normalize(SIMD3(w.x, w.y, w.z) / w.w - eye)
    }
}
