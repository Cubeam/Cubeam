@testable import CubeamCore
import Foundation
import simd
import Testing

/// The light behind the cube: that it goes the way that was agreed on, that anybody can end it, and that afterwards everything is as it was.
@Suite struct CubeDawnTests {
    private func isHome(_ d: CubeDawn) -> Bool {
        !d.isBusy && d.dark == 0 && d.day == 1 && d.ring == 0 && d.rim == 0 && d.burst == 0 && d.rise == 0 && d.yaw == 0 && d.through == 0 && d.way == CubeDawn.home && !d.isShut && d.card == nil && !d.isAlone
    }

    @Test(arguments: agreed) func goesTheWayThatWasAgreedOn(_ line: String) {
        let want = line.split(separator: " ").compactMap { Double($0) }
        var d = CubeDawn()
        d.begin(2)
        d.step(0, now: want[0] * CubeDawn.bar)
        let have = [d.dark, d.day, d.ring, d.rim, d.burst, d.rise, d.yaw, d.way.x, d.way.y, d.way.z, d.through, d.isShut ? 1 : 0]
        #expect(want.count == 13)
        #expect(zip(have, want.dropFirst()).allSatisfy { abs($0 - $1) <= 0.0001 }, "\(have)")
    }
    @Test func everybodyHasTimeToBeRead() {
        func cards(_ n: Int) -> [[Double]] { var d = CubeDawn(); d.begin(n); return d.cards.map { [$0.from, $0.leaves, $0.to] } }
        let last = [9.7, 12.5, 13]
        #expect(cards(1) == [[1, 7.38, 8], last])
        #expect(cards(2) == [[1, 3.38, 4], [4.12, 7.38, 8], last])
        #expect(cards(3) == [[1, 2.38, 3], [3.12, 4.38, 5], [5.12, 7.38, 8], last])
        #expect(cards(4).count == 5)
        #expect(cards(0).isEmpty)
    }
    @Test func itEndsByItself() {
        var d = CubeDawn(), time = 0.0, seen: [Int?] = [], alone = 0.0
        d.begin(2)
        while d.isBusy, time < 60 {
            d.step(1 / 60)
            time += 1 / 60
            alone += d.isAlone ? 1 / 60 : 0
            if let c = d.card, seen.last != .some(c.person) { seen.append(c.person) }
        }
        #expect((31.9...32.1).contains(time) && seen == [0, 1, nil] && isHome(d))
        // The words of the page come back while it is getting light.
        #expect(alone > 29 && alone < 29.5)
    }
    @Test(arguments: [0.1, 1.5, 3, 7.9, 12, 18.5, 19.3, 23, 28]) func nobodyHasToWaitForIt(_ at: Double) {
        var d = CubeDawn(), time = 0.0
        d.begin(2)
        d.step(0, now: at)
        d.end()
        while d.isBusy, time < 5 { d.step(1 / 240, now: at + time); time += 1 / 240 }
        #expect(time <= 0.63 && isHome(d), "\(time) s")
    }
    @Test func itNeverJumps() {
        var d = CubeDawn(), old: [Double]?
        d.begin(2)
        for i in 0..<1920 {
            d.step(0, now: Double(i) / 60)
            let now = [d.day, d.dark, d.yaw / 6, d.way.x, d.way.y / 40, d.way.z / 116]
            if let old { #expect(zip(now, old).allSatisfy { abs($0 - $1) < 0.02 }, "at \(d.bar)") }
            old = now
        }
    }
    @Test func whoWantsLessMotionSeesOnlyLightAndWords() {
        var d = CubeDawn(), brightest = 0.0
        d.begin(2, isStill: true)
        for i in 0..<1900 {
            d.step(0, now: Double(i) / 60)
            brightest = max(brightest, d.ring)
            #expect(d.yaw == 0 && d.way == CubeDawn.home && d.burst == 0 && d.rise == 0 && d.through == 0)
        }
        #expect(brightest > 0.8)
    }

    // MARK: The words

    private let line = CubeDawn.Line(middles: [10, 30, nil, 50, 70], width: 80, size: 20, spread: 0.1)
    private func letters(_ since: Double, _ gone: Double, still: Bool = false) -> [CubeDawn.Letter] {
        CubeDawn.letters(line, at: [500, 600], since: since, gone: gone, sun: [500, 200], tone: [1, 1, 1], isStill: still, strength: 1)
    }
    @Test func lettersComeStandAndGoIntoTheLight() {
        #expect(letters(0, 0).isEmpty)
        let there = letters(4, 0)
        #expect(there.map(\.index) == [0, 1, 3, 4] && there.allSatisfy { $0.blur == 0 && $0.ink.w == 1 && $0.behind == 0 && abs($0.side - 32) < 0.001 })
        // Evenly to both sides, and on one line.
        #expect(abs(there[0].at.x + there[3].at.x - 1000) < 0.001 && Set(there.map(\.at.y)).count == 1)
        let going = letters(5, 0.7)
        #expect(!going.isEmpty && going.allSatisfy { $0.at.y < there[0].at.y && $0.behind > 0 && $0.side < 32 })
        #expect(letters(6, 1.4).isEmpty)
        #expect(letters(5, 0.3, still: true).allSatisfy { $0.blur == 0 && $0.at.y == there[0].at.y })
    }
    private func book(_ change: (inout [String: Any]) -> Void = { _ in }) -> People? {
        let all = ["uz": "A", "ru": "Б", "en": "B"]
        var book: [String: Any] = ["people": (0..<5).map { _ in ["name": all, "role": all] }, "last": all]
        change(&book)
        return try? People(JSONSerialization.data(withJSONObject: book))
    }
    @Test func wordsAreThereInEveryLanguageOrNotAtAll() throws {
        let people = try #require(book())
        #expect(people.count == 4 && people.words(of: 0, in: .ru) == ("Б", "Б") && people.words(of: nil, in: .en) == ("", "B"))
        #expect(book { $0["last"] = ["uz": "A", "ru": " ", "en": "B"] } == nil)
        #expect(book { $0["last"] = ["uz": "A", "en": "B"] } == nil)
        #expect(book { $0["people"] = [[String: Any]]() } == nil)
        #expect(People(Data("?".utf8)) == nil)
        let own = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/people.json").standardizedFileURL
        #expect(try People(Data(contentsOf: own)) != nil)
    }

    // MARK: Presses

    private func count(_ pauses: [Double]) -> Int {
        var p = QuickPresses(), time = 100.0, most = p.press(at: time)
        for x in pauses { time += x; most = max(most, p.press(at: time)) }
        return most
    }
    @Test func onlyQuickPressesCount() {
        #expect(count(Array(repeating: 0.2, count: 5)) == 6)
        #expect(count(Array(repeating: 0.2, count: 5) + [1.1] + Array(repeating: 0.2, count: 5)) == 6)
        #expect(count(Array(repeating: 0.95, count: 7)) == 1)
        #expect(count(Array(repeating: 0.6, count: 6)) == 7)
    }

    /// Two people, every quarter of a bar: bar, night, day, light behind, on the edges and above, where it stands, turn, distance, height, lift, through the words, shut.
    private static let agreed = """
        0.01 1e-05 0.99999 0 0 0 0 0 0.99999 29.49859 0.00823 0 1
        0.26 0.13005 0.86995 0 0 0 0 -0.01226 0.99185 28.62468 5.07293 0 1
        0.51 0.56883 0.43117 0.00034 0 0 0 -0.07352 0.9716 26.42774 17.6301 0 1
        0.76 0.94208 0.05792 0.03495 0.01544 0 0 -0.18837 0.94346 23.33401 34.95673 0 1
        1.01 1 0 0.1442 0.08969 0 0 -0.33175 0.91168 19.76973 54.32982 0.26026 1
        1.26 1 0 0.28668 0.22081 0 0 -0.46276 0.88051 16.16115 73.02637 0.99559 1
        1.51 1 0 0.39063 0.36979 0 0 -0.54031 0.85417 12.93453 88.32336 1.01 1
        1.76 1 0 0.4199 0.48783 0 0 -0.56054 0.83659 10.48213 97.68544 0.99847 1
        2.01 1 0 0.42 0.54355 0 0 -0.5471 0.8233 8.3253 103.60146 0.87198 1
        2.26 1 0 0.42 0.55 0 0 -0.53053 0.81149 6.19586 107.93027 0.62418 1
        2.51 1 0 0.42 0.55 0 0 -0.51302 0.80114 4.12847 110.93669 0.38231 1
        2.76 1 0 0.42 0.55 0 0 -0.49467 0.79226 2.15776 112.8855 0.26792 1
        3.01 1 0 0.42 0.55 0 0 -0.47554 0.78486 0.31838 114.04152 0.26 1
        3.26 1 0 0.42 0.55 0 0 -0.45573 0.77893 -1.35504 114.66955 0.26 1
        3.51 1 0 0.42 0.55 0 0 -0.43532 0.77447 -2.82786 115.0344 0.7189 1
        3.76 1 0 0.42447 0.55473 0 0 -0.41439 0.77148 -4.06542 115.40086 0.86 1
        4.01 1 0 0.84901 1.00036 0 0 -0.39301 0.76997 -5.03323 116.03317 0 1
        4.26 1 0 0.80233 0.96228 0 0 -0.37128 0.76942 -5.79563 116.76247 0.58826 1
        4.51 1 0 0.71988 0.87782 0 0 -0.34927 0.76942 -6.43504 117.31119 1.01 1
        4.76 1 0 0.67346 0.83003 0 0 -0.32706 0.76997 -6.9635 117.69679 1.00979 1
        5.01 1 0 0.64862 0.80446 0 0 -0.30475 0.77108 -7.39305 117.93672 0.95212 1
        5.26 1 0 0.63532 0.79077 0 0 -0.28241 0.77274 -7.73576 118.04846 0.75174 1
        5.51 1 0 0.6282 0.78344 0 0 -0.26012 0.77498 -8.00366 118.04944 0.48818 1
        5.76 1 0 0.62439 0.77952 0 0 -0.23796 0.77779 -8.2088 117.95712 0.30344 1
        6.01 1 0 0.62235 0.77742 0 0 -0.21602 0.78119 -8.36323 117.78897 0.26 1
        6.26 1 0 0.62126 0.77629 0 0 -0.19438 0.78518 -8.47901 117.56243 0.26 1
        6.51 1 0 0.62067 0.77569 0 0 -0.17312 0.78976 -8.56818 117.29497 0.26 1
        6.76 1 0 0.62036 0.77537 0 0 -0.15232 0.79496 -8.64278 117.00403 0.26 1
        7.01 1 0 0.62019 0.7752 0 0 -0.13207 0.80076 -8.71487 116.70708 0.26 1
        7.26 1 0 0.6201 0.77511 0 0 -0.11244 0.80718 -8.7965 116.42157 0.26 1
        7.51 1 0 0.62006 0.77506 0 0 -0.09352 0.81422 -8.89971 116.16496 0.7189 1
        7.76 1 0 0.6245 0.77977 0 0 -0.0754 0.822 -9.04093 115.9486 0.86 1
        8.01 1 0 1.03727 1.21087 0 1e-05 -0.05814 0.83292 -9.288 115.63613 0 1
        8.26 1 0 0.42574 0.48384 0 0.1045 -0.04185 0.84802 -9.52819 115.15068 0 1
        8.51 1 0 0.32058 0.33909 0 0.48354 -0.02659 0.86735 -9.5869 114.47295 0 1
        8.76 1 0 0.24526 0.26503 0 0.87002 -0.01245 0.89096 -9.28956 113.58365 0 1
        9.01 1 0 0.71397 0.87101 1.0895 0.98493 0 0.91888 -8.46159 112.46349 0 1
        9.26 1 7e-05 0.83697 1.80644 1.48 0.98565 0.00196 0.95268 -6.9424 111.1648 0 1
        9.51 1 0.00757 0.82826 1.80849 1.12672 0.98944 0.03052 0.9958 -4.7786 109.87221 0 1
        9.76 1 0.03174 0.82439 1.80452 0.8978 0.9983 0.11741 1.04438 -2.17388 108.4766 0.30344 1
        10.01 1 0.06449 0.82235 1.80242 0.7525 1.01312 0.28291 1.09402 0.66423 106.84368 1.01 1
        10.26 1 0.09039 0.82126 1.80129 0.66027 1.03392 0.53689 1.14027 3.52823 104.83917 1.01 1
        10.51 1 0.09976 0.82067 1.80069 0.60173 1.06004 0.88026 1.17872 6.21058 102.32881 0.98555 1
        10.76 1 0.1 0.82036 1.80037 0.56457 1.09025 1.30631 1.20509 8.51435 99.18961 0.82912 1
        11.01 1 0.1 0.82019 1.8002 0.54099 1.12296 1.80219 1.22006 10.54442 95.55575 0.57046 1
        11.26 1 0.1 0.8201 1.80011 0.52588 1.15635 2.35031 1.22605 12.41732 91.40894 0.34704 1
        11.51 1 0.1 0.82006 1.80006 0.50147 1.18853 2.92972 1.22456 14.16674 86.61787 0.26224 1
        11.76 1 0.10015 0.82003 1.80003 0.44021 1.21774 3.51756 1.21709 15.82639 81.05124 0.26 1
        12.01 0.99867 0.11782 0.81831 1.79628 0.34143 1.24248 4.09045 1.20512 17.42996 74.57774 0.26 1
        12.26 0.96169 0.18708 0.77251 1.69575 0.22382 1.26165 4.62594 1.1884 19.06538 66.70827 0.26 1
        12.51 0.84929 0.3147 0.6411 1.40729 0.11434 1.27476 5.10386 1.16299 20.89033 56.5417 0.26 1
        12.76 0.66598 0.48424 0.44412 0.9749 0.03734 1.28207 5.50782 1.13161 22.804 44.93859 0.26 1
        13.01 0.44655 0.66589 0.23703 0.52031 0.00371 1.28474 5.82653 1.09756 24.68505 32.89709 0 1
        13.26 0.23888 0.8263 0.08015 0.17594 0 1.285 6.05529 1.06417 26.41217 21.41538 0 1
        13.51 0.08672 0.93841 0.00818 0.01796 0 1.285 6.19736 1.03473 27.86403 11.4916 0 0
        13.76 0.01249 0.99131 0 0 0 1.285 6.26539 1.01255 28.91931 4.12393 0 0
        14.01 0 1 0 0 0 1.285 6.28283 1.00095 29.45669 0.31052 0 0
        14.26 0 1 0 0 0 1.285 6.28319 1 29.5 0 0 0
        14.51 0 1 0 0 0 1.285 6.28319 1 29.5 0 0 0
        14.76 0 1 0 0 0 1.285 6.28319 1 29.5 0 0 0
        """.split(separator: "\n").map(String.init)
}
