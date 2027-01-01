import CoreGraphics
import Foundation
import simd

/// The times and places of the intro: a drop of light wakes the edges of the open windows, the glass of the screen parts into seven plates, they become the cube,
/// the cube opens, and the whole draws together into the window of the app.
/// Times are bars of its music, 32/15 of a second. The screen is 10 high, and the cube 4 wide.
enum IntroFilm {
    typealias V3 = SIMD3<Double>
    static let bar = 32.0 / 15
    /// The glass begins to part, the cube is whole, the light begins to climb over the window, it has reached the top.
    static let parts = 3.25, whole = parts + 3.25, climbs = parts + 4.9, over = climbs + 0.62
    /// Where the cube stands whole on the dark glass, and where the most has to be drawn.
    static let calm = 7.3, heaviest = 3.5

    /// Where all of it is seen. Points, and the middle of the screen is 0 with up as plus.
    struct Place: Equatable {
        /// How high the screen is, and how wide for its height.
        var tall = 1200.0, aspect = 1.6
        var window = CGSize(width: 1120, height: 740), middle = CGPoint.zero, corner = 16.0

        init() {}
        init(screen: CGRect, window w: CGRect, corner: Double) {
            (tall, aspect, window, self.corner) = (screen.height, screen.width / screen.height, w.size, corner)
            middle = CGPoint(x: w.midX - screen.midX, y: w.midY - screen.midY)
        }
        /// As `CubeCamera` has it: how far the eye is from a cube of 4, and how much higher than the middle of the window that stands.
        var far: Double { 2 * 6.9 / 2 / tan(12 * deg) * max(1, 1.24 * window.height / window.width) }
        var up: Double { window.height < 700 ? 12 : 14 }
    }
    private static let deg = Double.pi / 180

