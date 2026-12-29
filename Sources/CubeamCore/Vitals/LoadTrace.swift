import Foundation

/// The line of the processor. It follows the readings like a pen on a spring: it starts at once, never goes past its goal, and what is drawn does not change any more.
/// Times are seconds of any clock that only goes forward.
public struct LoadTrace: Sendable, Equatable {
    /// A point stands every so many seconds, and the line remembers the last `keep`.
    public static let step = 0.2
    let keep: Double
    /// When the first point stands.
    public private(set) var start: Double
    public private(set) var points: [Double] = []
    private var pen: Pen, at: Double, goal: Double

    public init(at time: Double, value: Double, keep: Double = 330) {
        (start, at, goal, self.keep) = (time, time, value, keep)
        pen = Pen(x: value)
    }

    /// A new reading: from here the pen goes to it.
    public mutating func take(_ value: Double, at time: Double) {
        write(until: time)
        goal = value
    }
    private mutating func write(until time: Double) {
        guard time > at else { return }
        while case let q = start + Double(points.count) * Self.step, q <= time { points.append(pen.after(q - at, to: goal).x) }
        pen = pen.after(time - at, to: goal)
        at = time
        let old = points.count - Int(keep / Self.step)
        // In larger pieces, so that it is seldom done.
        if old > 100 { points.removeFirst(old); start += Double(old) * Self.step }
    }

    /// Where the line will go if nothing new comes: the points after the last one.
    public func ahead(_ seconds: Double) -> [Double] {
        var out: [Double] = []
        while case let q = start + Double(points.count + out.count) * Self.step, q <= at + seconds { out.append(pen.after(max(0, q - at), to: goal).x) }
        return out
    }
    /// The height at a time that has passed.
    public func value(at time: Double) -> Double {
        guard let last = points.last else { return pen.x }
        let q = (time - start) / Self.step, i = Int(q.rounded(.down))
        if i < 0 { return points[0] }
        guard i + 1 < points.count else { return time >= at ? pen.x : last }
        return points[i] + (points[i + 1] - points[i]) * (q - Double(i))
    }

    private struct Pen: Sendable, Equatable {
        var x: Double, v = 0.0
        func after(_ dt: Double, to goal: Double) -> Pen {
            let w = 2 / 0.62, e = exp(-w * dt), d = x - goal, k = (v + w * d) * dt
            return Pen(x: goal + (d + k) * e, v: (v - w * k) * e)
        }
    }
}

/// Finds the hills of the processor's line second by second, so that a name once put on a hill stays where it is.
public struct Hills: Sendable {
    /// So much above the ground before it is a hill, in shares of the whole processor.
    static let rise = 0.12
    private var recent: [Second] = [], ground: Double?, top = 0.0, since = Date.distantPast
    public init() {}

    /// The second where the name belongs, when a hill has just been recognised.
    public mutating func take(_ s: Second) -> Second? {
        if let last = recent.last, s.at.timeIntervalSince(last.at) > 5 { recent = []; ground = nil }
        recent.append(s)
        recent.removeAll { s.at.timeIntervalSince($0.at) > 20 }
        guard recent.count >= 6 else { return nil }
        let now = mean(recent.count - 3)
        if let low = ground {
            top = max(top, now)
            // Down again, or so long up that this is the new ground.
            if now < low + (top - low) * 0.5 || s.at.timeIntervalSince(since) > 45 { ground = nil; recent = Array(recent.suffix(3)) }
            return nil
        }
        let low = (0...(recent.count - 3)).map(mean).min() ?? now
        guard now >= low + Self.rise, now >= 0.18 else { return nil }
        (ground, top, since) = (low, now, s.at)
        return s
    }
    private func mean(_ i: Int) -> Double { (recent[i].load + recent[i + 1].load + recent[i + 2].load) / 3 }
}
