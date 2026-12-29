import CubeamCore
import Foundation
import simd
import Testing

/// The page of a new version: what its lines say, and what the cube does with them.
@Suite struct NewsTests {
    // MARK: Lines

    @Test func aLineNamesWhoAskedForIt() throws {
        let line = NewsLine("Tekşiriş borişi körinadi ⏳ Bobur kutib çarçagandi"), who = try #require(line.who)
        #expect(line.fact == "Tekşiriş borişi körinadi")
        #expect((who.sign, who.name, who.joke) == ("⏳", "Bobur", "kutib çarçagandi"))
        #expect(who.act == .waits)
        #expect(line.spoken == "Tekşiriş borişi körinadi, Bobur kutib çarçagandi")
    }
    @Test func aNameOfTwoWordsStaysWhole() {
        #expect(NewsLine("Panel oçiladi ⚡ Abdurahmon\u{A0}Aliyev şoşib turgandi").who?.name == "Abdurahmon\u{A0}Aliyev")
    }
    @Test(arguments: ["Kub 2 barobar kam quvvat sarflaydi", "🛟 Bobur ularni qutqardi", "Panel darhol oçiladi ⚡", "0.21.0 (3 # 5) * ©"])
    func aLineWithNobodyToNameIsLeftAsItIs(_ text: String) {
        #expect(NewsLine(text).fact == text && NewsLine(text).who == nil)
    }
    @Test func thoseWhoAreNamedComeFirst() {
        let list = NewsLine.list(["Bir", "Ikki 🔍 Ali topdi", "", "Uç", "Tört ❤️ Vali"])
        #expect(list.map(\.fact) == ["Ikki", "Tört", "Bir", "Uç"])
        #expect(list[1].who?.joke == "" && list[1].who?.act == .idea)
    }
    @Test func aSignOfAnySkinPlaysTheSame() {
        #expect(NewsAct("👆🏽") == .presses && NewsAct("⚡️") == .dashes && NewsAct("🎈") == .idea)
    }

    // MARK: Acts

    @Test(arguments: NewsAct.allCases) func anActBeginsAndEndsAtRest(_ act: NewsAct) {
        for t in [0, act.long] {
            let p = act.pose(t), rest = NewsPose(), whole = 2 * Float.pi, yaw = p.yaw - whole * (p.yaw / whole).rounded()
            let off = [yaw, p.pitch, p.roll, p.up, p.top, p.gap - rest.gap, p.light - rest.light, p.agents.at.x, p.agents.at.y, p.agents.turn.y, p.large.at.y, p.large.at.z]
            #expect(off.allSatisfy { abs($0) < 0.012 }, "\(act) at \(t): \(off)")
        }
        // Nothing jumps on the way.
        var last = act.pose(0)
        for i in 1...Int(act.long * 120) {
            let p = act.pose(Float(i) / 120)
            #expect(abs(p.yaw - last.yaw) < 0.24 && abs(p.top - last.top) < 0.07 && abs(p.agents.at.y - last.agents.at.y) < 0.08 && abs(p.light - last.light) < 0.12, "\(act) at \(i)")
            last = p
        }
    }

    // MARK: The show

    /// Lets it run until nothing moves any more. Gives back the rows that were lit, in their order, and the seconds it took.
    private func run(_ show: inout NewsShow, most: Float = 60) -> (rows: [Int], time: Float) {
        var rows: [Int] = [], time: Float = 0
        while time < most {
            time += 1 / 60
            let moves = show.step(1 / 60)
            if let lit = show.lit, rows.last != lit { rows.append(lit) }
            if !moves { break }
        }
        return (rows, time)
    }
    private func step(_ show: inout NewsShow, done: Double = 0) -> Bool { show.step(1 / 60, done: done) }
    private let six: [NewsAct?] = [.caught, .waits, .presses, .seeks, .home, .calls, nil, nil]

