import CubeamCore
import Foundation
import simd

/// What the disk map has to show: the folder that is open, what lies in it, and the way that led there.
struct OrbitFacts: Equatable {
    struct Thing: Equatable {
        /// The number of the thing in this map.
        let id: Int
        var size: Int64
        /// What is written in its lid, in the unit of the middle.
        var number: String
        /// Can be entered.
        var opens = true
        /// No folder is named for it.
        var isRest = false
        /// What stands under it, in a second line too, and half of that in points. How much of it can be freed.
        var name = "", more = "", wide = 40.0, gain: Int64 = 0
        /// Under these its place on the page is kept.
        var places: [String] = []
    }
    /// Under this number the small ones stand together in one cube, which it leads into. And the number of the cube in the middle, which leads up.
    static let group = -1, middle = -3

    /// From the disk down to here.
    var way: [Int]
    var size: Int64, number: String, name = "", more = "", wide = 60.0
    /// The largest first.
    var things: [Thing]
    /// Half of the words under the cube of the small ones, for every place in the list from which on they could be gathered.
    var gathered: [Double] = []
    /// Under the pointer or the keys, or chosen: nothing travels on while somebody looks at one.
    var hover: Int?

    /// What lies in it as it is written in the lids.
    fileprivate var level: OrbitFacts { var f = self; f.hover = nil; return f }
}

/// Where the map stands in the window: the middle of the scene, and beside it the list.
struct OrbitFrame: Equatable {
    let size: CGSize
    /// The list at the right edge.
    let list: CGFloat
    let top: CGFloat, foot: CGFloat
    /// Points to one unit of the scene.
    let unit: Double
    let middle: CGPoint

    init(_ size: CGSize) {
        self.size = size
        let isSmall = size.height < 700
        list = isSmall ? 290 : 320
        (top, foot) = isSmall ? (84, 52) : (98, 62)
        let w = max(200, size.width - list), h = max(200, size.height - top - foot)
        unit = min(w / 9.6, h / 7)
        // What is near spreads out, so the orbits reach further down from the middle than up. They leave as much room above as below, with or without a line at the foot.
        middle = CGPoint(x: w / 2, y: top + h / 2 - 0.78 * unit)
    }
    var eye: OrbitEye { OrbitEye(size: size, unit: unit, middle: middle) }
    /// The places are looked for in steps, or everything would jump while the window is pulled larger. The two of the sample are among them.
    var step: Double { let k = 1.1528; return 71.875 * pow(k, (log(unit / 71.875) / log(k) + 0.02).rounded(.down)) }
}

