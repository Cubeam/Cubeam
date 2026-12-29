import Foundation
import simd

/// Night falls round the cube, a light stands behind it, some words come out of that light and go back into it, and it is day again.
/// All times are bars of the music (`MusicSound.dawn`). Only counts, and knows nothing of the screen.
public struct CubeDawn: Sendable {
    /// Seconds.
    public static let bar = Double(MusicScore.step * MusicWalk.bar) / MusicScore.rate
    /// Words that are seen from `from` on, leave at `leaves` and are gone at `to`.
    public struct Card: Sendable, Equatable {
        /// Whose they are. The last ones are nobody's.
        public let person: Int?
        public let from: Double, leaves: Double, to: Double
    }

    public private(set) var isRunning = false
    /// The cube and the eye stay where they are, and only light and words change.
    public private(set) var isStill = false
    public private(set) var cards: [Card] = []
    /// How far it is.
    public private(set) var bar = 0.0
    /// The whole picture goes dark for a moment when somebody has ended it early.
    public private(set) var black = 0.0
    /// The night, and what is left of the light of the room.
    public private(set) var dark = 0.0, day = 1.0
    /// The light behind the cube, that on its edges, and that which comes over its upper edge.
    public private(set) var ring = 0.0, rim = 0.0, burst = 0.0
    /// Where that light stands: 0 behind the middle of the cube, 1 on its upper edge.
    public private(set) var rise = 0.0
    /// In radians.
    public private(set) var yaw = 0.0
    /// How strongly the words shine through what is before them.
    public private(set) var through = 0.0
    /// Where the eye is: how many times as far away as always, how high in degrees, and by how many points the picture is lifted in a window of 740.
    public private(set) var way = home
    public static let home = SIMD3(1, 29.5, 0)

    /// The bar with the question, and seconds since somebody has ended it.
    private var question = 8.0, off: Double?, time = 0.0

    public init() {}

    public var isBusy: Bool { isRunning || black > 0 }
    /// The cube shows no slits.
    public var isShut: Bool { isRunning && bar < question + 5.3 }
    /// The words of the page keep away.
    public var isAlone: Bool { isRunning && bar <= question + 5.7 }
    /// Whose words are to be read now.
    public var card: Card? { isRunning ? cards.first { bar >= $0.from && bar < $0.to } : nil }

    // MARK: Its way

    public mutating func begin(_ people: Int, isStill: Bool = false) {
        guard people > 0 else { return }
        self = CubeDawn()
        let n = Double(people), all = (n * (people > 2 ? 2 : 4) / 8).rounded(.up) * 8, room = all / n
        (isRunning, self.isStill, question) = (true, isStill, all)
        cards = (0..<people).map { i in
            let next = (Double(i + 1) * room).rounded()
            return Card(person: i, from: (Double(i) * room).rounded() + (i > 0 ? 0.12 : 1), leaves: next - 0.62, to: next)
        }
        cards.append(Card(person: nil, from: all + 1.7, leaves: all + 4.5, to: all + 5))
        look()
    }
    /// Somebody wants to go on: dark within a fifth of a second, and then the picture that was there before.
    public mutating func end() { if isRunning, off == nil { off = 0 } }
    /// At once.
    public mutating func leave() { self = CubeDawn() }

    /// `now`: seconds since it began, by the clock it follows. Without one it counts for itself.
    public mutating func step(_ dt: Double, now: Double? = nil) {
        guard isRunning else { black = max(0, black - dt / 0.42); return }
        if let gone = off {
            off = gone + dt
            black = min(1, (gone + dt) / 0.2)
            if black >= 1 {
                self = CubeDawn()
                black = 1
                return
            }
        } else { time = now ?? time + dt }
        bar = time / Self.bar
        if bar >= question + 7 { return self = CubeDawn() }
        look()
    }

    private static func soft(_ x: Double) -> Double { let x = min(1, max(0, x)); return x * x * x * (x * (x * 6 - 15) + 10) }
    private static func ease(_ a: Double, _ b: Double, _ t: Double) -> Double { soft((t - a) / (b - a)) }
    private static func bell(_ t: Double, _ at: Double, _ up: Double, _ down: Double) -> Double { t < at ? exp(-pow((t - at) / up, 2)) : exp(-(t - at) / down) }
    private static func swing(_ x: Double) -> Double { let x = min(1, max(0, x)); return x * x * (3 - 2 * x) * 0.35 + x * 0.65 }

