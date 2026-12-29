import Foundation

public enum MusicWork: Sendable {
    /// Things go to the Trash.
    case clean
    /// They are erased from there.
    case erase
    /// Both in one go.
    case forGood
}

/// How a clean-up may end, as far as its music is concerned.
public enum MusicEnding: Sendable, CaseIterable {
    /// There is really more room.
    case free
    /// Everything lies in the Trash, and its room is not free yet.
    case trash
    /// It is over, and there is no more room than before.
    case nothing
    /// The person has stopped it.
    case stopped
}

/// What is played. The files are in `Resources/Music`.
public enum MusicSound: Hashable, Sendable {
    /// The finished piece as a whole, for "Musiqani eşitiş". It is over sharply, and what rings after it is `last`.
    case piece, last
    /// The quiet part, the question and the light in one, for `CubeDawn`.
    case dawn
    /// The music of a clean-up is played from these.
    case part(MusicPart)
    /// What rings on where a part is left before its bar `bar + 1`.
    case ring(MusicPart, bar: Int)

    static let files = ["Cubeam", "Cubeam-asar", "Cubeam-mayin"]
    /// Where it is, in frames. In the second file everything lies one after another on steps of a sixteenth of a bar, with one step between any two.
    /// Parts and rings are read from a moment (`MusicScore.seam`) before their first frame, and rise from nothing in it.
    var place: (file: String, from: Int, long: Int) {
        func at(_ from: Int, _ long: Int) -> (String, Int, Int) { ("Cubeam-asar", from * MusicScore.step, long * MusicScore.step) }
        switch self {
        case .piece: return ("Cubeam", 0, 72 * MusicWalk.bar * MusicScore.step)
        case .last: return at(1381, 45)
        case .dawn: return ("Cubeam-mayin", 0, 289 * MusicScore.step)
        case .part(let part):
            return switch part {
            case .answer: at(1, 27)
            case .calm: at(29, 146)
            case .lone: at(176, 146)
            case .rise: at(323, 51)
            case .peak: at(375, 142)
            case .question: at(518, 35)
            case .lighter: at(554, 142)
            case .light: at(697, 145)
            case .short: at(843, 113)
            case .quiet: at(957, 52)
            case .stroke: at(1010, 40)
            }
        case .ring(let part, let bar):
            // The calm parts may be left at every bar, the peaks at every second one.
            return switch part {
            case .calm: at(1051 + 15 * (bar - 1), 14)
            case .lone: at(1156 + 15 * (bar - 1), 14)
            case .peak: at(1261 + 15 * (bar / 2), 14)
            default: at(1321 + 15 * (bar / 2), 14)
            }
        }
    }
    /// Room above the peaks, for one sound may lie over another.
    var volume: Float {
        switch self {
        case .piece, .last: 0.631 // −4 dB
        case .part, .ring: 0.708 // −3 dB
        // As loud on the whole as the finished piece.
        case .dawn: 0.9
        }
    }
}

/// One sound on its way. All times are frames of the music's own clock.
struct MusicVoice: Sendable {
    let id: Int, sound: MusicSound
    /// The frame of the sound it begins with, and when that is heard.
    let from: Int, start: Int
    /// Heard until then at the most.
    fileprivate(set) var end: Int
    /// Rises from nothing within a seam. Parts and rings have that in the file.
    fileprivate(set) var rises = false
    /// Falls to nothing in the seam before its end, while something else rises that is the same sound there.
    fileprivate(set) var falls = false
    fileprivate(set) var fade: (from: Int, long: Int, top: Float)?
    /// Taken away from what is heard, and not added to it.
    fileprivate(set) var isTaken = false

    func gain(_ t: Int) -> Float {
        let seam = Float(MusicScore.seam)
        var x: Float = 1
        if rises { x *= min(1, Float(t - start) / seam) }
        if falls { x *= min(1, max(0, Float(end - t) / seam)) }
        x *= faded(t)
        return isTaken ? -x : x
    }
    fileprivate func faded(_ t: Int) -> Float {
        guard let fade, t > fade.from else { return 1 }
        return fade.top * pow(max(0, 1 - Float(t - fade.from) / Float(fade.long)), 1.5)
    }
}

/// The music of a clean-up. `MusicWalk` decides which part comes when, this puts the sounds on the clock, and `MusicMixer` makes them heard.
public struct MusicScore: Sendable {
    public static let rate = 48_000.0
    /// A sixteenth of a bar at 112.5 beats a minute, in frames.
    public static let step = 6400
    /// Everything begins a moment before its step. Where one sound goes over into another, that is how long it takes.
    static let seam = 576
    /// The first step is that far from the button, and every step is asked for so long before it is heard.
    private static let first = 2880, early = 4800

    var voices: [MusicVoice] = []
    /// Every part that was begun, and when.
    public private(set) var way: [(at: Int, part: MusicPart)] = []
    /// There is something to clean or to erase, and nobody has said how it ended.
    public private(set) var isWorking = false

    private var walk: MusicWalk, ids = 0
    /// When the next step is, and the part playing.
    private var next = 0, current: Int?
    private var isForGood = false
    private var was = 0, clock = 0.0, seen: [(at: Double, done: Double)] = []

    public init(seed: UInt64 = .random(in: 0..<1 << 32)) { walk = MusicWalk(seed: seed) }

