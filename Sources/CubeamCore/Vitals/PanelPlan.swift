import CoreGraphics

/// Which cards the panel under the menu bar puts side by side, how wide each is, and how high the panel is then. A row is always full: a card with little to say gives its room to one that has something, and a card nobody wants leaves none behind.
public enum PanelPlan {
    /// By the names they have in the settings. `fan` comes with the heat and is not chosen by itself.
    public enum Card: String, Sendable, Hashable, CaseIterable { case processor, memory, disk, charge, heat, trash, net, projects, fan }
    public struct Cell: Sendable, Equatable, Identifiable {
        public let card: Card, width: CGFloat
        public var id: Card { card }
        init(_ card: Card, _ width: CGFloat) { (self.card, self.width) = (card, width) }
    }
    /// A row keeps its place among the four, whoever stands in it.
    public struct Row: Sendable, Equatable, Identifiable {
        public let id: Int, height: CGFloat, cells: [Cell]
    }
    /// What this Mac has to show.
    public struct Offer: Sendable, Equatable {
        /// The Mac's own battery and the devices with one, and what macOS tells or does not tell.
        public var charges: Int, hasHeat: Bool, hasFan: Bool, hasTrash: Bool, hasProjects: Bool
        public init(charges: Int = 1, hasHeat: Bool = true, hasFan: Bool = false, hasTrash: Bool = true, hasProjects: Bool = true) {
            (self.charges, self.hasHeat, self.hasFan, self.hasTrash, self.hasProjects) = (charges, hasHeat, hasFan, hasTrash, hasProjects)
        }
    }
    /// A whole row, the air between two cards, and the narrowest card, in points.
    public static let whole: CGFloat = 376, gap: CGFloat = 8, narrow: CGFloat = 120
    /// The line at the top with the one at the foot.
    public static let frame: CGFloat = 58 + 46

    // MARK: Which

    /// Those that can be chosen here, in the order they stand in.
    public static func choice(on mac: Offer) -> [Card] {
        [.processor, .memory, .disk, .charge] + (mac.hasHeat ? [.heat] : []) + (mac.hasTrash ? [.trash] : []) + [.net] + (mac.hasProjects ? [.projects] : [])
    }
    /// The word of the person holds, and a card they said nothing about follows the Mac. The disk is what Cubeam is for, so it always stands.
    public static func shown(_ asked: [Card: Bool], on mac: Offer) -> Set<Card> {
        func holds(_ c: Card, _ usual: Bool) -> Bool { asked[c] ?? usual }
        // Three with a charge need the whole row.
        let charge = holds(.charge, mac.charges > 0 || !mac.hasHeat), heat = mac.hasHeat && holds(.heat, mac.charges < 3 || !charge), trash = mac.hasTrash && holds(.trash, false)
        var out: Set<Card> = [.disk]
        for c in [Card.processor, .memory, .net] where holds(c, true) { out.insert(c) }
        if mac.hasProjects, holds(.projects, true) { out.insert(.projects) }
        if charge { out.insert(.charge) }
        if heat { out.insert(.heat) }
        if trash { out.insert(.trash) }
        if heat, !charge, !trash, mac.hasFan { out.insert(.fan) }
        return out
    }

    // MARK: Where

    public static func rows(_ asked: [Card: Bool], on mac: Offer) -> [Row] {
        let all = shown(asked, on: mac)
        func spread(_ cards: [Card]) -> [Cell] {
            let here = cards.filter(all.contains), n = CGFloat(here.count)
            return here.map { Cell($0, (whole - gap * (n - 1)) / n) }
        }
        var low = spread([.heat, .fan, .trash])
        if all.contains(.charge) {
            // The others take the narrowest place, and the charges all that is left.
            low = low.map { Cell($0.card, narrow) }
            low.insert(Cell(.charge, whole - CGFloat(low.count) * (narrow + gap)), at: 0)
        }
        let four = [Row(id: 0, height: 134, cells: spread([.processor])), Row(id: 1, height: 152, cells: spread([.memory, .disk])), Row(id: 2, height: 78, cells: low), Row(id: 3, height: 138, cells: spread([.net, .projects]))]
        return four.filter { !$0.cells.isEmpty }
    }
    public static func height(of rows: [Row]) -> CGFloat { frame + rows.reduce(0) { $0 + $1.height } + gap * CGFloat(max(0, rows.count - 1)) }

    /// How many charges stand side by side in a card of this width.
    public static func places(in width: CGFloat) -> Int { max(1, Int((width + gap) / (narrow + gap))) }
    /// Which of them stand there when there are more: whoever runs out comes before the rest, and nobody changes the order.
    public static func fitting(_ runsOut: [Bool], in places: Int) -> [Int] {
        let all = runsOut.indices
        return (all.filter { runsOut[$0] } + all.filter { !runsOut[$0] }).prefix(places).sorted()
    }
}

extension Program {
    /// Who holds the most memory, macOS aside. Whoever has been named stays named until somebody has clearly more, so that two alike do not take turns.
    public static func heaviest(_ all: [Program], before: Running.ID?, margin: Int64) -> Running.ID? {
        let own = all.filter { !$0.isSystem && $0.memory > 0 }
        guard let top = own.max(by: { ($0.memory, $1.id.pid) < ($1.memory, $0.id.pid) }) else { return nil }
        if let old = own.first(where: { $0.id == before }), top.memory <= old.memory + margin { return old.id }
        return top.id
    }
}

extension SensorReading {
    /// Every look finds another tenth of a degree. The figure stays until it has really moved, and is then the same in the panel and in the menu bar.
    public mutating func settle(after old: SensorReading?) {
        if let was = old?.chip, let now = chip, abs(now - was) < 1.5 { chip = was }
    }
}
