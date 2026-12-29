import CubeamCore
import Foundation
import simd
import Testing

/// How the cube moves under a hand: when its layers turn, that they always come home, and that nobody has to wait for them.
@Suite struct CubeTurnTests {
    private static let layers = (0..<3).flatMap { a in [-1, 1].flatMap { s in [-1, 1].map { LayerTurn(a, s, $0) } } }
    private static let seats = (0..<8).map(CubeTurn.seat)

    /// How far any piece is from its place, turned or moved.
    private func away(_ t: CubeTurn) -> Float {
        Self.seats.map { s in
            let q = t.turn(of: s)
            return max(simd_length(q.act(s - 0.5) - (s - 0.5)), simd_length(q.act([1, 0, 0]) - [1, 0, 0]), simd_length(q.act([0, 1, 0]) - [0, 1, 0]))
        }.max() ?? 0
    }
    private func isHome(_ t: CubeTurn) -> Bool { !t.isBusy && t.now == nil && t.yaw == 0 && t.pitch == 0 && away(t) == 0 }

    // MARK: Walks

    @Test func theWalksAreThoseThatWereChosen() {
        let letters = Array("abcdefghijkl")
        func word(_ w: [LayerTurn]) -> String { String(w.map { letters[$0.axis * 4 + ($0.side > 0 ? 2 : 0) + ($0.way > 0 ? 1 : 0)] }) }
        let made = Self.layers.flatMap { CubeTurn.walks(from: $0) }.map(word)
        #expect(made.count == 240)
        #expect(Set(made) == Set(Self.chosen.split(whereSeparator: \.isWhitespace).map(String.init)))
    }
    @Test(arguments: layers) func everyWalkEndsInTheCubeItBeganWith(_ first: LayerTurn) {
        for walk in CubeTurn.walks(from: first) {
            #expect(walk[0] == first)
            var t = CubeTurn(), widest: Float = 0, seen = 0, last: Float = 0
            t.start(first, way: 1, walk: walk)
            for _ in 0..<600 where t.isRunning {
                t.step(1 / 120)
                if t.isRunning { widest = max(widest, away(t)); seen += t.now == nil ? 0 : 1; last = away(t) }
            }
            // Before the exact place is put back, the turns alone have brought every piece to it.
            #expect(last < 0.001 && widest > 1 && seen > 300, "\(walk)")
            #expect(isHome(t))
            let half = walk[5...].reversed().map { LayerTurn($0.axis, $0.side, -$0.way) }
            #expect(half != Array(walk[..<5]), "played backwards: \(walk)")
        }
    }
    @Test func itTakesThreeAndAHalfSecondsAndLandsOnce() {
        var t = CubeTurn(), time: Float = 0, landings = 0
        t.start(.init(1, 1, 1), way: -1)
        while t.isRunning, time < 10 { t.step(1 / 60); time += 1 / 60; landings += t.takeLanding() ? 1 : 0 }
        #expect((3.2...3.6).contains(time) && landings == 1)
    }
    @Test func aLayerOnlyTurnsWhatLiesInIt() {
        var t = CubeTurn()
        t.start(.init(1, 1, 1), way: 1)
        while t.now == nil { t.step(1 / 60) }
        #expect(Self.seats.filter { t.side(of: $0, along: 1) == 1 } == Self.seats.filter { $0.y == 1 })
    }

    // MARK: The hand