    private mutating func look() {
        func ease(_ a: Double, _ b: Double) -> Double { Self.ease(a, b, bar) }
        func bell(_ at: Double, _ up: Double, _ down: Double) -> Double { Self.bell(bar, at, up, down) }
        let q = question, d = q + 1, named = cards.dropLast()
        dark = ease(0, 0.95) * (1 - ease(d + 2.9, d + 5))
        day = 1 - ease(0, 0.95) + 0.10 * ease(d + 0.2, d + 1.6) + 0.90 * ease(d + 2.7, d + 5)
        // What the names have given to the light, the beat with which each of them goes into it, and the three notes that ask.
        let given = named.reduce(0) { $0 + ease($1.to - 0.3, $1.to + 0.35) } / Double(max(1, named.count))
        let beat = named.reduce(0) { $0 + bell($1.to + 0.02, 0.12, 0.4) }
        let ask = [8.0, 11, 14].enumerated().reduce(0) { $0 + (0.22 + 0.13 * Double($1.offset)) * bell(q + $1.element / 16, 0.03, 0.075) }
        let dim = 1 - 0.86 * ease(q - 0.05, q + 0.4) * (1 - ease(d - 0.06, d + 0.05)), out = 1 - ease(d + 2.9, d + 4.7)
        ring = (ease(0.45, 1.8) * (0.42 + 0.4 * given) * dim + 0.34 * beat + 0.55 * ask) * out
        rim = (ease(0.5, 2.2) * (0.55 + 0.45 * given) * dim + 0.35 * beat + 0.5 * ask + 0.8 * ease(d - 0.04, d + 0.3)) * out
        guard !isStill else { return }
        burst = (1.5 * bell(d + 0.03, 0.035, 0.55) + 0.5 * ease(d - 0.03, d + 0.3)) * (1 - ease(d + 2.2, d + 4.2))
        rise = ease(d - 1, d + 0.03) * 0.985 + 0.3 * ease(d, d + 4.2)
        way = Self.along(q, bar)
        yaw = .pi / 180 * (-34 * ease(0, 1.9) + 34 * Self.swing((bar - 1.2) / (d - 1.2)) + 360 * ease(d + 0.1, d + 5.1))
        through = card.map { c in
            0.26 + 0.75 * ease(c.from, c.from + 0.3) * (1 - ease(c.from + 0.6, c.from + 1.9)) + (c.person == nil ? 0 : 0.6 * ease(c.leaves, c.leaves + 0.2))
        } ?? 0
    }

    /// The way of the eye: smooth through all its points, and at rest at both ends.
    private static func along(_ q: Double, _ t: Double) -> SIMD3<Double> {
        let path: [(at: Double, eye: SIMD3<Double>)] = [(0, home), (1.7, [0.84, 11, 96]), (q * 0.5, [0.77, -5, 116]), (q - 0.3, [0.82, -9, 116]), (q + 1.1, [0.93, -8, 112]), (q + 2.7, [1.2, 8, 100]), (q + 4.1, [1.2, 18, 72]), (q + 6.1, home)]
        guard t > 0, let next = path.firstIndex(where: { $0.at >= t }), next > 0 else { return home }
        let a = path[next - 1], b = path[next], h = b.at - a.at, u = (t - a.at) / h
        func slope(_ j: Int) -> SIMD3<Double> { j == 0 || j == path.count - 1 ? .zero : (path[j + 1].eye - path[j - 1].eye) / (path[j + 1].at - path[j - 1].at) }
        let u2 = u * u, u3 = u2 * u
        return (2 * u3 - 3 * u2 + 1) * a.eye + (u3 - 2 * u2 + u) * h * slope(next - 1) + (3 * u2 - 2 * u3) * b.eye + (u3 - u2) * h * slope(next)
    }

    // MARK: The words