    static func cl(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { max(a, min(b, x)) }
    static func sm(_ x: Double) -> Double { let x = cl(x); return x * x * (3 - 2 * x) }
    static func s5(_ x: Double) -> Double { let x = cl(x); return x * x * x * (x * (x * 6 - 15) + 10) }
    static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

    /// One moment of it.
    struct Moment {
        /// The eye: where it stands, what it looks at, and its three directions.
        var eye = V3(), aim = V3(), ahead = V3(), right = V3(), up = V3()
        /// How far the screen has become the window, 0...1, how much smaller everything is for that, and how far the cube stands as in the app.
        var window = 0.0, zoom = 1.0, rest = 0.0
        var isCube = false, hop = 0.0, round = 0.0, gap = 0.0
        /// The light along the lanes, in the joints, between the halves, behind the cube and around everything bright, and how far it has climbed.
        var run = 0.0, joint = 0.0, seam = 0.0, glow = 0.0, bloom = 0.0, climb = 0.0
        /// The burst, how far its wave has run in heights of the screen, and how strong that is.
        var burst = 0.0, wave = -1.0, waves = 0.0
        /// How dark the glass is, how much of the plates is there, and how much of the room the cube mirrors.
        var dark = 0.0, plates = 0.0, mirrors = 0.0
    }
    static func at(_ time: Double, _ place: Place) -> Moment {
        var m = Moment()
        let b = time - parts, after = max(0, time - whole), done = s5((b - 1.7) / 1.25), climb = 29.5 * deg * s5((b - 1.55) / 1.6), burst = burst(b)
        m.window = s5((b - 4.15) / 0.95)
        m.zoom = mix(1, place.window.height / place.tall, m.window)
        m.rest = s5((b - 4.2) / 0.75)
        m.climb = cl((time - climbs) / (over - climbs))
        let near = mix(5 / tan(12 * deg), 20.5, s5((b - 1.5) / 1.55)) - 0.7 * sm((b - 2.5) / 0.8) * (1 - sm(after / 0.9)) + 2.6 * sm((b - 1) / 0.8) * (1 - sm((b - 2.3) / 0.95))
        let far = near + (place.far - 20.5) * m.window - 0.9 * burst
        m.aim = V3(0, -0.05 * done * (1 - m.window), -2.8284 * done)
        m.eye = m.aim + V3(0, sin(climb) * far, cos(climb) * far)
        m.ahead = simd_normalize(m.aim - m.eye)
        m.right = simd_normalize(simd_cross(m.ahead, V3(0, 1, 0)))
        m.up = simd_cross(m.right, m.ahead)
        m.isCube = time >= whole
        m.hop = m.isCube ? -0.055 * exp(-after * 4) * sin(after * 11) : 0
        m.round = m.isCube ? 0.03 + 0.97 * sm(after / 0.40) : sm((b - 1.05) / 0.4)
        // The blow drives the pieces a little apart at once, and then they open as in the app.
        m.gap = m.isCube ? mix(0.24 * (1 - exp(-after * 26)), 1, s5((after - 0.40) / 0.42)) : 0
        m.burst = burst
        if m.isCube { (m.wave, m.waves) = (1.3 * (1 - exp(-after * 2.9)), 1 - sm((after - 0.50) / 0.40)) }
        m.run = 12 * pow(cl((b - 0.10) / 0.95), 1.25)
        m.joint = joint(b)
        m.seam = m.isCube ? 1.25 * (1 - m.rest) + 2.4 * burst + 0.9 * beat(b) : 0
        m.glow = 0.05 * done + 0.75 * burst + 0.10 * beat(b) + 0.12 * sm((after - 0.45) / 0.4) * (1 - m.window)
        m.bloom = (0.9 + 0.12 * burst) * sm((time - 0.6) / 0.3) * (1 - 0.35 * (1 - breath(b)))
        m.dark = 0.94 * s5((b - 1.0) / 1.5) + 0.06 * sm((b - 4.05) / 0.2)
        m.plates = sm((b + 0.5) / 0.9)
        m.mirrors = sm((b - 1.0) / 0.5)
        return m
    }

    /// With the entry of the tune all light bursts out of the cube: nothing before it, all of it within a twentieth of a second, and then it goes slowly.
    private static func burst(_ b: Double) -> Double { let x = b - 3.25; return x <= 0 ? 0 : (1 - exp(-x * 80)) * exp(-x * 2.3) * 1.1 * (1 - sm((x - 1.1) / 0.5)) }
    /// A breath before that everything grows dim.
    private static func breath(_ b: Double) -> Double { 1 - 0.72 * sm((b - 2.97) / 0.2) * (1 - sm((b - 3.25) / 0.05)) }
    /// The second bar of it begins as the glass starts to draw together, and only the light within the cube answers.
    private static func beat(_ b: Double) -> Double { let x = b - 4.25; return x <= 0 ? 0 : (1 - exp(-x * 60)) * exp(-x * 3) * 1.2 * (1 - sm((x - 0.25) / 0.4)) }
    private static func joint(_ b: Double) -> Double { (1.05 * s5((b - 2.45) / 0.75) * breath(b) + 2.9 * burst(b)) * (1 - sm((b - 3.55) / 0.55)) }

    /// From the farthest to the nearest: column and row on the screen, its corner of the cube, where it waits, when it is home, and whether it is cut in two.
    static let plates: [(column: Int, row: Int, at: V3, wait: V3, home: Double, isCut: Bool)] = [
        (0, 1, V3(-1, -1, 1), V3(-2.5, -0.95, 0.2), 2.5, true), (2, 1, V3(1, -1, -1), V3(2.5, -0.95, 0.2), 2.5, true),
        (1, 1, V3(-1, 1, -1), V3(0, 0, 0.9), 2.25, false),
        (0, 0, V3(-1, 1, 1), V3(-3.0, 1.0, 0.1), 3, true), (2, 0, V3(1, 1, -1), V3(3.0, 1.0, 0.1), 3, true),
        (1, 2, V3(1, -1, 1), V3(0, -1.35, 1.2), 2.75, false), (1, 0, V3(1, 1, 1), V3(0, 2.25, 0.3), 3.25, false),
    ]
    /// Each as `Plate` in the shader has it.
    static func plates(_ time: Double, _ aspect: Double) -> [Double] {
        let b = time - parts, middle = V3(0, 0, -2.8284 * s5((b - 1.7) / 1.25)), w = 10 * aspect, k = 0.5.squareRoot()
        var all: [Double] = []
        for (i, p) in plates.enumerated() {
            let isMiddle = p.column == 1, row = Double(p.row)
            let from = V3(Double(p.column - 1) * w / 3, isMiddle ? (1 - row) * 10 / 3 : 2.5 - 5 * row, 0), half = V3(w / 6, isMiddle ? 5.0 / 3 : 2.5, 0.03)
            // On its way, and then home. The last one takes a little less.
            let e = s5((b - 0.80 - 0.05 * Double(6 - i) / 6) / 1.25), way = i == 6 ? 0.8 : 1, home = sm((b - p.home + way) / way), sway = 0.07 * e * (1 - home) * sin(b * 3.1 + Double(i) * 1.7)
            let turn = (p.column == 2 ? 1 : -1) * Double.pi / 4 * s5((b - 1) / 1.15), c = cos(turn), s = sin(turn)
            let to = V3((p.at.x - p.at.z) * k, p.at.y + sway, (p.at.x + p.at.z) * k) + middle + p.wait * (1 - home), at = from + (to - from) * e + V3(0, 0, 0.55 * sin(.pi * e))
            let thick = mix(half.z, 1, pow(e, 1.6)), hard = sm((b - p.home + way * 1.05) / (way * 0.6))
            all += [c, 0, -s, 0, 0, 1, 0, 0, s, 0, c, 0, at.x, at.y, at.z, 1]
            all += [mix(half.x, 1, e), mix(half.y, 1, e), thick, mix(min(thick * 0.9, 0.07), 0.004, sm((home - 0.6) / 0.4))]
            all += [hard, max(sm((b - 0.10) / 0.3) * mix(1, 0.5, sm((b - 1) / 0.6)) * (1 - sm((b - 2.3) / 0.6)), joint(b)), e, home]
            all += [p.isCut ? 1 : 0, sm((b - 0.2) / 0.8) * (1 - hard), 0, 0]
        }
        return all
    }

    /// What the cube is made of: three whole pieces and a plain one, four in two halves, and the apps on theirs. Each as `Piece` in the shader has it.
    static let pieces: [Float] = {
        var all: [Float] = []
        func add(_ at: SIMD3<Float>, _ half: SIMD3<Float>, round: Float = 0.045, isHalf: Bool = false, to: SIMD3<Float>, late: Float) {
            all += [at.x, at.y, at.z, round, half.x, half.y, half.z, isHalf ? 1 : 0, to.x, to.y, to.z, late]
        }
        let far: Float = 0.564
        for (x, y, late): (Float, Float, Float) in [(-1, -1, 0), (-1, 1, 0.3), (1, 1, 0), (1, -1, 0.2)] { add([x / 2, y / 2, x / 2], [0.5, 0.5, 0.5], to: [x * far, y > 0 ? 0.675 : -0.676, x * far], late: late) }
        for (x, y, to, late): (Float, Float, Float, Float) in [(-1, 0.25, 0.358, 0.5), (-1, 0.75, 0.993, 0.5), (1, 0.25, 0.381, 0.5), (1, 0.75, 0.993, 0.5), (-1, -0.75, -0.926, 0.8), (-1, -0.25, -0.27, 0.8), (1, -0.75, -0.926, 0.8), (1, -0.25, -0.318, 0.8)] {
            add([x / 2, y, -x / 2], [0.5, 0.25, 0.5], isHalf: true, to: [x * far, to, -x * far], late: late)
        }
        for (x, y, out): (Float, Float, Float) in [(0.5, -0.5, 1.114), (0.79, -0.5, 1.101), (0.5, -0.21, 1.093), (0.21, -0.5, 1.084), (0.5, -0.79, 1.077), (0.79, -0.21, 1.071), (0.21, -0.21, 1.066), (0.21, -0.79, 1.061), (0.79, -0.79, 1.053)] {
            add([x, y, 0.94], [0.125, 0.125, 0.06], round: 0.035, to: [x + 0.064, y - 0.176, out], late: 1)
            add([0.94, y, x], [0.06, 0.125, 0.125], round: 0.035, to: [out, y - 0.176, x + 0.064], late: 1)
        }
        return all
    }()
}