/// How the map stands at this moment. A folder that is entered comes to the middle and becomes the sun of its own; on the way back it returns to its orbit.
@MainActor final class OrbitBody {
    /// A folder with all of its places. It keeps how far they have travelled, so whoever comes back finds them where they were.
    @MainActor final class Level {
        let facts: OrbitFacts, step: Double, orbits: Orbits
        var age = 0.0, heat: [Double]
        /// What is written in each lid. Nothing where nobody could read it: then the list says it.
        let numbers: [String]
        /// Where everybody stands. `from`: where a thing stood until now, by its place in the list or nil for the small ones; then it moves no further than it has to.
        nonisolated static func orbits(_ f: OrbitFacts, _ step: Double, from: ((Int?) -> (angle: Double, radius: Double)?)? = nil) -> Orbits {
            func name(_ i: Int?, _ rest: Range<Int>) -> Orbits.Name {
                let hasMore: Bool = if let i { !f.things[i].more.isEmpty } else { f.things[rest].contains { $0.gain > 0 } }
                return .init(wide: i.map { f.things[$0].wide } ?? (f.gathered.indices.contains(rest.lowerBound) ? f.gathered[rest.lowerBound] : 40), high: OrbitBody.high(hasMore))
            }
            let own = Orbits.Name(wide: f.wide, high: OrbitBody.high(true))
            let found = Orbits(f.things.map { Double($0.size) }, whole: Double(f.size), unit: step, own: own, fits: { OrbitDigits.fits(f.things[$0].number, edge: $1) }, name: name)
            guard let from else { return found }
            return found.settled(unit: step, own: own, name: { name($0, found.gathered ?? 0..<0) }, from: from)
        }
        /// `made`: they were found before.
        init(_ f: OrbitFacts, _ step: Double, made: Orbits? = nil) {
            (facts, self.step) = (f, step)
            let homes = f.way.count == 1 && made == nil ? OrbitMemory.shared.homes(step) : [:]
            orbits = made ?? (homes.isEmpty ? Self.orbits(f, step) : Self.orbits(f, step) { OrbitMemory.home($0, f, homes) })
            if f.way.count == 1 { OrbitMemory.shared.keep(orbits, f, step) }
            heat = orbits.seats.map { _ in 0 }
            var rest: Int64 = 0, spare: Int64 = 0
            for t in orbits.gathered.map({ f.things[$0] }) ?? [] { rest += t.size; spare += t.gain }
            let few = OrbitFacts.Thing(id: OrbitFacts.group, size: rest, number: Language.current.number(rest, inUnitOf: f.size), more: spare > 0 ? MapText.gain(spare) : "", gain: spare)
            group = few
            numbers = orbits.seats.map { s in let text = s.index.map { f.things[$0].number } ?? few.number; return OrbitDigits.size(text, edge: s.edge * step) >= 9 ? text : "" }
        }
        let group: OrbitFacts.Thing
        /// Half of the words under the cube of the small ones.
        var groupWide: Double { orbits.gathered.flatMap { facts.gathered.indices.contains($0.lowerBound) ? facts.gathered[$0.lowerBound] : nil } ?? 40 }
        func words(_ id: Int?) -> (name: String, more: String) {
            guard let id else { return (facts.name, facts.more) }
            if id == OrbitFacts.group { return (MapText.more(orbits.gathered?.count ?? 0), group.more) }
            return facts.things.first { $0.id == id }.map { ($0.name, $0.more) } ?? ("", "")
        }
        /// How far a cube has come on its walk.
        func angle(_ s: Orbits.Seat, _ isStill: Bool) -> Double { s.angle + (isStill ? 0 : Orbits.pace(s.radius) * Orbits.gone(age, of: orbits.time)) }
        func thing(_ s: Orbits.Seat) -> OrbitFacts.Thing { s.index.map { facts.things[$0] } ?? group }
        /// Which cube a thing of the list is in: its own, or that of the small ones.
        func holder(_ id: Int?) -> Int? {
            guard let id else { return nil }
            return orbits.seats.contains { thing($0).id == id } ? id : orbits.gathered.map { facts.things[$0].contains { $0.id == id } } == true ? OrbitFacts.group : nil
        }
    }

    /// The words under a cube, and where: the middle of their upper edge.
    struct Name: Equatable { let id: Int?, at: CGPoint, wide: Double, hasMore: Bool; var alpha = 1.0, moreAlpha = 1.0 }
    enum Hit: Equatable { case thing(Int), middle }

    /// nil lets them go.
    var facts: OrbitFacts? { didSet { if facts != oldValue { take(oldValue) } } }
    /// While the disk is read. What stands there then goes over into the finished map.
    var rising: OrbitRising? { didSet { if rising != oldValue { rise() } } }
    var work: OrbitRise?
    var frame = OrbitFrame(CGSize(width: 1120, height: 740)) { didSet { if frame != oldValue { fit() } } }
    /// Where the pointer is, -1...1 from the middle of the scene.
    var pointer = SIMD2<Double>()
    /// Somebody wants less motion.
    var isStill = false

    private(set) var here: Level?, kept: [[Int]: Level] = [:]
    /// The folder above that is left or come back to, and the cube in it the way leads through.
    private var above: Level?, through: Int?
    /// 0 above, 1 here, and which way it goes.
    private var t = 1.0, way = 0.0, isFirst = false
    /// 1 while all of it goes.
    private var gone = 0.0
    private var age = 99.0, look = SIMD2<Double>()
    /// In the same folder something changed and its cubes got other places: from where they come, and how far they are.
    private var before: (level: Level, at: [Int: (angle: Double, radius: Double, edge: Double)])?, moved = 1.0

    /// Half of the words under a cube, in points: a name, and in a second line what can be freed or where.
    nonisolated static func high(_ hasMore: Bool) -> Double { hasMore ? 18 : 10 }

    var isShown: Bool { here != nil || work != nil }
    /// The cube that is lit: the one under the pointer, or the one that holds what is pointed at in the list.
    var lit: Int? { facts?.hover == OrbitFacts.middle ? OrbitFacts.middle : here?.holder(facts?.hover) }
    /// One folder is on its way to the middle or back. Nothing can be pressed in its first part.
    var isBusy: Bool { way != 0 || facts == nil || before != nil || work != nil }

