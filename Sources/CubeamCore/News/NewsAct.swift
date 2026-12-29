import simd

/// How the cube of the update page stands: turned, lifted, opened, and how much light there is between its pieces.
public struct NewsPose: Equatable, Sendable {
    /// A piece that has left its place: how far, and how it is turned about x and z.
    public struct Out: Equatable, Sendable {
        public var at = SIMD3<Float>(), turn = SIMD2<Float>()
        /// The light between the pieces stays behind.
        public var lit: Float { max(0, 1 - 1.5 * simd_length(at)) }
    }
    /// About the upright, sideways, and towards the eye.
    public var yaw: Float = 0, pitch: Float = 0, roll: Float = 0
    public var up: Float = 0
    /// Between all pieces, and how much higher the upper four stand.
    public var gap: Float = 0.07, top: Float = 0
    /// How strong the light is, up to which height it stands, and where a bright line passes over it: from -1 to 1 lies the cube, 9 is nowhere.
    public var light: Float = 0.8, level: Float = 1.2, scan: Float = 9
    public var agents = Out(), large = Out()
    public init() {}

    /// What `other` adds to the cube at rest, on top of this.
    func adding(_ other: NewsPose) -> NewsPose {
        let rest = NewsPose()
        var p = self
        p.yaw += other.yaw; p.pitch += other.pitch; p.roll += other.roll; p.up += other.up; p.top += other.top
        p.gap += other.gap - rest.gap
        p.light += other.light - rest.light
        (p.agents, p.large) = (other.agents, other.large)
        return p
    }
    /// On the way to `other`: 0 is here, 1 is there. Whole turns do not count.
    func mixed(_ other: NewsPose, _ k: Float) -> NewsPose {
        func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * k }
        func turned(_ x: Float) -> Float { x - 2 * .pi * (x / (2 * .pi)).rounded() }
        func mix(_ a: Out, _ b: Out) -> Out { Out(at: a.at + (b.at - a.at) * k, turn: a.turn + (b.turn - a.turn) * k) }
        var p = other
        p.yaw = mix(turned(yaw), turned(other.yaw))
        p.pitch = mix(pitch, other.pitch); p.roll = mix(roll, other.roll); p.up = mix(up, other.up)
        p.gap = mix(gap, other.gap); p.top = mix(top, other.top)
        p.light = mix(light, other.light); p.level = mix(level, other.level)
        p.agents = mix(agents, other.agents); p.large = mix(large, other.large)
        return p
    }
}

/// What the cube does with a joke. Every act begins and ends in the resting cube, so any of them can follow any other.
public enum NewsAct: String, CaseIterable, Sendable {
    /// A piece slips out and is caught at the last moment; the cube dozes off and wakes with a start; a button is pressed again and again; it looks round and finds the way.
    case caught, waits, presses, seeks
    /// A piece walks home; three waves of a loudspeaker; the lid goes up; one quick turn; and for every other sign an idea.
    case home, calls, finds, dashes, idea

    /// The sign in the notes chooses the act.
    public init(_ sign: Character) {
        self = switch sign.unicodeScalars.first {
        case "🛟": .caught
        case "⏳", "⌛": .waits
        case "👆": .presses
        case "🧭": .seeks
        case "🏠": .home
        case "📣": .calls
        case "🔍", "🔎": .finds
        case "⚡", "🚀": .dashes
        default: .idea
        }
    }

    /// In seconds.
    public var long: Float {
        switch self {
        case .caught: 2.1
        case .waits: 2.9
        case .presses: 1.75
        case .seeks: 2.5
        case .home: 2.4
        case .calls, .finds: 1.9
        case .dashes, .idea: 1.5
        }
    }

