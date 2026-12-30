import AppKit
import CubeamCore
import simd

/// What the page of the disk knows while the disk is read the first time.
struct OrbitRising: Equatable {
    let now: Rising, language: Language
    /// All there is on the disk, as it is written in the middle.
    let whole: Int64, number: String, name: String, wide: Double

    static func == (a: Self, b: Self) -> Bool {
        a.now.entries == b.now.entries && a.now.sum == b.now.sum && a.now.items.count == b.now.items.count && a.now.items.count(where: \.isDone) == b.now.items.count(where: \.isDone)
            && a.whole == b.whole && a.language == b.language
    }
}

extension MapModel {
    func rising(_ language: Language) -> OrbitRising? {
        rise.map { OrbitRising(now: $0, language: language, whole: whole, number: language.size(whole), name: MapText.disk, wide: OrbitWords.half(MapText.disk, "")) }
    }
}

/// The page builds itself while the disk is read. A cube grows as its folder is counted, and the ray of the middle goes to the ones that are read at this moment.
/// A number in a lid says that this folder is done, and light in a seam that it can be entered, so that comes only when all is read.
@MainActor final class OrbitRise {
    private var growing: Growing, facts: OrbitRising, pace: Double
    private let isStill: Bool
    private var items: [Int: Rising.Item] = [:], widths: [String: Double] = [:]
    /// Seconds since it began, and since the last folder was read.
    private var age = 0.0, waited = 0.0
    /// It leaves, and how much of it is gone.
    var isGoing = false
    private(set) var gone = 0.0

    /// The finished map, and the way there: 0...1.
    private var end: (level: OrbitBody.Level, from: [Int?: Growing.Cube], lost: [Growing.Cube])?, isAsked = false, found: OrbitBody.Level?
    private var t = 0.0
    private(set) var landed: OrbitBody.Level?

    init(_ f: OrbitRising, step: Double, isStill: Bool) {
        (facts, pace, self.isStill) = (f, step, isStill)
        growing = Growing(whole: Double(f.whole), unit: step, own: .init(wide: f.wide, high: OrbitBody.high(true)), homes: OrbitMemory.shared.homes(step), isStill: isStill)
    }

    func take(_ f: OrbitRising) {
        facts = f
        guard !isAsked else { return }
        items = Dictionary(f.now.items.map { ($0.id, $0) }) { a, _ in a }
        growing.take(f.now.items.map { .init(id: $0.id, paths: $0.thing.paths, size: Double($0.thing.size), isDone: $0.isDone) },
                     fits: { OrbitDigits.fits(self.number(Int64($0)), edge: $1) }, name: { .init(wide: self.half($0, $1), high: OrbitBody.high($0 != .rest)) })
    }
    func fit(_ step: Double) {
        guard step != pace, !isAsked else { return }
        pace = step
        growing.fit(unit: step, own: .init(wide: facts.wide, high: OrbitBody.high(true)))
    }

    private func number(_ size: Int64) -> String { facts.language.number(size, inUnitOf: facts.whole) }
    private func title(_ k: Growing.Key, _ rest: Int? = nil) -> String {
        switch k {
        case .rest: MapText.more(rest ?? growing.rest.count)
        case .thing(let id): items[id].map { MapText.name($0.thing) } ?? ""
        }
    }
    /// A size runs under the name, so there is always room for one.
    private func half(_ k: Growing.Key, _ rest: Int? = nil) -> Double {
        let text = title(k, rest)
        if let had = widths[text] { return had }
        let w = max(28, OrbitWords.half(text, ""))
        widths[text] = w
        return w
    }

    // MARK: The end