    // MARK: Which folder

    private func level(_ f: OrbitFacts) -> Level {
        let own = f.level
        if let had = kept[f.way], had.facts == own, had.step == frame.step { return had }
        let made = Level(own, frame.step)
        // The same places: they go on from where they are.
        if let had = kept[f.way], had.orbits.seats.map(\.angle) == made.orbits.seats.map(\.angle) { (made.age, made.heat) = (had.age, had.heat) }
        kept[f.way] = made
        return made
    }
    private func rise() {
        guard let rising else { return }
        if work?.isGoing != false {
            // Whatever is on its way arrives, so that all of it can leave from where it stands.
            if way != 0 { settle() }
            work = OrbitRise(rising, step: frame.step, isStill: isStill, old: work == nil && gone == 0 ? here.map { l in (l, l.orbits.seats.map { place(l, $0) }) } : nil)
        }
        work?.take(rising)
    }
    /// The page is finished: the cubes of the reading stand where those of the map do.
    func land(_ level: Level) {
        // The map that was there before comes back with all the folders on the way.
        if level !== here { kept = [level.facts.way: level] }
        (here, above, through, t, way, isFirst, gone, before, moved, age, work) = (level, nil, nil, 1, 0, false, 0, nil, 1, 99, nil)
        if let facts { move(to: self.level(facts)) } else { rise() }
    }
    private func take(_ old: OrbitFacts?) {
        guard let facts else { return }
        if let work, !work.isGoing { return work.finish(facts.level, had: here.flatMap { $0.facts == facts.level && $0.step == frame.step ? $0 : nil }) }
        work = nil
        guard let was = here, old != nil || gone < 1 else {
            // It comes for the first time: from above, and the folders out of the light of the middle.
            (kept, gone) = ([:], 0)
            here = level(facts)
            here?.age = 0
            (above, through, t, way, isFirst, age) = (nil, nil, isStill ? 1 : 0.42, isStill ? 0 : 1, !isStill, 0)
            return
        }
        gone = 0
        guard was.facts.way != facts.way else { move(to: level(facts)); return }
        if way != 0 { settle() }
        guard let from = here else { return }
        let to = level(facts), a = from.facts.way, b = facts.way
        if b.count > a.count, Array(b.prefix(a.count)) == a { go(from, to, from.holder(b[a.count]), 1) }
        else if a.count > b.count, Array(a.prefix(b.count)) == b { go(to, from, to.holder(a[b.count]), -1) }
        else { go(from, to, nil, 1) }
        // Only the way that leads here is kept.
        kept = kept.filter { b.starts(with: $0.key) || $0.key == a }
    }
    /// The folder stays, and whoever gets another place walks there.
    private func move(to next: Level) {
        guard let now = here, now !== next else { return }
        func places(_ l: Level) -> [[Double]] { l.orbits.seats.map { [Double(l.thing($0).id), $0.angle, $0.radius] } }
        if !isStill, places(now) != places(next) {
            var at: [Int: (angle: Double, radius: Double, edge: Double)] = [:]
            for s in now.orbits.seats { at[now.thing(s).id] = place(now, s) }
            (before, moved) = ((now, at), 0)
        }
        here = next
    }
    /// Where a cube stands in its plane at this moment.
    private func place(_ l: Level, _ s: Orbits.Seat) -> (angle: Double, radius: Double, edge: Double) {
        let angle = l.angle(s, isStill)
        guard let before, l === here else { return (angle, s.radius, s.edge) }
        let k = soft(moved)
        guard let was = before.at[l.thing(s).id] else { return (angle, s.radius, s.edge * k) }
        // The shorter way around.
        return (was.angle + remainder(angle - was.angle, 2 * .pi) * k, was.radius + (s.radius - was.radius) * k, was.edge + (s.edge - was.edge) * k)
    }
    private func go(_ up: Level, _ down: Level, _ cube: Int?, _ to: Double) {
        (above, here, through, way, t, isFirst) = (up, down, cube, to, to > 0 ? 0 : 1, false)
        age = to > 0 ? 0 : 99
        if to > 0 { down.age = 0 }
        if isStill { settle() }
    }
    private func settle() {
        if way < 0 { here = above }
        (above, through, way, t, isFirst, before, moved) = (nil, nil, 0, 1, false, nil, 1)
    }
    private func fit() {
        work?.fit(frame.step)
        guard let old = here else { return }
        if way != 0 { settle() }
        if let facts { move(to: level(facts)) } else { here = Level(old.facts, frame.step) }
    }
    func forget() { work = nil; (here, kept, above, through, t, way, gone, isFirst, before, moved) = (nil, [:], nil, nil, 1, 0, 0, false, nil, 1) }