    /// A letter, so that each can come and go by itself.
    public struct Letter: Sendable, Equatable {
        /// Which one of the line, the middle of its picture in points, and how large that is.
        public let index: Int, at: SIMD2<Double>, side: Double
        /// How far out of focus it is, and how much of it the cube covers.
        public let blur: Double, behind: Double
        /// Its colour, and how much of it there is.
        public let ink: SIMD4<Double>
    }
    /// A line of words, as it was measured.
    public struct Line: Sendable {
        /// The middle of each letter from the left, in points, and how wide it is altogether. Nothing for a space.
        public let middles: [Double?], width: Double
        public let size: Double
        /// How far it is spread, in parts of its size.
        public let spread: Double
        public init(middles: [Double?], width: Double, size: Double, spread: Double) { (self.middles, self.width, self.size, self.spread) = (middles, width, size, spread) }
    }
    /// The picture of a letter is so many times its size, and its line stands so far from the top of it.
    public static let pad = 1.6, foot = 0.68

    /// `at`: the middle of the line, on which the letters stand. `since` it came and `gone` since it left, in seconds; `sun` is where it goes. The middle letters come first and leave first.
    public static func letters(_ line: Line, at: SIMD2<Double>, since t: Double, gone g: Double, sun: SIMD2<Double>, tone: SIMD3<Double>, isStill: Bool, strength k: Double) -> [Letter] {
        func cut(_ x: Double) -> Double { min(1, max(0, x)) }
        let n = Double(line.middles.count), mid = (n - 1) / 2
        return line.middles.enumerated().compactMap { i, x in
            guard let x else { return nil }
            let far = abs(Double(i) - mid) / max(1, mid), u = isStill ? soft(t / 0.7) : soft((t - far * 0.55) / 1.25), v = isStill ? 0 : cut((g - far * 0.28) / 0.95), e = v * v * v
            let own = SIMD2(at.x + x - line.width / 2 + (Double(i) - mid) * line.spread * line.size * (isStill ? 1 : 0.55 + 0.5 * min(1.4, t / 6)), at.y)
            let z = (1 + 0.10 * (1 - u)) * (1 - 0.86 * e), side = line.size * pad * z, place = own + (sun - own) * e
            let lit = 1 + (isStill ? 0 : 1.7 * sin(.pi * u) * (1 - u) + 2.6 * v * v), much = u * (isStill ? 1 - soft(g / 0.6) : 1) * k * (1 - cut((v - 0.86) / 0.14))
            guard much > 0.003 else { return nil }
            return Letter(index: i, at: place - [0, side * (foot - 0.5)], side: side, blur: isStill ? 0 : 4.6 * (1 - u) + 2.2 * e, behind: cut(v * 4), ink: SIMD4(tone * lit, much))
        }
    }
    /// How much of a line is there while it gives way to the next one.
    public func share(from a: Double, to b: Double) -> Double { 1 - Self.ease(a, b, bar) }
}

/// Who has made Cubeam: `Resources/people.json`.
public struct People: Decodable, Sendable {
    public struct Person: Decodable, Sendable { let name: [String: String], role: [String: String] }
    let people: [Person], last: [String: String]
    /// The way of the light has room for so many. With four the first is read for less than a second: look at it before a fourth is added.
    static let most = 4

    /// Nothing, unless every word is there in every language.
    public init?(_ data: Data) {
        guard let all = try? JSONDecoder().decode(Self.self, from: data), !all.people.isEmpty else { return nil }
        let words = all.people.flatMap { [$0.name, $0.role] } + [all.last]
        guard words.allSatisfy({ w in Language.allCases.allSatisfy { w[$0.rawValue]?.contains { !$0.isWhitespace } == true } }) else { return nil }
        self = all
    }
    public var count: Int { min(Self.most, people.count) }
    /// What somebody does and the name, or the last words.
    public func words(of person: Int?, in language: Language) -> (role: String, name: String) {
        guard let person else { return ("", last[language.rawValue] ?? "") }
        return (people[person].role[language.rawValue] ?? "", people[person].name[language.rawValue] ?? "")
    }
}

/// Presses that follow each other quickly.
public struct QuickPresses: Sendable {
    public static let pause = 0.9
    public private(set) var count = 0
    private var last = -Double.infinity
    public init() {}
    public mutating func press(at time: Double) -> Int {
        count = time - last < Self.pause ? count + 1 : 1
        last = time
        return count
    }
    public mutating func forget() { self = QuickPresses() }
}