    /// All is read. Where the cubes will stand is worked out beside the page, which goes on meanwhile.
    func finish(_ f: OrbitFacts) {
        guard !isAsked else { return }
        isAsked = true
        waited = 0
        let homes = OrbitMemory.shared.homes(pace), now = growing.cubes.filter { !$0.leaves }, step = pace
        var from: [Int?: (angle: Double, radius: Double)] = [:]
        for i in Array(f.things.indices.map(Int?.some)) + [nil] {
            if let h = OrbitMemory.home(i, f, homes) { from[i] = h } else if let c = now.first(where: { self.is($0, i, in: f) }) { from[i] = (c.angle, c.radius) }
        }
        let places = from
        Task {
            let made = await Task.detached(priority: .userInitiated) { OrbitBody.Level.orbits(f, step) { places[$0] } }.value
            found = OrbitBody.Level(f, step, made: made)
        }
    }
    /// Whether this cube is that thing of the finished map.
    private func `is`(_ c: Growing.Cube, _ i: Int?, in f: OrbitFacts) -> Bool {
        guard case .thing(let id) = c.id else { return i == nil }
        guard let i, let paths = items[id]?.thing.paths else { return false }
        return f.things[i].places.contains { paths.contains($0) }
    }
    private func begin(_ level: OrbitBody.Level) {
        var from: [Int?: Growing.Cube] = [:]
        for s in level.orbits.seats { from[s.index] = growing.cubes.first { self.is($0, s.index, in: level.facts) } }
        let kept = Set(from.values.map(\.id))
        end = (level, from, growing.cubes.filter { !kept.contains($0.id) })
    }

    // MARK: Moving

    func step(_ dt: Double) -> OrbitBody.Motion {
        age += dt
        if isGoing { gone = isStill ? 1 : min(1, gone + dt / 0.32); return .quick }
        if isAsked { waited += dt }
        if let found, waited > (isStill ? 0.1 : 0.5) {
            if isStill { landed = found; return .quick }
            if end == nil { begin(found) }
            t = min(1, t + dt / 1.9)
            if t == 1 { landed = found }
            return .quick
        }
        growing.step(dt)
        // Sizes grow slowly: half of the pictures are enough for that.
        if isStill { return isAsked ? .slow : .still }
        return age < 0.8 || growing.cubes.contains { $0.leaves || $0.come < 0.97 } ? .quick : .slow
    }

    // MARK: How it stands

    private func unit(_ x: Double) -> Double { min(1, max(0, x)) }
    private func soft(_ x: Double) -> Double { x * x * (3 - 2 * x) }
    private func out(_ x: Double) -> Double { 1 - pow(1 - x, 3) }

    private struct Shown { var id: Int, cube: OrbitCube, wide: Double, hasMore: Bool, alpha: Double, more: Double }
    /// One that has gone keeps a number that no thing of the finished map has.
    private static func old(_ k: Growing.Key) -> Int { if case .thing(let id) = k { -10_000 - id } else { OrbitFacts.group - 10_000 } }