    // MARK: Moving

    enum Motion { case still, slow, quick }
    @discardableResult func step(_ dt: Double, snap: Bool = false) -> Motion {
        if let work { return step(work, dt, snap: snap) }
        guard here != nil else { return .still }
        if snap { settle(); if facts == nil { forget(); return .still } }
        func near(_ rate: Double) -> Double { snap ? 1 : 1 - exp(-dt * rate) }
        guard facts != nil else {
            gone = isStill ? 1 : min(1, gone + dt / 0.32)
            if gone >= 1 { forget() }
            return .quick
        }
        var motion = Motion.still
        if way != 0 {
            t = min(1, max(0, t + way * dt / (isFirst ? 3.4 : way > 0 ? 1.05 : 0.85)))
            motion = .quick
            if t == (way > 0 ? 1 : 0) { settle() }
        }
        if before != nil {
            moved = min(1, moved + dt / 0.7)
            motion = .quick
            if moved == 1 { before = nil }
        }
        guard let now = here else { return .still }
        let hot = way == 0 ? now.holder(facts?.hover) : nil
        for (i, s) in now.orbits.seats.enumerated() {
            let want = now.thing(s).id == hot ? 1.0 : 0
            if abs(now.heat[i] - want) > 0.004 { now.heat[i] += (want - now.heat[i]) * near(11); motion = .quick } else { now.heat[i] = want }
        }
        let aim = isStill ? .zero : pointer
        if simd_reduce_max(simd_abs(look - aim)) > 0.002 { look += (aim - look) * near(5); motion = .quick }
        guard !isStill else { return motion }
        if age < 5 { age += dt; motion = .quick }
        // Whoever looks at one of them does not have to run after it.
        if way == 0, facts?.hover == nil, now.age < now.orbits.time / 0.8 { now.age += dt; if motion == .still { motion = .slow } }
        return motion
    }

    #if DEBUG
    /// The walk around the middle is over at once, or begins anew.
    func rush(toStart: Bool = false) { if let here { here.age = toStart ? 0 : here.orbits.time / 0.8 } }
    #endif

    // MARK: How it stands

