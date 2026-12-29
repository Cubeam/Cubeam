import Foundation

/// The cube of the update page from moment to moment: the jokes one after another, and the light that comes with a new version.
/// Times are handed in, so that all of it can be tried without a picture.
public struct NewsShow: Sendable {
    public enum Stage: Equatable, Sendable { case news, looking, loading, checking, waiting, installing, failed }

    /// A little quicker than the acts were written.
    static let pace: Float = 1.2
    /// Before the first joke, and between two.
    static let before: Float = 1, between: Float = 0.2
    /// A pointer that only passes over the rows starts nothing.
    static let dwell: Float = 0.08
    /// An act that is cut short flows into what comes next.
    static let flow: Float = 0.28
    /// How long the light takes to go down before that of the new version rises.
    static let ebb: Float = 0.5

    public private(set) var stage = Stage.news
    public private(set) var pose = NewsPose()
    /// The row that is lit: whose joke is on, or the one pointed at.
    public private(set) var lit: Int?
    /// Whoever asked macOS for less motion sees every state at once, and no jokes.
    public var isStill = false {
        didSet { if isStill, !oldValue { (act, soon, leaving, queue) = (nil, nil, nil, []); lit = held } }
    }

    /// One for each row, nil where nobody is named.
    private var acts: [NewsAct?] = []
    private var act: (row: Int, t: Float)?
    private var queue: [Int] = [], pause: Float = 0
    private var held: Int?, soon: (row: Int, left: Float)?
    private var leaving: (pose: NewsPose, t: Float)?
    /// Where the cube is between the stages.
    private var base = NewsPose(), clock: Float = 0

    public init() {}

    /// The page has come up with these rows. `plays`: they play once by themselves.
    public mutating func begin(_ acts: [NewsAct?], plays: Bool) {
        if act != nil { cut() }
        self.acts = acts
        (act, soon, held, lit) = (nil, nil, nil, nil)
        queue = plays && !isStill ? acts.indices.filter { acts[$0] != nil } : []
        pause = Self.before
    }

    public mutating func enter(_ next: Stage) {
        guard next != stage else { return }
        cut()
        (act, soon, held, lit, queue) = (nil, nil, nil, nil, [])
        stage = next
        clock = 0
        base.yaw = 0
        base.scan = 9
    }

    /// The pointer or the keys have come to a row, or left them all.
    public mutating func hold(_ row: Int?) {
        guard stage == .news, held != row else { return }
        held = row
        soon = nil
        guard let row, acts.indices.contains(row), acts[row] != nil else {
            if act == nil { lit = nil }
            return
        }
        queue = []
        if isStill || act?.row == row { lit = row } else { soon = (row, Self.dwell) }
    }
    /// A press plays it once more.
    public mutating func press(_ row: Int) {
        guard stage == .news, !isStill, act == nil, acts.indices.contains(row), acts[row] != nil else { return }
        queue = []
        play(row)
    }

    private mutating func cut() { leaving = isStill ? nil : (pose, 0) }
    private mutating func play(_ row: Int) {
        if act != nil { cut() }
        soon = nil
        act = (row, 0)
        lit = row
    }

    /// Moves everything on by so many seconds. `done`: how much of the new version is here, 0...1. False once the next picture would be the same as this one.
    public mutating func step(_ dt: Float, done: Double = 0) -> Bool {
        clock += dt
        var moves = work(dt, Float(done)), p = base
        if stage == .news {
            if let s = soon { if s.left <= dt { play(s.row) } else { soon?.left -= dt; moves = true } }
            if act == nil, !queue.isEmpty {
                pause -= dt
                moves = true
                if pause <= 0 { play(queue.removeFirst()) }
            }
            if let now = act, let kind = acts[now.row] {
                let t = now.t + dt * Self.pace
                moves = true
                if t < kind.long { act?.t = t; p = base.adding(kind.pose(t)) } else {
                    act = nil
                    pause = Self.between
                    lit = held
                }
            }
        }
        if var l = leaving {
            l.t += dt
            moves = true
            if l.t < Self.flow { p = l.pose.mixed(p, NewsAct.smooth(l.t / Self.flow)); leaving = l } else { leaving = nil }
        }
        pose = p
        return moves
    }

    /// The stage itself, without the jokes.
    private mutating func work(_ dt: Float, _ done: Float) -> Bool {
        var moves = false
        func ease(_ now: inout Float, _ goal: Float, _ rate: Float) {
            now += (goal - now) * (isStill ? 1 : 1 - exp(-dt * rate))
            if abs(now - goal) < 0.002 { now = goal } else { moves = true }
        }
        switch stage {
        case .news:
            ease(&base.gap, 0.07, 7); ease(&base.light, 0.8, 7); ease(&base.level, 1.2, 7)
        case .loading:
            ease(&base.gap, 0.075, 5); ease(&base.light, 1.1, 5)
            // The light of the old version goes down first, then the new one rises with every megabyte.
            let height = max(-1.04, -1.04 + 2.1 * min(1, max(0, done)))
            if clock < Self.ebb, !isStill {
                base.level = 1.1 - 2.14 * NewsAct.smooth(clock / Self.ebb)
                moves = true
            } else { ease(&base.level, height, 8) }
        case .looking, .checking:
            ease(&base.gap, 0.075, 5); ease(&base.light, 0.7, 8)
            base.level = 1.2
            // A bright line goes down the cube, again and again.
            if !isStill { base.scan = 1.15 - 2.3 * (clock / 0.95).truncatingRemainder(dividingBy: 1); moves = true }
        case .waiting:
            ease(&base.gap, 0.075, 5); ease(&base.light, 0.7, 8); ease(&base.level, 1.2, 8)
        case .installing:
            base.level = 1.2
            guard !isStill else { (base.gap, base.light) = (0, 1.5); break }
            // It shuts, and the whole cube turns once.
            base.gap = 0.075 * (1 - NewsAct.smooth((clock - 0.25) / 0.45))
            base.light = 0.7 + 0.8 * NewsAct.smooth(clock / 0.3)
            base.yaw = 2 * .pi * NewsAct.smooth((clock - 0.6) / 1.5)
            moves = clock < Self.turned
        case .failed:
            ease(&base.level, -1.1, 4); ease(&base.gap, 0.075, 6); ease(&base.light, 1, 5)
        }
        return moves
    }
    /// How long the last turn takes. Nothing may restart before it.
    public static let turned: Float = 2.1
}
