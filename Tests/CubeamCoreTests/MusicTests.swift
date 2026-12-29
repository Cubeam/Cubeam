import AVFAudio
import Foundation
import Testing
@testable import CubeamCore

@Suite struct MusicTests {
    /// Clean-ups as Olimjon heard them on 2026-12-28 and agreed to. Name, seed, what is said at which sixteenth of a bar, what begins (`-` is left there, and fades for so many seconds), and when it is silent.
    private static let agreed = """
        the real one, 18.5 s | 7919 | 0 clean, 25 wait, 61 erase, 139 free | 0 O, 8 V, 64 Z, 72 -V, 72 V4, 72 R, 104 P, 152 -P, 152 P3, 152 K, 168 N | 248
        5 s | 7920 | 0 clean, 26 erase, 38 free | 0 O, 8 C, 28 Z, 40 -C, 40 C2, 40 R, 72 S | 120
        10 s | 7921 | 0 clean, 26 erase, 75 free | 0 O, 8 C, 28 Z, 40 -C, 40 C2, 40 R, 72 P, 120 -P, 120 P3, 120 K, 136 N | 216
        35 s | 7922 | 0 clean, 30 wait, 68 erase, 255 free | 0 O, 8 V, 68 Z, 72 -V, 72 V4, 72 R, 104 P, 232 G, 280 -G, 280 G3, 280 K, 296 N | 376
        100 s | 7923 | 0 clean, 45 wait, 90 erase, 758 free | 0 O, 8 C, 92 Z, 104 -C, 104 C6, 104 R, 136 P, 264 V, 392 R, 424 G, 552 C, 648 -C, 648 C6, 648 R, 680 P, 760 -P, 760 P5, 760 K, 776 N | 856
        five minutes, with silence | 7924 | 0 clean, 30 wait, 68 erase, 2475 free | 0 O, 8 C, 68 Z, 72 -C, 72 C4, 72 R, 104 P, 232 V, 360 R, 392 G, 520 C, 648 E, 1114 O, 1122 R, 1154 P, 1282 V, 1410 E, 1876 O, 1884 R, 1916 G, 2044 C, 2172 R, 2204 P, 2332 V, 2396 -V, 2396 V4, 2396 R, 2428 G, 2476 -G, 2476 G3, 2476 K, 2492 N | 2572
        only to the Trash | 7925 | 0 clean, 25 wait | 0 O, 8 V, 136 E | 152
        erased after the silence | 7926 | 0 clean, 25 wait, 450 erase, 480 free | 0 O, 8 C, 136 E, 450 O, 458 R, 490 S | 538
        no more room | 7927 | 0 clean, 25 wait, 61 erase, 139 less | 0 O, 8 C, 64 Z, 72 -C, 72 C4, 72 R, 104 G, 152 -G, 152 G3, 152 E | 168
        stopped in the rise | 7928 | 0 clean, 25 wait, 61 erase, 83 stop | 0 O, 8 V, 64 Z, 72 -V, 72 V4, 72 R, 84 -R 0.3, 84 E | 100
        stopped in the peak | 7929 | 0 clean, 25 wait, 61 erase, 120 stop | 0 O, 8 C, 64 Z, 72 -C, 72 C4, 72 R, 104 G, 120 -G 0.3, 120 E | 136
        stopped at once | 7930 | 0 clean, 4 stop | 0 O, 4 -O 0.3, 4 E | 20
        for good in one go | 7931 | 0 clean, 2 erase, 53 free | 0 O, 8 V, 24 -V, 24 V1, 24 R, 56 S | 104
        room later than the word | 7932 | 0 clean, 25 wait, 60 erase, 105 less, 225 free | 0 O, 8 C, 60 Z, 72 -C, 72 C4, 72 R, 104 G, 152 -G, 152 G3, 152 E, 225 O, 233 R, 265 N | 345
        again while the light is heard | 7933 | 0 clean, 26 erase, 38 free, 105 clean, 132 wait, 150 erase, 195 free | 0 O, 8 C, 28 Z, 40 -C, 40 C2, 40 R, 72 S, 105 -S 0.15, 105 O, 113 C, 153 Z, 161 -C, 161 C3, 161 R, 193 G, 241 -G, 241 G3, 241 K, 257 N | 337
        """.split(separator: "\n").map(String.init)

