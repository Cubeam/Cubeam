import CubeamCore
import Observation
import QuartzCore
import SwiftUI

/// The figures of the panel that move all the time. Kept apart from everything else, so that a new one draws only itself anew.
@MainActor @Observable final class PanelLive {
    /// Per cent, gigabytes, megabytes a second; as they stand on the screen.
    private(set) var load = 0.0
    private(set) var memory = 0.0
    private(set) var swap = 0.0
    private(set) var down = 0.0
    private(set) var up = 0.0
    private(set) var written = 0.0
    /// Gigabytes on this network since the Mac joined it, and today.
    private(set) var spent = 0.0
    private(set) var today = 0.0
    /// Every core, 0 to 1.
    private(set) var cores: [Double] = []
    /// Per cent of the whole processor by program, and gigabytes.
    private(set) var loads: [Running.ID: Double] = [:]
    private(set) var sizes: [Running.ID: Double] = [:]
    /// Turns a minute of every fan, in tens.
    private(set) var fans: [Double] = []
    /// Goes up with every reading.
    private(set) var beat = 0
    /// Whose names stand on the hills of the line, oldest first.
    private(set) var hills: [Hill] = []
    /// When the Mac stood still, by the clock of the line.
    private(set) var frozen: [Double] = []

    struct Hill: Identifiable, Equatable {
        var id: Date { second.at }
        let second: Second, time: Double, program: Program
        /// It also has room on the line of five minutes, where hills stand closer.
        let isRoomy: Bool
        /// Not a hill: here the Mac stood still because of it.
        var isFrozen = false
    }
    /// Those that have room on a line of so many seconds. Of two pictures of one app close by one stays, and a freeze comes before a hill.
    func hills(over window: Double) -> [Hill] {
        let near = window / 16, all = hills.filter { window <= 100 || $0.isRoomy }
        return all.enumerated().filter { i, h in
            h.isFrozen || !all.enumerated().contains { j, o in o.program.bundle == h.program.bundle && o.program.name == h.program.name && abs(o.time - h.time) < near && (o.isFrozen || j < i) }
        }.map(\.element)
    }

    @ObservationIgnored private(set) var trace = LoadTrace(at: CACurrentMediaTime(), value: 0)
    @ObservationIgnored private var steady: [Key: Steady] = [:]
    @ObservationIgnored private var people: [Running.ID: Steady] = [:]
    @ObservationIgnored private var weights: [Running.ID: Steady] = [:]
    @ObservationIgnored private var turns: [Steady] = []
    @ObservationIgnored private var finder = Hills()
    @ObservationIgnored private var found = Date.distantPast
    private enum Key { case load, memory, swap, down, up, spent, today, written }

    /// The first figures of an opening are shown as they are, and the line begins with what the recorder wrote down.
    func begin(_ past: [Second], moment: (Second) -> Moment?) {
        steady = [:]; people = [:]; weights = [:]; loads = [:]; sizes = [:]; turns = []; fans = []
        hills = []; frozen = []; finder = Hills(); found = .distantPast
        let now = CACurrentMediaTime(), date = Date.now
        func time(_ s: Second) -> Double { now + s.at.timeIntervalSince(date) }
        var level = Steady.processor
        trace = LoadTrace(at: past.first.map(time) ?? now, value: (past.first?.load ?? 0) * 100)
        for s in past {
            level.take(s.load * 100, at: time(s), gap: 1)
            trace.take(level.smooth ?? 0, at: time(s))
        }
        steady[.load] = level
        if let last = past.last { load = last.load * 100 }
        climb(past, moment)
    }

    /// Names the hills among new seconds.
    func climb(_ new: [Second], _ moment: (Second) -> Moment?) {
        let now = CACurrentMediaTime(), date = Date.now
        for s in new where s.at > found {
            found = s.at
            if s.isFrozen {
                let time = now + s.at.timeIntervalSince(date), m = moment(s)
                frozen.append(time)
                if let who = m?.culprit ?? m?.busiest(by: { $0.cpu }).first { hills.append(Hill(second: s, time: time, program: who, isRoomy: true, isFrozen: true)) }
            }
            guard let top = finder.take(s), let who = moment(top)?.busiest(by: { $0.cpu }).first else { continue }
            let last = hills.last { $0.isRoomy && !$0.isFrozen }
            // One name for one second.
            if hills.contains(where: { $0.id == top.at }) { continue }
            hills.append(Hill(second: top, time: now + top.at.timeIntervalSince(date), program: who, isRoomy: last.map { top.at.timeIntervalSince($0.second.at) > 26 } ?? true))
        }
        if let first = hills.first, date.timeIntervalSince(first.second.at) > 330 { hills.removeAll { date.timeIntervalSince($0.second.at) > 330 } }
        if let first = frozen.first, now - first > 330 { frozen.removeAll { now - $0 > 330 } }
    }

    func take(_ p: Pulse) {
        let t = CACurrentMediaTime()
        load = put(.load, p.load * 100, .processor, t)
        trace.take(steady[.load]?.smooth ?? 0, at: t)
        memory = put(.memory, Self.gigabytes(p.memory.used), .memory, t)
        swap = put(.swap, Self.gigabytes(p.memory.swap), .swap, t)
        down = put(.down, p.down / 1e6, .down, t)
        up = put(.up, p.up / 1e6, .up, t)
        // Columns that tremble say nothing.
        if cores.count != p.cores.count || zip(cores, p.cores).contains(where: { abs($0 - $1) > 0.06 }) {
            cores = cores.count == p.cores.count ? zip(cores, p.cores).map { abs($0 - $1) > 0.06 ? $1 : $0 } : p.cores
        }
        beat += 1
    }
    func take(spent: Int64, today: Int64) {
        let t = CACurrentMediaTime()
        self.spent = put(.spent, Double(spent) / 1e9, .sum, t)
        self.today = put(.today, Double(today) / 1e9, .sum, t)
    }
    func take(fans all: [Double]) {
        let t = CACurrentMediaTime()
        if turns.count != all.count { turns = all.map { _ in .fan } }
        for (i, v) in all.enumerated() { turns[i].take(v, at: t, gap: 2) }
        let new = turns.map { ($0.shown / 10).rounded() * 10 }
        if fans != new { fans = new }
    }
    func take(written bytes: Double) { written = put(.written, bytes / 1e6, .down, CACurrentMediaTime()) }
    /// Another network begins with a sum of its own.
    func forgetSums() { steady[.spent] = nil; steady[.today] = nil }

    /// Everybody at work, every two seconds.
    func take(_ all: [Program]) {
        let t = CACurrentMediaTime(), cores = Measure.cores
        func follow(_ old: inout [Running.ID: Steady], _ kind: Steady, _ value: (Program) -> Double) -> [Running.ID: Double] {
            var next: [Running.ID: Steady] = [:]
            for p in all { var s = old[p.id] ?? kind; s.take(value(p), at: t, gap: 2); next[p.id] = s }
            old = next
            return next.mapValues(\.shown)
        }
        loads = follow(&people, .share) { $0.cpu / cores * 100 }
        sizes = follow(&weights, .swap) { Self.gigabytes($0.memory) }
    }

    private func put(_ k: Key, _ raw: Double, _ kind: Steady, _ t: Double) -> Double {
        var s = steady[k] ?? kind
        s.take(raw, at: t)
        steady[k] = s
        return s.shown
    }
    /// Memory is counted in powers of two.
    static func gigabytes(_ bytes: Int64) -> Double { Double(bytes) / 1_073_741_824 }
}