    private func stand() -> (core: Double, star: Double, wave: SIMD2<Double>, all: [Shown]) {
        var all: [Shown] = []
        /// The ray looks for what is read at this moment.
        func ray(_ c: Growing.Cube) -> Double { 0.05 + 0.75 * c.lit }
        guard let end else {
            for c in growing.cubes {
                // It is to be seen only when it is out of the middle.
                let e = c.come
                var one = OrbitCube(angle: Float(c.angle - (c.leaves ? 0 : (1 - e) * 0.8)), radius: Float(c.radius * (c.leaves ? 0.4 + 0.6 * e : out(e))), edge: Float(c.edge * (c.leaves ? e : soft(unit((e - 0.25) / 0.75)))), isShut: true, heat: Float(0.5 * c.lit), ray: Float(ray(c)))
                if c.ink > 0.01, c.id != .rest { (one.number, one.ink) = (number(Int64(c.size)), Float(c.ink)) } else { one.ink = 0 }
                let id = if case .thing(let id) = c.id { id } else { OrbitFacts.group }
                all.append(Shown(id: id, cube: one, wide: half(c.id), hasMore: c.id != .rest && c.lit > 0.02, alpha: c.leaves ? e * e * e : unit((e - 0.6) / 0.35), more: c.lit))
            }
            let k = isStill ? 1 : out(unit(age / 0.7))
            return (growing.core * k, 0.72 * k, .zero, all)
        }
        let l = end.level, glide = soft(unit(t / 0.62)), wake = soft(unit((t - 0.52) / 0.48)), most = max(l.group.gain, l.facts.things.map(\.gain).max() ?? 0)
        for (i, s) in l.orbits.seats.enumerated() {
            let thing = l.thing(s), aim = OrbitBody.ray(thing, most)
            var one = OrbitCube(edge: 0, isShut: !thing.opens, holdsMany: thing.id == OrbitFacts.group, isRest: thing.isRest, number: l.numbers[i])
            one.wake = Float(wake)
            var alpha = 1.0
            if let c = end.from[s.index] {
                let edge = c.edge * c.come
                (one.angle, one.radius, one.edge) = (Float(c.angle + remainder(s.angle - c.angle, 2 * .pi) * glide), Float(c.radius + (s.radius - c.radius) * glide), Float(edge + (s.edge - edge) * glide))
                (one.ray, one.heat, one.ink) = (Float(ray(c) + (aim - ray(c)) * wake), Float(0.5 * c.lit * (1 - glide)), Float(c.ink + (1 - c.ink) * glide))
            } else {
                // Only now it can be told: what macOS takes, what copies share, and what was too small until now.
                let e = out(unit((t - 0.12) / 0.6))
                guard e > 0 else { continue }
                (one.angle, one.radius, one.edge) = (Float(s.angle - (1 - e) * 0.9), Float(s.radius * e), Float(s.edge * min(1, e * 1.2)))
                (one.ray, one.ink) = (Float(aim * e), Float(unit((e - 0.5) / 0.5)))
                alpha = unit((e - 0.6) / 0.4)
            }
            let has = !thing.more.isEmpty
            all.append(Shown(id: thing.id, cube: one, wide: s.index.map { l.facts.things[$0].wide } ?? l.groupWide, hasMore: has, alpha: alpha, more: wake))
        }
        for c in end.lost where glide < 0.98 {
            var one = OrbitCube(angle: Float(c.angle), radius: Float(c.radius * (1 - glide)), edge: Float(c.edge * c.come * (1 - glide)), isShut: true, ray: 0.05)
            one.ink = 0
            all.append(Shown(id: Self.old(c.id), cube: one, wide: half(c.id), hasMore: false, alpha: unit(1 - glide * 3) * c.come, more: 0))
        }
        return (growing.core + (l.orbits.core - growing.core) * glide, 0.72 + 0.28 * wake, [0.6 + 4.6 * wake, wake > 0 && wake < 1 ? 0.4 * pow(1 - wake, 1.2) : 0], all)
    }

    func scene(_ eye: OrbitEye, _ plane: Orbits.Plane, _ frame: OrbitFrame) -> (scene: OrbitScene, eye: OrbitEye, names: [OrbitBody.Name]) {
        var now = stand()
        let here = 1 - soft(gone)
        for i in now.all.indices {
            let c = now.all[i].cube, a = Double(c.angle), r = Double(c.radius) * (0.55 + 0.45 * here)
            (now.all[i].cube.at, now.all[i].cube.flat, now.all[i].cube.radius) = (eye.place(a, r, plane), SIMD2<Float>(plane.flat(a, r)), Float(r))
            now.all[i].cube.edge *= Float(here)
        }
        let stops = Orbits.stops(now.all.map { (Double($0.cube.angle), Double($0.cube.radius), Double($0.cube.edge), $0.cube.isShut) }, plane)
        for i in now.all.indices { now.all[i].cube.stop = SIMD4<Float>(stops[i]) }
        var core = OrbitCube(edge: Float(now.core * here), blue: 1)
        (core.number, core.ink) = (facts.number, Float(isStill ? 1 : unit((age - 0.3) / 0.4) * here))
        var names: [OrbitBody.Name] = []
        if !isGoing {
            let right = 2 * frame.middle.x
            func add(_ id: Int?, _ at: SIMD3<Float>, _ edge: Double, _ wide: Double, _ hasMore: Bool, _ alpha: Double, _ more: Double) {
                let o = eye.point(of: at), w = wide + 12
                names.append(.init(id: id, at: CGPoint(x: min(right - w, max(w, o.x)), y: o.y + Orbits.tall * edge * frame.unit + 2), wide: wide, hasMore: hasMore, alpha: alpha, moreAlpha: more))
            }
            add(nil, .zero, now.core, facts.wide, false, 1, 1)
            for s in now.all { add(s.id, s.cube.at, Double(s.cube.edge), s.wide, s.hasMore, s.alpha, s.more) }
        }
        let under = names.filter { $0.alpha > 0.5 }.map { n in let h = OrbitBody.high(n.hasMore); return CGRect(x: n.at.x - n.wide, y: n.at.y - 8, width: 2 * n.wide, height: 2 * h + 8) }
        return (OrbitScene(core: core, cubes: now.all.map(\.cube), star: Float(now.star * here), wave: SIMD2<Float>(now.wave), plane: plane, names: under), eye, names)
    }