    @Test(arguments: agreed) func goesTheWayThatWasAgreedOn(_ line: String) throws {
        let parts = line.components(separatedBy: " | "), said = parts[2].components(separatedBy: ", ").map { $0.split(separator: " ") }, over = try #require(Int(said.last![0]))
        var walk = MusicWalk(seed: try #require(UInt64(parts[1]))), todo = said[...], n = 0, way: [String] = []
        while n < 5000 {
            while let next = todo.first, Int(next[0])! <= n {
                todo.removeFirst()
                switch next[1] {
                case "clean": walk.clean()
                case "wait": walk.wait()
                case "erase": walk.erase()
                case "stop": walk.stop()
                default: walk.end(hasRoom: next[1] == "free")
                }
            }
            way += walk.step(rest: Double(max(0, over - n)) / 16).map {
                switch $0 {
                case .begins(let part): "\(n) \(part.rawValue)"
                case .ring(let part, let bar): "\(n) \(part.rawValue)\(bar)"
                case .cut(let part, let secs): "\(n) -\(part.rawValue)" + (secs > 0 ? " \(secs)" : "")
                }
            }
            if todo.isEmpty, walk.sleeps { break }
            n += 1
        }
        #expect(way.joined(separator: ", ") == parts[3] && n == Int(parts[4]))
    }

    /// Whatever happens and whenever: a rise lands, a peak has four bars, the three notes and the light are for real room, and in the end it is silent.
    @Test func keepsItsPromisesWhateverHappens() {
        var luck = SystemRandomNumberGenerator()
        for seed in 1...3000 {
            var walk = MusicWalk(seed: UInt64(seed)), playing: (part: MusicPart, since: Int)?, hasRoom = false, isNew = false
            func check(_ n: Int, _ e: MusicWalk.Event) {
                switch e {
                case .cut(let part, let secs):
                    #expect(part == playing?.part)
                    // Only a stop or something new fades it.
                    if secs > 0 { #expect(isNew); return }
                    #expect(part.isCalm || part.isPeak && n - playing!.since >= 48, "\(part) was left after \(n - playing!.since)")
                case .ring(let part, let bar): #expect(part.isCalm && 1...7 ~= bar || part.isPeak && [3, 5, 7].contains(bar))
                case .begins(let part):
                    if part == .stroke { return }
                    if [.question, .light, .short].contains(part) { #expect(hasRoom) }
                    if playing?.part == .rise, !isNew { #expect(part.isPeak || part == .light || part == .short) }
                    (playing, isNew) = ((part, n), false)
                }
            }
            for n in 0..<Int.random(in: 1...400, using: &luck) {
                if n == 0 || Int.random(in: 0..<25, using: &luck) == 0 {
                    switch n == 0 ? 0 : Int.random(in: 0..<6, using: &luck) {
                    case 0: walk.clean(); (hasRoom, isNew) = (false, true)
                    case 1: walk.wait()
                    case 2: walk.erase(); (hasRoom, isNew) = (false, isNew || [.quiet, .light, .short].contains(playing?.part))
                    case 3: walk.end(hasRoom: true); hasRoom = true
                    case 4: walk.end(hasRoom: false); hasRoom = false
                    default: walk.stop(); (hasRoom, isNew) = (false, true)
                    }
                }
                for e in walk.step(rest: .random(in: 0...60, using: &luck)) { check(n, e) }
            }
            if seed % 3 == 0 { walk.stop(); isNew = true } else { walk.end(hasRoom: seed % 3 == 1) }
            hasRoom = seed % 3 == 1
            var n = 1000
            while !walk.sleeps, n < 1200 { for e in walk.step(rest: 1e6) { if n > 1000 || playing != nil { check(n + 1000, e) } }; n += 1 }
            #expect(walk.sleeps, "it never falls silent")
        }
    }

    /// One clean-up that is only acted, looked at some thirty times a second as in the app.
    private func act(_ secs: Double, _ work: MusicWork, _ how: MusicEnding, seed: UInt64 = 7919, _ heard: (MusicScore, Int) throws -> Void = { _, _ in }) throws -> (score: MusicScore, end: Int) {
        var m = MusicScore(seed: seed), frame = 0, end: Int?
        m.begin(work, 0)
        while end == nil || !m.isOver(frame) {
            let done = Double(frame) / MusicScore.rate / secs
            if done >= 1, end == nil { end = frame; m.finish(how, frame) }
            m.tick(frame, done: end == nil ? done : nil)
            try heard(m, frame)
            frame += MusicMixer.most / 2
        }
        return (m, end!)
    }

    @Test(arguments: [0.05, 1.5, 5, 14, 30, 45, 90, 200, 400]) func lightComesSoonAfterTheRoomAndNotBefore(_ secs: Double) throws {
        for seed in 1...5 {
            for work in [MusicWork.erase, .forGood] {
                let (m, end) = try act(secs, work, .free, seed: UInt64(seed * 7919)), last = try #require(m.way.last)
                #expect(last.part == .light || last.part == .short)
                // The shortest work still has its rise, which takes two bars.
                #expect(last.at > end && Double(last.at - end) / MusicScore.rate < 9)
                #expect(m.way.count { [.light, .short, .question].contains($0.part) } <= 2)
            }
        }
    }

    /// Long work may be over at any moment, also in the quiet end before a silence and in the silence itself.
    @Test func lightComesWheneverTheRoomDoes() {
        for seed in 1...4 {
            for over in 0..<1300 {
                var walk = MusicWalk(seed: UInt64(seed)), n = 0, light: Int?
                walk.erase()
                while light == nil, n < over + 200 {
                    if n == over { walk.end(hasRoom: true) }
                    if walk.step(rest: 1e6).contains(where: { $0 == .begins(.light) || $0 == .begins(.short) }) { light = n }
                    n += 1
                }
                #expect(light.map { $0 - over < 68 } == true, "room at step \(over), light at \(light ?? -1)")
            }
        }
    }

    /// Whoever presses twice hears no jump: a second fade goes on from where the first one is.
    @Test func aFadeNeverStartsAgainFromFull() {
        var m = MusicScore()
        m.playAll(0)
        m.leave(48_000, 0.4)
        let before = m.voices.map { $0.gain(54_400) }
        m.playAll(54_400)
        for (v, x) in zip(m.voices, before) { #expect(abs(v.gain(54_401) - x) < 0.01) }
    }

    @Test func stoppedBeforeTheFirstNoteItStaysSilent() {
        for work in [MusicWork.clean, .erase, .forGood] {
            var m = MusicScore()
            m.begin(work, 0)
            m.finish(.stopped, 0)
            m.tick(0, done: nil)
            #expect(m.isOver(0) && m.way.isEmpty)
        }
    }

    /// The room is made while the first part still sounds: the music goes on from where it is. After a new "Tozala" nothing old is left.
    @Test func oneCleanUpIsOneMusic() {
        var m = MusicScore(seed: 7919), frame = 0
        func go(_ secs: Double) { let end = frame + Int(secs * MusicScore.rate); while frame < end { m.tick(frame, done: nil); frame += 1600 } }
        m.begin(.clean, frame); go(4)
        m.finish(.trash, frame); go(4)
        m.begin(.erase, frame); go(0.2)
        #expect(m.voices.allSatisfy { $0.fade == nil })
        go(5)
        m.finish(.free, frame); go(12)
        #expect(m.way.last?.part == .light || m.way.last?.part == .short)
        m.begin(.clean, frame); go(0.6)
        #expect(m.voices.count == 1 && m.voices[0].sound == .part(.answer))
    }

    /// All of a clean-up lies in one file, with a step between any two sounds that is never played.
    @Test func soundsLieOneAfterAnother() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/Music").standardizedFileURL
        let rings = [MusicPart.calm, .lone].flatMap { part in (1...7).map { MusicSound.ring(part, bar: $0) } } + [MusicPart.peak, .lighter].flatMap { part in [1, 3, 5, 7].map { MusicSound.ring(part, bar: $0) } }
        let places = (MusicPart.allCases.map { MusicSound.part($0) } + rings + [.last]).map(\.place).sorted { $0.from < $1.from }
        #expect(places[0].from == MusicScore.step && zip(places, places.dropFirst()).allSatisfy { $1.from - $0.from - $0.long == MusicScore.step })
        #expect(try AVAudioFile(forReading: root.appending(path: "Cubeam-asar.m4a")).length >= places.last!.from + places.last!.long)
        #expect(try AVAudioFile(forReading: root.appending(path: "Cubeam.m4a")).length >= MusicSound.piece.place.long)
        #expect(try AVAudioFile(forReading: root.appending(path: "Cubeam-mayin.m4a")).length >= MusicSound.dawn.place.long)
    }

    /// Nowhere in a clean-up is there a tick, and nothing is louder than a loudspeaker can be.
    @Test(arguments: [(5.0, MusicEnding.free), (12, .free), (45, .free), (20, .trash), (16, .stopped), (30, .nothing), (200, .free)])
    func seamsAreNotHeard(_ secs: Double, _ how: MusicEnding) throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/Music").standardizedFileURL
        let mixer = try MusicMixer { root.appending(path: $0 + ".m4a") }, step = MusicMixer.most / 2, page = MusicMixer.buffer(step)
        var all: [Float] = []
        _ = try act(secs, how == .trash ? .clean : .forGood, how) { m, frame in
            // The silence of long work is not looked at.
            guard !m.voices.isEmpty else { return }
            try mixer.fill(page, m, start: frame, frames: step, from: 1, to: 1)
            all += UnsafeBufferPointer(start: page.floatChannelData![0], count: step)
        }
        #expect(all.allSatisfy { abs($0) < 0.95 })
        // Only what is high, around 14 kHz, a millisecond at a time and against what is around it. The hardest beat of the piece stands four times over it.
        let high = stride(from: 0, to: all.count - 54, by: 48).map { i in
            ((i..<i + 48).reduce(Float(0)) { sum, k in
                let (a, b, c) = (all[k] + all[k + 6], all[k + 1] + all[k + 5], all[k + 2] + all[k + 4])
                return sum + pow(a - 2 * b - c + 4 * all[k + 3], 2)
            } / 48).squareRoot()
        }
        // Under this it is some sixty decibels down, and nobody hears it.
        for i in 60..<high.count - 60 where high[i] > 0.012 {
            let near = max(high[i - 60..<i - 4].max()!, high[i + 5..<i + 61].max()!)
            #expect(high[i] < near * 8, "a tick at \(Double(i) / 1000)")
        }
    }
}
