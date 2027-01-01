import Foundation

/// Whether the intro is played when the app opens. It belongs to the very first start, and to whoever asks for it.
public struct IntroCall: Sendable {
    public enum Answer: Sendable { case play, wait, home }
    /// Nobody has opened Cubeam on this Mac before.
    public var isFirst = false
    /// It was opened from the install window: the first start from its own place is still to come.
    public var isInstalling = false
    /// Less motion is wanted, or the screen is read aloud.
    public var isStill = false, isSpoken = false
    /// Something else was asked for: a page from the menu bar, or the daily look at the disk.
    public var isCalledAway = false
    public init() {}

    /// `wait`: not now, and the first start stays ahead.
    public var answer: Answer {
        guard isFirst else { return .home }
        if isInstalling { return .wait }
        return isStill || isSpoken || isCalledAway ? .home : .play
    }
}

/// How large the intro is drawn, so that it goes smoothly on every Mac. The share is that of its full size, along each side.
public enum IntroPace {
    /// The smallest size, and one step down to it.
    public static let least = 0.55, step = 0.8
    /// Longer than this takes more than half of a picture's time. And longer than the second it would stutter at any size.
    public static let easy = 9.0, most = 14.0

    public enum Answer: Equatable, Sendable { case play, smaller(Double), no }
    /// `ms`: how long the chip works on the heaviest picture at this share.
    public static func answer(ms: Double, at share: Double) -> Answer {
        if ms <= easy { return .play }
        if let next = next(share) { return .smaller(next) }
        return ms > most ? .no : .play
    }
    public static func next(_ share: Double) -> Double? { share > least + 0.001 ? max(least, share * step) : nil }

    /// Late pictures while it is played. One alone is nobody's fault, and many within a second are.
    public struct Late: Sendable {
        public static let many = 12, late = 0.025
        private var times: [Double] = []
        public private(set) var count = 0
        public init() {}
        /// `gap`: since the picture before. True when it has to become lighter, and then the count begins anew.
        public mutating func add(_ gap: Double, at now: Double) -> Bool {
            guard gap > Self.late else { return false }
            count += 1
            times = times.filter { now - $0 < 1 } + [now]
            guard times.count >= Self.many else { return false }
            times = []
            return true
        }
    }
}
