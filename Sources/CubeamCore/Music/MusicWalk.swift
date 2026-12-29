import Foundation

/// The parts the music of a clean-up is made of. Each is written to follow the ones before it.
public enum MusicPart: String, Sendable, CaseIterable {
    /// The answer to the button, half a bar.
    case answer = "O"
    /// The way, calm, and the same with a lone voice.
    case calm = "C", lone = "V"
    case rise = "R"
    /// The peak, and the same with half as many drums.
    case peak = "P", lighter = "G"
    /// Three notes, half of the last breath before the light.
    case question = "K"
    /// The light after a peak, and the one straight after a rise.
    case light = "N", short = "S"
    case quiet = "E"
    /// A small stroke over what is playing: the Trash is being emptied.
    case stroke = "Z"

    /// In sixteenths of a bar. What rings after that is in the file too.
    var long: Int {
        switch self {
        case .answer: 8
        case .calm, .lone, .peak, .lighter: 128
        case .rise: 32
        case .question, .quiet, .stroke: 16
        case .light: 80
        case .short: 48
        }
    }
    var isCalm: Bool { self == .calm || self == .lone }
    var isPeak: Bool { self == .peak || self == .lighter }
    /// Two of a kind take turns.
    var other: MusicPart {
        switch self {
        case .calm: .lone
        case .lone: .calm
        case .peak: .lighter
        case .lighter: .peak
        default: self
        }
    }
}

/// Which part comes when. Nobody knows when a clean-up will be over, so nothing here waits for a guess to come true: every part ends well at many places.
/// A rise is never cut and always lands, a peak has at least four bars, and the three notes are heard only when there really is room. Only who stops the work stops the music, on the next beat.
struct MusicWalk: Sendable {
    enum Event: Equatable, Sendable {
        case begins(MusicPart)
        /// The part playing is left on this step, after so many seconds of fading. With none its ring takes over.
        case cut(MusicPart, Double)
        /// What rings on where a part is left before its bar `bar + 1`.
        case ring(MusicPart, bar: Int)
    }
    private enum Work { case none, clean, wait, erase, free, less, stop }
    static let bar = 16

    private var seed: UInt64
    private var work = Work.none, now: (part: MusicPart, step: Int)?, wish: MusicPart?
    private var calm = MusicPart.calm, peak = MusicPart.peak, peaks = 0
    /// On to the rise without the way before it. And: the button was pressed while something is playing.
    private var isStraight = false, isPushed = false
    /// Steps of silence before a long erasing is heard again.
    private var hush = 0
    /// Bars that are probably left. Only long work asks for it.
    private var rest = 1e6

    init(seed: UInt64) {
        self.seed = seed & 0xffff_ffff
        renew()
    }
    private mutating func chance() -> Double { seed = (seed * 1_664_525 + 1_013_904_223) & 0xffff_ffff; return Double(seed) / 4_294_967_296 }
    private mutating func renew() {
        (work, peaks) = (.none, 0)
        calm = chance() < 0.3 ? .lone : .calm
        peak = chance() < 0.4 ? .lighter : .peak
    }

    /// Nothing is played, and nothing is about to be. In a long erasing it wakes by itself.
    var sleeps: Bool { now == nil && wish == nil }
    var isPlaying: Bool { now != nil }
    
    // MARK: What happens to the work

    /// Things go to the Trash.
    mutating func clean() {
        renew()
        (work, wish, isStraight) = (.clean, .answer, false)
    }
    /// They lie there, and the person is asked.
    mutating func wait() { if work == .clean || work == .erase { work = .wait } }
    mutating func erase() {
        (work, peaks) = (.erase, 0)
        if let now, ![.quiet, .light, .short].contains(now.part) { isPushed = true } else { (wish, isStraight) = (.answer, true) }
    }
    /// There is more room, or there is not. Room that macOS counts late lets the music rise once more.
    mutating func end(hasRoom: Bool) {
        work = hasRoom ? .free : .less
        guard hasRoom else { return }
        if now == nil { (wish, isStraight) = (.answer, true) }
        // The quiet end before a silence is heard to its end, and then it rises.
        if now?.part == .quiet { isStraight = true }
    }
    mutating func stop() {
        work = .stop
        // Before the first note there is nothing to end.
        wish = now == nil ? nil : .quiet
    }

    /// Nothing more is played until something happens again.
    mutating func leave() { (work, now, wish, isPushed, isStraight) = (.none, nil, nil, false, false) }

    // MARK: The way

    private enum Turn { case on, rings, to(MusicPart) }
    /// Where to, when so many bars of a part have been played.
    private func turn(_ part: MusicPart, _ bars: Int, isLast: Bool) -> Turn {
        let isOver = work == .free || work == .less
        switch part {
        case .answer: return .to(isStraight ? .rise : calm)
        case .calm, .lone:
            if work == .less { return .to(.quiet) }
            // Long work: two peaks were heard, now a minute of silence.
            if isLast, work == .erase, peaks > 1, rest > 30 { return .to(.quiet) }
            if work == .free || work == .erase && (peaks == 0 || isLast || bars >= 4 && rest <= 7) { return .to(.rise) }
            return !isLast ? .on : .to(work == .wait ? .quiet : part.other)
        case .rise: return !isLast ? .on : .to(work != .free ? peak : peaks > 0 ? .light : .short)
        case .peak, .lighter:
            if isLast { return .to(work == .free ? .light : work == .less ? .quiet : rest <= 5 ? part.other : calm) }
            // Four bars of it at least, so that nobody misses what the rise promised.
            return isOver && bars % 2 == 1 && bars > 1 ? .to(work == .free ? .question : .quiet) : .on
        case .question: return .to(work == .free ? .light : peak)
        // These ring out by themselves.
        case .light, .short, .quiet, .stroke: return !isLast ? .on : part == .quiet && work == .free ? .to(.answer) : .rings
        }
    }

    /// Asked for every sixteenth of a bar. Tells what begins on it.
    mutating func step(rest: Double) -> [Event] {
        self.rest = rest
        var out: [Event] = []
        now?.step += 1
        if let wish {
            // Whoever stops it hears that on the beat, a new clean-up at once.
            if let now {
                guard work != .stop || now.step % 4 == 0 else { return out }
                out.append(.cut(now.part, work == .stop ? 0.3 : 0.15))
            }
            self.wish = nil
            go(wish, &out)
        } else if let now {
            let (part, step) = now, isLast = step >= part.long
            if isPushed, step % 4 == 0 {
                isPushed = false
                if part.isCalm, 1..<13 ~= step % Self.bar { out.append(.begins(.stroke)) }
            }
            guard step % Self.bar == 0 || isLast else { return out }
            let turn = turn(part, step / Self.bar, isLast: isLast)
            if case .on = turn { return out }
            if !isLast { out += [.cut(part, 0), .ring(part, bar: step / Self.bar)] }
            if case .to(let next) = turn { go(next, &out) } else { self.now = nil }
        } else if work == .erase {
            hush -= 1
            if hush < 0 || rest <= 9 { (wish, isStraight) = (.answer, true) }
        }
        return out
    }
    private mutating func go(_ part: MusicPart, _ out: inout [Event]) {
        if part.isPeak { (peaks, peak) = (peaks + 1, part.other) }
        if part.isCalm { calm = part.other }
        if part == .quiet { hush = 28 * Self.bar }
        if part != .answer { isStraight = false }
        now = (part, 0)
        out.append(.begins(part))
    }
}