    struct Seen { var id: Int, cube: OrbitCube }
    private func soft(_ x: Double) -> Double { x * x * (3 - 2 * x) }
    private func out(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    private func unit(_ x: Double) -> Double { min(1, max(0, x)) }

    /// What leans towards the pointer.
    private func lean(_ dt: Double) -> Bool {
        let aim = isStill ? .zero : pointer
        guard simd_reduce_max(simd_abs(look - aim)) > 0.002 else { return false }
        look += (aim - look) * (1 - exp(-dt * 5))
        return true
    }
    private func step(_ work: OrbitRise, _ dt: Double, snap: Bool) -> Motion {
        // Neither read nor finished: it was stopped, or somebody has left the page.
        work.isGoing = rising == nil && facts == nil
        if snap, work.isGoing { forget(); return .still }
        let leans = lean(dt), motion = work.step(dt)
        if work.isGoing, work.gone >= 1 { forget(); return .quick }
        if let level = work.landed { land(level); return .quick }
        return leans ? .quick : motion
    }

    private var plane: Orbits.Plane {
        let fall = isFirst ? 1 - soft(unit((t - 0.42) / 0.58)) : 0
        return Orbits.Plane(turn: -look.x * 0.10 - 0.5 * fall, rise: look.y * 0.05 + 0.55 * fall)
    }
    /// Where something can be freed the light of the middle goes there.
    static func ray(_ thing: OrbitFacts.Thing, _ most: Int64) -> Double { most > 0 ? thing.gain > 0 ? 0.30 + 0.38 * Double(thing.gain) / Double(most) : 0.07 : thing.opens ? 0.40 : 0.14 }
    private func pose(_ eye: OrbitEye, _ plane: Orbits.Plane) -> (core: OrbitCube, cubes: [Seen], star: Double, wave: SIMD2<Double>)? {
        guard let c = here else { return nil }
        let a = above == nil ? 1 : soft(unit(t / 0.46)), b = unit((t - 0.46) / 0.54), away = soft(gone), isEarly = above != nil && t < 0.46
        let gape = pow(max(0, sin(.pi * unit((t - (above == nil ? 0.42 : 0.30)) / (above == nil ? 0.4 : 0.52)))), 1.5)
        var all: [Seen] = []
        func at(_ l: Level, _ s: Orbits.Seat) -> Double { place(l, s).angle }
        func cube(_ l: Level, _ i: Int, _ angle: Double, _ radius: Double, _ edge: Double) -> OrbitCube {
            let thing = l.thing(l.orbits.seats[i]), most = max(l.group.gain, l.facts.things.map(\.gain).max() ?? 0), heat = l.heat[i]
            var one = OrbitCube(at: eye.place(angle, radius, plane), flat: SIMD2<Float>(plane.flat(angle, radius)), angle: Float(angle), radius: Float(radius), edge: Float(edge), isShut: !thing.opens, holdsMany: thing.id == OrbitFacts.group, isRest: thing.isRest, heat: Float(heat), open: Float(0.17 * heat), number: l.numbers[i])
            one.ray = Float(Self.ray(thing, most))
            return one
        }
        if let p = above, t < 0.56 {
            for (i, s) in p.orbits.seats.enumerated() {
                if p.thing(s).id == through {
                    // It comes to the middle, turns blue and opens.
                    var one = cube(p, i, at(p, s), s.radius * (1 - a), isEarly ? s.edge + (c.orbits.core - s.edge) * a : 0)
                    (one.blue, one.heat, one.open) = (Float(a), one.heat * Float(1 - a), one.open * Float(1 - a) + Float(0.5 * gape))
                    one.holdsMany = one.holdsMany && a < 0.5
                    if a > 0.5 { (one.number, one.ink) = (c.facts.number, Float(unit((a - 0.5) / 0.4))) } else { one.ink = Float(1 - unit(a * 2.5)) }
                    all.append(Seen(id: p.thing(s).id, cube: one))
                } else {
                    var one = cube(p, i, at(p, s) + 0.5 * a, s.radius * (1 + 0.35 * a), s.edge * (1 - a))
                    (one.heat, one.ink) = (0, Float(1 - unit(a * 2)))
                    all.append(Seen(id: p.thing(s).id, cube: one))
                }
            }
        }
        if t > 0.46 {
            let n = c.orbits.seats.count
            for (i, s) in c.orbits.seats.enumerated() {
                // One after another out of the light, quickly at first and then at its own pace.
                let e = out(unit((b - Double(i) / Double(max(8, n)) * 0.35) / 0.65)), drift = isStill ? 0 : -0.42 * exp(-age / 0.8) * pow(1.62 / s.radius, 1.5)
                guard e > 0 else { continue }
                let o = place(c, s)
                var one = cube(c, i, o.angle + drift - (1 - e) * (isFirst ? 2.2 : 1.1) - 0.5 * away, o.radius * e * (1 - 0.45 * away), o.edge * min(1, e * 1.25) * (1 - away))
                one.ink = Float(unit((e - 0.45) / 0.4) * (1 - unit(away * 2)))
                all.append(Seen(id: c.thing(s).id, cube: one))
            }
            // Whoever has no place of its own any more goes where it stood.
            if let before, away == 0 {
                for (i, s) in before.level.orbits.seats.enumerated() {
                    let id = before.level.thing(s).id, k = 1 - soft(unit(moved * 1.6))
                    guard k > 0, !c.orbits.seats.contains(where: { c.thing($0).id == id }), let was = before.at[id] else { continue }
                    var one = cube(before.level, i, was.angle, was.radius, was.edge * k)
                    one.ink = Float(k)
                    all.append(Seen(id: id, cube: one))
                }
            }
        }
        let own = all.map { (Double($0.cube.angle), Double($0.cube.radius), Double($0.cube.edge), $0.cube.isShut) }, stops = Orbits.stops(own, plane), trail = (isEarly ? 1 - unit(a * 1.6) : soft(b)) * (1 - away)
        for i in all.indices { (all[i].cube.stop, all[i].cube.trail) = (SIMD4<Float>(stops[i]), Float(trail)) }
        // Where no cube comes to take its place the middle stays, and only its number changes.
        let stays = above != nil && through == nil, was = above?.orbits.core ?? c.orbits.core
        var core = OrbitCube(edge: Float((isEarly ? stays ? was + (c.orbits.core - was) * a : was * (1 - unit(a * 1.9)) : c.orbits.core) * (1 - away)), blue: 1)
        (core.number, core.open, core.ink) = (isEarly && !(stays && a > 0.5) ? above!.facts.number : c.facts.number, isEarly && !stays ? 0 : Float(0.5 * gape), isEarly ? Float(stays && a > 0.5 ? unit((a - 0.5) / 0.4) : 1 - unit(a * (stays ? 2.5 : 3))) : Float(1 - unit(away * 2)))
        let star = (isEarly ? 1 - unit(a * 1.7) : soft(unit(b * 1.6))) * (1 - away)
        return (core, all, star, [0.6 + 4.6 * out(b), b > 0 && b < 1 ? 0.55 * pow(1 - b, 1.2) * (1 - away) : 0])
    }

    /// The whole picture of this moment and the names in it. While folders change places there are none.
    func scene() -> (scene: OrbitScene, eye: OrbitEye, names: [Name])? {
        let eye = frame.eye, plane = plane
        if let work { return work.scene(eye, plane, frame) }
        guard let p = pose(eye, plane), let here else { return nil }
        var names: [Name] = []
        if !isBusy {
            let right = 2 * frame.middle.x
            func add(_ id: Int?, _ at: SIMD3<Float>, _ edge: Double, _ wide: Double, _ hasMore: Bool) {
                let o = eye.point(of: at), w = wide + 12
                names.append(Name(id: id, at: CGPoint(x: min(right - w, max(w, o.x)), y: o.y + Orbits.tall * edge * frame.unit + 2), wide: wide, hasMore: hasMore))
            }
            add(nil, .zero, here.orbits.core, here.facts.wide, !here.facts.more.isEmpty)
            for s in p.cubes {
                let i = here.facts.things.firstIndex { $0.id == s.id }
                add(s.id, s.cube.at, Double(s.cube.edge), i.map { here.facts.things[$0].wide } ?? here.groupWide, !(i.map { here.facts.things[$0].more } ?? here.group.more).isEmpty)
            }
        }
        let under = names.map { n in let h = Self.high(n.hasMore); return CGRect(x: n.at.x - n.wide, y: n.at.y - 8, width: 2 * n.wide, height: 2 * h + 8) }
        return (OrbitScene(core: p.core, cubes: p.cubes.map(\.cube), star: Float(p.star), wave: SIMD2<Float>(p.wave), plane: plane, names: under), eye, names)
    }

    /// The small ones that stand in one cube, for its name.
    var gathered: (from: Int, count: Int, gain: Int64)? { here.flatMap { l in l.orbits.gathered.map { ($0.lowerBound, $0.count, l.group.gain) } } }
    /// All that is written in the lids now or in a moment.
    var numbers: [String] { (work?.numbers ?? []) + [above, here].flatMap { $0.map { [$0.facts.number] + $0.numbers } ?? [] } }
    /// What is written under a cube: its name, and what can be freed or where. nil is the middle.
    func words(_ id: Int?) -> (name: String, more: String) {
        if let work { return work.words(id) }
        return here?.words(id) ?? ("", "")
    }

    /// What is seen at a point of the window: a cube, or the words under it.
    func hit(_ p: CGPoint) -> Hit? {
        guard !isBusy, let all = scene(), let here else { return nil }
        func far(_ o: CGPoint) -> Double { hypot(o.x - p.x, o.y - p.y) }
        let seen = pose(all.eye, all.scene.plane)?.cubes ?? []
        let cubes = seen.filter { far(all.eye.point(of: $0.cube.at)) < max(9, Double($0.cube.edge) * 0.76 * frame.unit) }
        if let near = cubes.max(by: { simd_dot($0.cube.at, DaysBody.sight) < simd_dot($1.cube.at, DaysBody.sight) }) {
            // The middle stands before what goes behind it.
            if simd_dot(near.cube.at, DaysBody.sight) < 0, far(frame.middle) < here.orbits.core * 0.76 * frame.unit { return .middle }
            return .thing(near.id)
        }
        if let n = all.names.first(where: { abs($0.at.x - p.x) < $0.wide + 6 && p.y > $0.at.y - 4 && p.y < $0.at.y + 2 * Self.high($0.hasMore) + 2 }) { return n.id.map(Hit.thing) ?? .middle }
        return far(frame.middle) < here.orbits.core * 0.76 * frame.unit ? .middle : nil
    }
}