    // MARK: The work

    /// Goes on from what is playing, if there is anything.
    public mutating func begin(_ work: MusicWork, _ now: Int) {
        if isStill(now) { next = now + Self.first }
        // Rings and parts that are over lie under what comes next, but not under a new clean-up, and the whole piece under nothing.
        for i in voices.indices {
            let sound = voices[i].sound, isPlaying = walk.isPlaying && voices[i].id == current
            if sound == .piece || sound == .last || sound == .dawn || work != .erase && !isPlaying { fade(i, now, 0.3) }
        }
        if work == .erase { walk.erase() } else { walk.clean() }
        (isWorking, isForGood, way) = (true, work == .forGood, [])
        (was, clock, seen) = (now, 0, [])
    }
    public mutating func finish(_ how: MusicEnding, _ now: Int) {
        guard isWorking else { return }
        (isWorking, isForGood) = (false, false)
        switch how {
        case .free: walk.end(hasRoom: true)
        case .trash: walk.wait()
        case .nothing: walk.end(hasRoom: false)
        case .stopped: walk.stop()
        }
    }

    /// Asked some thirty times a second, as long as anything is heard or to come. `done`: how much of the work is over, while there is work.
    public mutating func tick(_ now: Int, done: Double?) {
        voices.removeAll { $0.end <= now }
        let rest = rest(now, done)
        // In silence nobody hears the clock, so no step is late.
        if voices.isEmpty { next = max(next, now + Self.first) }
        while next <= now + Self.early {
            for e in walk.step(rest: rest) { play(e) }
            if isForGood { (isForGood, _) = (false, walk.erase()) }
            next += Self.step
        }
    }

    /// Bars until it is done, as it looks now. Judged by the last stretch and by the whole, for work never goes evenly. Only long work asks for it.
    private mutating func rest(_ now: Int, _ done: Double?) -> Double {
        clock += Double(now - was) / Self.rate
        was = now
        guard let done else { return 1e6 }
        if seen.last.map({ clock - $0.at > 0.2 }) ?? true { seen.append((clock, done)) }
        let first = seen[0], old = seen.first { $0.at > clock - max(3, (clock - first.at) * 0.4) } ?? first
        guard clock - first.at > 0.3 else { return 1e6 }
        func pace(_ s: (at: Double, done: Double)) -> Double { (done - s.done) / max(0.05, clock - s.at) }
        let pace = 0.5 * pace(first) + 0.5 * pace(clock - old.at > 0.3 ? old : first)
        return pace > 0 ? (1 - done) / pace * Self.rate / Double(MusicWalk.bar * Self.step) : 1e6
    }

    // MARK: The sounds

    /// Puts on the clock what the walk begins or leaves at the next step.
    private mutating func play(_ e: MusicWalk.Event) {
        switch e {
        case .begins(let part):
            let id = add(.part(part), next, from: -Self.seam)
            if part != .stroke { current = id }
            way.append((next, part))
        case .ring(let part, let bar): add(.ring(part, bar: bar), next, from: -Self.seam)
        case .cut(_, let secs):
            guard let i = voices.firstIndex(where: { $0.id == current }) else { return }
            if secs > 0 { fade(i, next, secs) } else { (voices[i].end, voices[i].falls) = (next, true) }
        }
    }
    @discardableResult
    private mutating func add(_ sound: MusicSound, _ at: Int, from: Int = 0) -> Int {
        ids += 1
        voices.append(MusicVoice(id: ids, sound: sound, from: from, start: at + from, end: at + sound.place.long))
        return ids
    }
    private mutating func fade(_ i: Int, _ at: Int, _ secs: Double) {
        let from = max(at, voices[i].start), long = max(1, Int(secs * Self.rate))
        // What dies away sooner stays as it is.
        guard voices[i].end > from + long else { return }
        // From where an earlier fade has got to.
        (voices[i].fade, voices[i].end) = ((from, long, voices[i].faded(from)), from + long)
    }

    /// Everything out of the way.
    public mutating func leave(_ now: Int, _ secs: Double) {
        for i in voices.indices { fade(i, now, secs) }
        (isWorking, isForGood, current) = (false, false, nil)
        walk.leave()
    }

    /// The whole piece from its first bar to the last echo, as it was written.
    public mutating func playAll(_ now: Int) {
        leave(now, 0.15)
        let at = now + Self.first
        // The file was made to go round: the last echo lies over its first bars too, and there it is taken out again.
        add(.piece, at)
        voices[voices.count - 1].falls = true
        let end = voices[voices.count - 1].end
        add(.last, at)
        voices[voices.count - 1].isTaken = true
        add(.last, end, from: -Self.seam)
        voices[voices.count - 1].rises = true
    }

    /// The music of the light, and the frame of its first bar.
    public mutating func playDawn(_ now: Int) -> Int {
        leave(now, 0.15)
        add(.dawn, now + Self.first)
        return now + Self.first
    }

    /// Nothing is about to be played. In a long clean-up that may take a while.
    public var isQuiet: Bool { walk.sleeps }
    public func isStill(_ now: Int) -> Bool { voices.allSatisfy { $0.end <= now } }
    /// Nothing is heard any more, and nothing is to come.
    public func isOver(_ now: Int) -> Bool { !isWorking && isQuiet && isStill(now) }
}