    @Test func allJokesPlayOnceAndThenItRests() {
        var show = NewsShow()
        show.begin(six, plays: true)
        let ran = run(&show)
        #expect(ran.rows == [0, 1, 2, 3, 4, 5])
        #expect(ran.time > 12 && ran.time < 14)
        #expect(show.pose == NewsPose() && show.lit == nil)
        // The same version again: nothing by itself.
        show.begin(six, plays: false)
        let again = run(&show)
        #expect(again.rows.isEmpty)
    }
    @Test func aRowPointedAtPlaysAndTheRestStaysSilent() {
        var show = NewsShow()
        show.begin(six, plays: true)
        for _ in 0..<90 { _ = show.step(1 / 60) }
        #expect(show.lit == 0)
        show.hold(4)
        let ran = run(&show)
        #expect(ran.rows == [0, 4])
        #expect(show.lit == 4, "it stays lit as long as somebody points at it")
        show.hold(nil)
        #expect(show.lit == nil)
        // Plain lines have nothing to play.
        show.hold(6)
        let moves = step(&show)
        #expect(!moves && show.lit == nil)
    }
    @Test func aPointerPassingOverStartsNothing() {
        var show = NewsShow()
        show.begin(six, plays: false)
        for row in 0..<6 { show.hold(row); _ = show.step(0.03) }
        show.hold(nil)
        let ran = run(&show)
        #expect(ran.rows.isEmpty)
    }
    @Test func nothingJumpsWhenAnActIsCutShort() {
        var show = NewsShow()
        show.begin(six, plays: false)
        show.press(3)
        for _ in 0..<40 { _ = show.step(1 / 60) }
        var last = show.pose
        #expect(abs(last.yaw) > 0.3)
        show.hold(0)
        for _ in 0..<60 {
            _ = show.step(1 / 60)
            #expect(abs(show.pose.yaw - last.yaw) < 0.1 && abs(show.pose.light - last.light) < 0.1)
            last = show.pose
        }
        show.enter(.loading)
        _ = show.step(1 / 60)
        #expect(simd_distance(show.pose.agents.at, last.agents.at) < 0.1)
    }
    @Test func theLightRisesWithTheBytes() {
        var show = NewsShow()
        show.enter(.loading)
        func settle(_ done: Double) -> Float {
            for _ in 0..<600 { if !show.step(1 / 60, done: done) { break } }
            return show.pose.level
        }
        let levels = [settle(0), settle(0.5), settle(1)]
        #expect(zip(levels, [-1.04, 0.01, 1.06]).allSatisfy { abs($0 - $1) < 0.01 }, "\(levels)")
        let moves = step(&show, done: 1)
        #expect(!moves, "nothing is drawn while nothing comes")
        show.enter(.failed)
        let ran = run(&show)
        #expect(ran.time < 3 && show.pose.level == -1.1)
        show.enter(.news)
        _ = run(&show)
        #expect(show.pose == NewsPose())
    }
    @Test func theCubeShutsAndTurnsOnceBeforeTheRestart() {
        var show = NewsShow()
        show.enter(.checking)
        for _ in 0..<60 { _ = step(&show) }
        show.enter(.installing)
        let ran = run(&show)
        #expect(ran.time < NewsShow.turned + 0.1)
        #expect(show.pose.gap == 0 && abs(show.pose.yaw - 2 * .pi) < 0.001)
    }
    @Test func withLessMotionOnlyTheRowIsLit() {
        var show = NewsShow()
        show.isStill = true
        show.begin(six, plays: true)
        var moves = [step(&show)]
        #expect(show.lit == nil)
        show.hold(2)
        moves.append(step(&show))
        #expect(show.lit == 2 && show.pose == NewsPose())
        show.enter(.loading)
        _ = step(&show, done: 1)
        moves.append(step(&show, done: 1))
        #expect(!moves.contains(true) && abs(show.pose.level - 1.06) < 0.001)
    }

    @Test func aLostConnectionIsKnownInsideAnotherError() {
        let lost = NSError(domain: NSURLErrorDomain, code: NSURLErrorNetworkConnectionLost), refused = NSError(domain: NSURLErrorDomain, code: NSURLErrorBadServerResponse)
        func wrapped(_ e: NSError) -> NSError { NSError(domain: "SUSparkleErrorDomain", code: 2001, userInfo: [NSUnderlyingErrorKey: e]) }
        #expect(lost.isLostConnection && wrapped(lost).isLostConnection && wrapped(wrapped(lost)).isLostConnection)
        #expect(!wrapped(refused).isLostConnection && !NSError(domain: "SUSparkleErrorDomain", code: 3001).isLostConnection)
    }
}