    /// The pose so many seconds after it began.
    public func pose(_ t: Float) -> NewsPose {
        var p = NewsPose()
        switch self {
        case .caught:
            let back = Self.from(t, 1.05, 1.75), out = Self.from(t, 0, 0.35) * (1 - Self.from(t, 1.45, 1.8)), drop = pow(Self.clamp((t - 0.3) / 0.42), 2) * (1 - back)
            p.agents = .init(at: [1.08 * out, -1.05 * drop - Self.ring(t, 0.72, 0.09, 24, 8) * (1 - back), 0], turn: [0, -0.55 * drop])
            p.light += 0.5 * Self.hill(t, 0.6, 0.76, 1.2, 1.9)
            p.roll = -0.05 * Self.hill(t, 0.05, 0.4, 0.7, 0.85) + Self.ring(t, 1.8, 0.02)
        case .waits:
            let doze = 0.13 * Self.from(t, 0.1, 0.75) - 0.07 * Self.from(t, 0.85, 1) + 0.24 * Self.from(t, 1.05, 1.95), sleeps = 1 - Self.from(t, 2.02, 2.14)
            p.roll = doze * sleeps - Self.ring(t, 2.12, 0.09, 22, 6.5)
            p.up = -0.08 * Self.from(t, 0.1, 1.9) * sleeps + 0.09 * Self.hill(t, 2.02, 2.12, 2.14, 2.34)
            p.light += -0.7 * Self.from(t, 0.2, 1.8) * sleeps + 0.45 * Self.hill(t, 2.02, 2.14, 2.2, 2.8)
        case .presses:
            let down = [0.42, 0.78, 1.08, 1.3].map { Self.hill(t, $0 - 0.09, $0, $0 + 0.03, $0 + 0.15) }.max() ?? 0
            p.top = 0.26 * Self.from(t, 0, 0.24) * (1 - Self.from(t, 1.4, 1.52)) * (1 - down)
            p.up = -0.05 * down
            p.light += 0.4 * Self.hill(t, 0, 0.24, 1.42, 1.7) * (1 - down)
        case .seeks:
            p.yaw = 0.72 * Self.from(t, 0.05, 0.42) - 1.42 * Self.from(t, 0.68, 1.12) + 1.08 * Self.from(t, 1.34, 1.66) - 0.38 * Self.from(t, 1.84, 2.2)
            p.pitch = 0.07 * Self.hill(t, 0.1, 0.5, 1.7, 2.1)
            p.light += -0.3 * Self.hill(t, 0.1, 0.4, 1.7, 1.85) + 0.45 * Self.hill(t, 1.86, 2.1, 2.15, 2.5)
        case .home:
            let steps: [Float] = [0.72, 1.04, 1.36], way = steps.reduce(0) { $0 + Self.from(t, $1, $1 + 0.24) } / 3
            let hop = steps.reduce(0) { $0 + sin(.pi * Self.clamp((t - $1) / 0.24)) }
            p.large.at = [0, 0.13 * hop * (1 - Self.from(t, 1.36, 1.42)), 1.35 * Self.from(t, 0, 0.45) * (1 - way)]
            p.light += 0.35 * Self.hill(t, 0.2, 0.5, 1.6, 2.2)
            p.roll = Self.ring(t, 1.62, 0.022)
        case .calls:
            let wave = [(0.1, 0.45), (0.5, 0.7), (0.92, 1)].reduce(Float(0)) { $0 + $1.1 * Self.hill(t, $1.0, $1.0 + 0.09, $1.0 + 0.1, $1.0 + 0.42) }
            p.gap += 0.2 * wave
            p.light += 0.5 * wave
        case .finds:
            let open = Self.hill(t, 0.05, 0.5, 1.2, 1.55)
            p.top = 0.55 * open
            p.pitch = 0.16 * open
            p.light += 0.4 * open
            p.roll = 0.05 * sin(Self.clamp((t - 0.5) / 0.7) * .pi * 2) * open + Self.ring(t, 1.55, 0.018)
        case .dashes:
            p.yaw = -0.24 * Self.from(t, 0, 0.28) + (.pi * 2 + 0.24) * (1 - pow(1 - Self.clamp((t - 0.3) / 0.72), 3)) + Self.ring(t, 1, 0.03, 20, 8)
            p.light += 0.4 * Self.hill(t, 0.28, 0.45, 0.7, 1.2)
        case .idea:
            let s = Self.hill(t, 0.1, 0.32, 0.55, 1.3)
            p.gap += 0.07 * s
            p.light += 0.6 * s
            p.up = 0.06 * s
        }
        return p
    }

    private static func clamp(_ x: Float) -> Float { max(0, min(1, x)) }
    static func smooth(_ x: Float) -> Float { let x = clamp(x); return x * x * (3 - 2 * x) }
    /// 0 before `a`, 1 after `b`.
    private static func from(_ t: Float, _ a: Float, _ b: Float) -> Float { smooth((t - a) / (b - a)) }
    /// Rises from `a`, stands, is gone at `d`.
    private static func hill(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float { from(t, a, b) * (1 - from(t, c, d)) }
    /// A knock that rings out.
    private static func ring(_ t: Float, _ at: Float, _ size: Float, _ pace: Float = 26, _ fade: Float = 7) -> Float { t < at ? 0 : size * sin((t - at) * pace) * exp(-(t - at) * fade) }
}