    /// What is written in the lids now or in a moment.
    var numbers: [String] { [facts.number] + (end.map { $0.level.numbers } ?? found?.numbers ?? growing.cubes.compactMap { $0.isDone ? number(Int64($0.size)) : nil }) }
    func words(_ id: Int?) -> (name: String, more: String) {
        guard let id else { return (facts.name, "") }
        if id <= OrbitFacts.group - 10_000 { return (id == Self.old(.rest) ? title(.rest) : title(.thing(-10_000 - id)), "") }
        if let end { return end.level.words(id) }
        if id == OrbitFacts.group { return (title(.rest), "") }
        return (title(.thing(id)), items[id].map { Format.size($0.thing.size) } ?? "")
    }
}

/// Where the things of the disk stood the last time (`OrbitHomes`), for the page of the real disk only: a made-up one has nothing to keep.
@MainActor final class OrbitMemory {
    static let shared = OrbitMemory()
    private var place: (support: URL, id: String)?, all = OrbitHomes()

    func open(_ w: Workspace, id: String) {
        guard place == nil else { return }
        let support = w.library.appending(path: "Application Support")
        (place, all) = ((support, id), OrbitHomes.read(in: support, id: id))
    }
    func homes(_ step: Double) -> [String: OrbitHomes.Home] { place == nil ? [:] : all[Int(step.rounded())] }

    /// What has no folder of its own is known by its kind.
    nonisolated static func key(_ kind: DiskNode.Kind) -> String { "+\(kind)" }
    nonisolated static func home(_ i: Int?, _ f: OrbitFacts, _ homes: [String: OrbitHomes.Home]) -> (angle: Double, radius: Double)? {
        let h = i.map { i in f.things[i].places.lazy.compactMap { homes[$0] }.first } ?? homes[OrbitHomes.rest]
        return h.map { ($0.angle, $0.radius) }
    }
    func keep(_ o: Orbits, _ f: OrbitFacts, _ step: Double) {
        guard let place, !o.seats.isEmpty else { return }
        var now: [String: OrbitHomes.Home] = [:]
        for s in o.seats {
            let wide = s.index.map { f.things[$0].wide } ?? 40, hasMore = s.index.map { !f.things[$0].more.isEmpty } ?? false
            let h = OrbitHomes.Home(angle: remainder(s.angle, 2 * .pi), radius: s.radius, edge: s.edge, wide: wide / step + 0.05, high: OrbitBody.high(hasMore) / step)
            // One thing can lie in several folders, and the largest of them changes.
            for p in s.index.map({ f.things[$0].places }) ?? [OrbitHomes.rest] { now[p] = h }
        }
        guard now != homes(step) else { return }
        all[Int(step.rounded())] = now
        let kept = all
        Task.detached(priority: .utility) { kept.save(in: place.support, id: place.id) }
    }
}