    /// A hand that has moved like this, `points` at each time.
    private func trail(_ points: [(Double, Float, Float)]) -> HandTrail {
        var h = HandTrail(at: [points[0].1, points[0].2], time: points[0].0)
        for p in points.dropFirst() { h.add([p.1, p.2], time: p.0) }
        return h
    }
    private func even(_ far: Float, in time: Double, _ way: SIMD2<Float> = [1, 0]) -> HandTrail {
        let n = max(2, Int(time * 120))
        return trail((0...n).map { i in let s = Float(i) / Float(n) * far; return (Double(i) / Double(n) * time, way.x * s, way.y * s) })
    }
    @Test func onlyAThrowIsAThrow() {
        #expect(!trail([(0, 100, 100), (0.09, 100, 100)]).isThrow, "a press")
        #expect(!trail([(0, 100, 100), (0.02, 103, 99), (0.04, 98, 102), (0.05, 101, 100)]).isThrow, "a hand that trembles")
        #expect(!even(300, in: 1.5).isThrow, "slow")
        #expect(!even(220, in: 0.4).isThrow, "as usual")
        #expect(!even(45, in: 0.03).isThrow, "quick and short")
        let stopped = trail((0...10).map { (Double($0) * 0.01, Float($0) * 25, 0) } + [(0.4, 250, 0)])
        #expect(!stopped.isThrow, "held at the end")
        for way in [SIMD2<Float>(1, 0), [-1, 0], [0, 1], [0, -1]] {
            let h = even(180, in: 0.12, way)
            #expect(h.isThrow && simd_dot(h.end.way, way) > 0)
        }
    }
    @Test func aLongPullKeepsOnlyItsEnd() {
        var h = HandTrail(at: .zero, time: 0)
        for i in 1...10_000 { h.add([Float(i % 100), 0], time: Double(i) / 120) }
        h.add([400, 0], time: 10_001.0 / 120)
        #expect(h.way.x == 400 && h.isThrow)
    }
    @Test func theLayerUnderTheHandGoesWhereItIsPushed() {
        // The front of the upper row, pushed to the right: the upper layer turns to the right about the upright axis.
        #expect(LayerTurn.under(face: 2, out: 1, seat: [0, 1, 1], push: [1, 0.2, 0]) == .init(1, 1, 1))
        #expect(LayerTurn.under(face: 2, out: 1, seat: [0, 0, 1], push: [-1, 0.2, 0]) == .init(1, -1, -1))
        // The same face pushed down: its front comes down, about the axis to the right.
        #expect(LayerTurn.under(face: 2, out: 1, seat: [1, 1, 1], push: [0.1, -1, 0]) == .init(0, 1, 1))
        // Wherever it is touched, the touched place itself moves the way of the push.
        for face in 0..<3 {
            for seat in Self.seats {
                for push in [SIMD3<Float>(1, 0.3, 0.2), [-0.2, 1, 0.1], [0.1, -0.2, -1], [0.3, -1, 0.4]] {
                    let out: Float = seat[face] > 0.5 ? 1 : -1, l = LayerTurn.under(face: face, out: out, seat: seat, push: push)
                    var n = SIMD3<Float>()
                    n[face] = out
                    #expect(l.axis != face && l.side == (seat[l.axis] > 0.5 ? 1 : -1))
                    #expect(simd_dot(simd_cross(CubeTurn.axis(l.axis) * Float(l.way), n), push) > 0)
                }
            }
        }
    }
    @Test func itGivesWayAndComesBack() {
        var t = CubeTurn()
        for _ in 0..<60 { t.pull([200, -120]); t.step(1 / 60) }
        #expect(abs(t.yaw - 0.75 * tanh(200.0 / 260)) < 0.01 && abs(t.pitch + 0.34 * tanh(120.0 / 260)) < 0.01 && t.isBusy && t.isAway)
        t.pull([90_000, 0])
        for _ in 0..<60 { t.step(1 / 60) }
        #expect(t.yaw < 0.76)
        t.drop()
        var time: Float = 0
        while t.isBusy, time < 5 { t.step(1 / 60); time += 1 / 60 }
        #expect(isHome(t) && time < 1.5)
    }
    @Test func aSlowPictureDoesNotThrowItAbout() {
        var t = CubeTurn()
        for _ in 0..<40 { t.pull([400, 400]); t.step(0.05); #expect(abs(t.yaw) < 1.2 && abs(t.pitch) < 0.6) }
        t.drop()
        for _ in 0..<100 { t.step(0.05); #expect(abs(t.yaw) < 1.2) }
        #expect(isHome(t))
    }
    @Test(arguments: [SIMD2<Float>(1, 0), [-1, 0], [0, 1], [0, -1]]) func thrownAnyWayItIsHomeAgain(_ way: SIMD2<Float>) {
        var t = CubeTurn()
        for i in 1...8 { t.pull(way * Float(i) * 22); t.step(1 / 60) }
        t.start(Self.layers.randomElement()!, way: way.x < 0 ? -1 : 1)
        t.pull([500, 0])
        #expect(t.isRunning && !t.isHeld)
        var last = t.yaw
        for _ in 0..<300 where t.isRunning {
            t.step(1 / 60)
            if t.isRunning { #expect(abs(t.yaw - last) < 0.25, "it jumps"); last = t.yaw }
        }
        #expect(isHome(t) && abs(abs(last) - 2 * .pi) < 0.01)
    }

    // MARK: Whoever has something else to do

    @Test(arguments: [0, 0.1, 0.3, 0.45, 0.9, 1.4, 1.62, 2.4, 3.3]) func nobodyWaitsForIt(_ at: Float) {
        for walk in CubeTurn.walks(from: .init(1, 1, 1)) {
            var t = CubeTurn(), time: Float = 0
            for i in 1...8 { t.pull([Float(i) * 22, Float(i) * 9]); t.step(1 / 60) }
            t.start(.init(1, 1, 1), way: 1, walk: walk)
            while time < at { t.step(1 / 240); time += 1 / 240 }
            t.hurry()
            time = 0
            var last = (t.yaw, t.pitch, t)
            while t.isRunning, time < 2 {
                last = (t.yaw, t.pitch, t)
                t.step(1 / 240)
                time += 1 / 240
                if time > 0.02 { t.hurry() }
            }
            #expect(time <= 0.33 && isHome(t))
            // It arrives, and is not put there.
            #expect(abs(last.0 - 2 * .pi * (last.0 / (2 * .pi)).rounded()) < 0.03 && abs(last.1) < 0.03 && away(last.2) < 0.001)
        }
    }
    @Test func hurryLeavesAPulledCubeToItsSpring() {
        var t = CubeTurn()
        for _ in 0..<20 { t.pull([200, 0]); t.step(1 / 60) }
        t.hurry()
        #expect(!t.isHeld && !t.isRunning && t.yaw > 0.3)
    }

    /// Each letter is a layer and a way. The 240 walks as they were tried and approved.
    private static let chosen = """
        aealdjfcfk aedeakbfbj aedidfjbjg aeiedfjfbg aeledjfjck ahaidkgcgj ahdhajbgbk ahdldgkbkf ahihdkgkcj ahlhdgkgbf aiaedgjcjf aidhdjgbgk aidiafbjbg aieidgjgcf aihidjgjbk alahdfkckg aldedkfbfj aldlagbkbf aleldkfkbj alhldfkfcg
        bfbjcledei bfcfbiaeal bfckcelalh bfjfcleldi bfkfceleah bgbkcihdhl bgcgblahai bgcjchiaie bgjgchihae bgkgcihidl bjbgceidih bjcfcieael bjcjbhaiae bjfjcieial bjgjceiedh bkbfchldle bkcgclhahi bkckbealah bkfkchlhde bkgkclhlai
        cfbfcldedi cfbjbeidih cfckbieael cfjfbeiedh cfkfbieial cgbgcidhdl cgbkbhldle cgcjblhahi cgjgblhlai cgkgbhlhde cjbgbihdhl cjbjcedidh cjcfbhiaie cjfjbhihae cjgjbihidl ckbfbledei ckbkchdlde ckcgbelalh ckfkbleldi ckgkbeleah
        deaedjcfck dealafkckg dediakfbfj deieakfkbj deleafkfcg dhahdkcgcj dhaiagjcjf dhdlajgbgk dhihagjgcf dhlhajgjbk diaeajfcfk diaidgcjcf didhafjbjg dieiajfjck dihiafjfbg dlahakgcgj dlaldfckcg dldeagkbkf dlelagkgbf dlhlakgkcj
        eaeihkbgbj eahaejfbfk eahlhbkfkc eaiahkbkgj ealahbkbfc edelhjcgck edhdekfcfj edhihcjfjb edidhcjcfb edldhjcjgk eiaihjbjfk eidihbjbgc eiedhbjgjc eihahjbfbk eihiecfjfb elalhckcgb eldlhkckfj eleahckgkb elhdhkcfcj elhlebfkfc
        fbfkgiahal fbgbfleaei fbgjgaieid fbjbgaiaed fbkbgiaihl fcfjgldhdi fcgcfiedel fcgkgdlela fcjcgldlhi fckcgdldea fjbjgdidha fjcjgidiel fjfbgdihia fjgcgidedl fjgjfaeied fkbkglalei fkckgalahd fkfcgalhld fkgbglaeai fkgkfdelea
        gbfbgihahl gbfkfalhld gbgjflaeai gbjbflalei gbkbfalahd gcfcglhdhi gcfjfdihia gcgkfidedl gcjcfdidha gckcfidiel gjbjfiaihl gjcjfaiaed gjfbfiahal gjfjgdhiha gjgcfaieid gkbkfdldea gkckfldlhi gkfcfldhdi gkfkgahlhd gkgbfdlela
        haeahkgbgj haeiebjgjc hahlejbfbk haiaebjbgc halaejbjfk hdedhjgcgk hdeleckgkb hdhiekcfcj hdidekckfj hdldeckcgb hiaiecjcfb hidiejcjgk hiedejcgck hieihbgjgc hihaecjfjb hlalekbkgj hldlebkbfc hleaekbgbj hlelhcgkgb hlhdebkfkc
        iaealbfbjc iahalfbfkg iaihlfbkbg ialaigjbjf ialelbfjfc idedlgcgkf idhdlcgcjb idielgckcf idldifjcjg idlhlcgjgb ieaelcfckb iedelfcfjg ieialcfkfb ieldlfcjcg ieleibjfjc ihahlgbgjf ihdhlbgbkc ihidlbgkgc ihlalgbjbf ihlhicjgjb
        jbfbkhahle jbgbkahaid jbjfkhalae jbkbjeiaih jbkgkahihd jcfckdedia jcgckedelh jcjgkedldh jckcjhidie jckfkdeiea jfbfkeaeih jfcfkaeald jfjckaeled jfkbkeaiah jfkfjdieia jgbgkdhdla jgcgkhdhie jgjbkdhlha jgkckhdide jgkgjaihid
        kbfbjaeald kbgbjeaeih kbjbkhlale kbjfjaeled kbkgjeaiah kcfcjhdhie kcgcjdhdla kcjckeldlh kcjgjdhlha kckfjhdide kfbfjdedia kfcfjedelh kfjcjedldh kfjfkaleld kfkbjdeiea kgbgjhahle kgcgjahaid kgjbjhalae kgjgkdlhla kgkcjahihd
        laeaigbgjf lahaibgbkc laialfkbkg laihibgkgc laleigbjbf ldedicfckb ldhdifcfjg ldidlgkckf ldieicfkfb ldlhifcjcg leaeifbfkg ledeibfbjc leiaifbkbg leielckfkb leldibfjfc lhahicgcjb lhdhigcgkf lhidigckcf lhihlbkgkc lhlaicgjgb
        """
}
