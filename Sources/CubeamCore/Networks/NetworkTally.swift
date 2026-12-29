import Foundation

/// One way out of this Mac: a card with a router behind it.
struct NetworkLink: Sendable, Equatable {
    /// macOS's number of the card. It stays the same until the Mac is started again.
    var card: UInt32
    var marks: NetworkMarks
    /// macOS says that somebody pays for it by the gigabyte.
    var isMetered = false
}

/// Turns counters that only grow into figures for each network. Knows nothing of the system, so that it can be tried out with made-up seconds.
///
/// It is written to the disk whole. When the menu bar is started again a moment later, an update for one, it goes on where the last one stopped.
struct NetworkTally: Codable, Sendable {
    struct Count: Codable, Sendable, Equatable { var down: UInt64 = 0, up: UInt64 = 0 }
    /// What is known about one card.
    private struct Line: Codable, Sendable {
        /// Where it is joined. Only marks that have stood still for a while are believed: while the Mac changes networks,
        /// macOS may for a moment show the new Wi-Fi together with the old router, and two networks would become one for good.
        var trace: Int?, marks: NetworkMarks?
        /// Marks that have just appeared, since when, and what has passed under them.
        var fresh: NetworkMarks?, since = 0.0, held = NetworkBook.Use()
        var meteredSince: Double?
    }

    var book = NetworkBook()
    private var boot = "", now = 0.0, awake = 0.0
    private var counts: [UInt32: Count] = [:], lines: [UInt32: Line] = [:]
    /// When the present stay was last seen to go on.
    private var stayed = 0.0
    /// Goes up when the Mac joins or leaves a network.
    private(set) var turns = 0
    private enum CodingKeys: CodingKey { case book, boot, now, awake, counts, lines, stayed }

    /// Seconds: until marks are believed, until a network without a router's address is taken as it is, and how long a break may last.
    static let settling = 5.0, nameless = 30.0, patience = 600.0

    init() {}

    /// Before the first look of a new process. What was true before the Mac was started again, or long ago, is not true any more.
    mutating func wakeUp(boot: String, awake: Double) {
        if self.boot != boot || awake < self.awake || awake - self.awake > Self.patience { counts = [:]; lines = [:]; book.isOn = false }
        if self.boot != boot { book.stay = nil }
        self.boot = boot
    }

    /// `links`: the one the Mac goes out by comes first. `now` goes on while the Mac sleeps, `awake` does not.
    mutating func note(_ counts: [UInt32: Count], _ links: [NetworkLink], now: Double, awake: Double, at date: Date) {
        defer { self.counts = counts; self.now = now; self.awake = awake }
        let isFirst = self.counts.isEmpty, passed = isFirst ? 0 : max(0, awake - self.awake), slept = isFirst ? 0 : max(0, now - self.now - passed)
        // After a sleep or a pause nobody knows on which side of a change the bytes went by.
        let isShort = slept < 1 && passed < Self.settling * 3
        let day = DiskHistory.day(date), main = links.first?.card
        book.isOn = false
        let joined = links.map(\.card)
        for card in joined + lines.keys.filter({ !joined.contains($0) }) {
            let link = links.first { $0.card == card }
            var line = lines[card] ?? Line(), use = NetworkBook.Use()
            if let a = self.counts[card], let b = counts[card] {
                use.down = Self.passed(a.down, b.down); use.up = Self.passed(a.up, b.up)
            }
            if card == main { use.seconds = passed }

            guard let link else {
                // Gone. What passed since the last look did so before that.
                if let trace = line.trace, line.fresh == nil, isShort { give(use, to: trace, on: day, counts: book.stay?.trace == trace) }
                if line.trace != nil { turns += 1 }
                lines[card] = nil
                continue
            }
            let isStill = link.marks == line.marks
            if isStill {
                use += line.held
                line.fresh = nil; line.held = .init()
            } else if link.marks != line.fresh {
                if let trace = line.trace, line.fresh == nil {
                    if isShort { give(use, to: trace, on: day, counts: book.stay?.trace == trace) }
                } else { line.held += use }
                use = .init()
                line.fresh = link.marks; line.since = awake
            } else {
                line.held += use
                use = .init()
                if awake - line.since >= (link.marks.router == nil ? Self.nameless : Self.settling) {
                    line.trace = book.join(link.marks)
                    line.marks = link.marks
                    use = line.held
                    line.fresh = nil; line.held = .init(); line.meteredSince = nil
                    turns += 1
                }
            }
            if line.fresh == nil, let trace = line.trace {
                line.meteredSince = link.isMetered ? line.meteredSince ?? awake : nil
                // Right after a change macOS may still speak of the network before.
                if let since = line.meteredSince, awake - since >= Self.settling { book.markHotspot(trace) }
                if card == main { stay(on: trace, awake: awake, at: date.addingTimeInterval(-use.seconds)) }
                give(use, to: trace, on: day, counts: card == main)
            }
            lines[card] = line
        }
    }

    /// The counters may start over every 4 GB, see `NetworkMeter`. A card that was pulled out and put back counts from nothing.
    static func passed(_ a: UInt64, _ b: UInt64) -> Int64 {
        if b >= a { return Int64(clamping: b - a) }
        let round: UInt64 = 1 << 32
        guard a < round else { return 0 }
        let over = round - a + b
        return over < round / 2 ? Int64(over) : 0
    }

    private mutating func give(_ use: NetworkBook.Use, to trace: Int, on day: Int, counts isMain: Bool) {
        book.add(use, to: trace, on: day)
        if isMain { book.stay?.use += use }
    }

    /// A new stay begins with another network, or with the same one after a longer break. Sleep is not a break: whoever opens the lid is still where they were.
    private mutating func stay(on trace: Int, awake: Double, at date: Date) {
        if let now = book.stay, awake - stayed <= Self.patience, book.isOneNetwork(now.trace, trace) { book.stay?.trace = trace }
        else { book.stay = .init(trace: trace, began: date) }
        stayed = awake
        book.isOn = true
    }
}
