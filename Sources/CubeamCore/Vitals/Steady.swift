import Foundation

/// Decides when a figure that is read twice a second may change on the screen.
/// Small trembling is not shown, a real change is smoothed a little, and a big one is shown at once.
public struct Steady: Sendable, Equatable {
    /// The smallest change worth showing, and the one that is not smoothed.
    public let band: Double, big: Double
    /// Follows the readings. The line of the processor is drawn after it.
    public private(set) var smooth: Double?
    /// What stands on the screen.
    public private(set) var shown = 0.0
    private var slope = 0.0, at = -TimeInterval.infinity

    public init(band: Double, big: Double) { (self.band, self.big) = (band, big) }

    /// Per cent, gigabytes, megabytes a second, turns a minute.
    public static let processor = Steady(band: 2, big: 9), memory = Steady(band: 0.1, big: 0.6), swap = Steady(band: 0.1, big: 0.5)
    public static let down = Steady(band: 0.4, big: 2.5), up = Steady(band: 0.1, big: 0.8)
    public static let share = Steady(band: 1, big: 7), sum = Steady(band: 0.01, big: 1), fan = Steady(band: 50, big: 900)

    /// `time` in seconds. Readings come about every `gap`.
    public mutating func take(_ raw: Double, at time: TimeInterval, gap: Double = 0.5) {
        guard let old = smooth else { smooth = raw; shown = raw; at = time; return }
        var now = raw
        if abs(raw - old) >= big { slope = 0 } else {
            func ease(_ hertz: Double) -> Double { let r = 2 * .pi * hertz * gap; return r / (r + 1) }
            slope += ease(1) * ((raw - old) / gap - slope)
            now = old + ease(0.12 + 0.9 * abs(slope) / big) * (raw - old)
        }
        smooth = now
        // Next to nothing a small change is a big one: a figure must not stay up when nothing comes any more.
        let far = abs(now - shown), least = min(band, max(band / 8, max(now, shown) / 2))
        if far >= big || (far >= least && time - at >= 1) { shown = now; at = time }
    }
    /// The next reading is shown as it is.
    public mutating func forget() { self = Steady(band: band, big: big) }
}

/// The few figures of the first page of the panel, cheap enough to be read twice a second.
public struct Pulse: Sendable, Equatable {
    public var load = 0.0, cores: [Double] = [], memory = MemoryState(), down = 0.0, up = 0.0
    public init() {}
}

/// Reads the pulse while the panel is open. Used by one task at a time.
public final class PulseMeter: @unchecked Sendable {
    private let queue = DispatchQueue(label: "uz.cubeam.pulse", qos: .userInitiated)
    private var processor = ProcessorMeter(), flow: Flow?
    public init() {}

    /// Forgets the last reading, so that the first one is not an average of the whole pause.
    public func begin() { queue.async { [self] in _ = processor.read(); flow = Flow() } }

    public func read() async -> Pulse {
        await withCheckedContinuation { c in
            queue.async { [self] in
                var p = Pulse()
                if let l = processor.read() { p.load = l.total; p.cores = l.cores }
                p.memory = Kernel.memory()
                if flow == nil { flow = Flow() } else if let f = flow?.read() { p.down = f.down; p.up = f.up }
                c.resume(returning: p)
            }
        }
    }
}

extension Collection where Element == Second {
    /// macOS is moving memory to the disk and back right now. The size of the swap alone says nothing: it stays long after the need is gone.
    public func isSwapping(now: Date = .now) -> Bool {
        let last = filter { now.timeIntervalSince($0.at) <= 10 }, time = last.reduce(0) { $0 + Swift.max(1, $1.span) }
        return time > 0 && last.reduce(0) { $0 + $1.swapped * Swift.max(1, $1.span) } / time > 5_000_000
    }
}

extension BatteryState {
    /// It is plugged in and loses charge all the same: more goes out than comes in.
    public var isUnderfed: Bool { isPluggedIn && !isFull && (watts ?? 0) < -0.5 }
}
