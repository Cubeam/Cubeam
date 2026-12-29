import CoreGraphics

/// Which cards the panel under the menu bar puts side by side, and how wide each is. A row is always full: a card with little to say gives its room to one that has something.
public enum PanelPlan {
    public enum Card: Sendable, Hashable { case charge, heat, fan }
    public struct Cell: Sendable, Equatable, Identifiable {
        public let card: Card, width: CGFloat
        public var id: Card { card }
        init(_ card: Card, _ width: CGFloat) { (self.card, self.width) = (card, width) }
    }
    /// A whole row, the air between two cards, and the narrowest card, in points.
    public static let whole: CGFloat = 376, gap: CGFloat = 8, narrow: CGFloat = 120
    public static var half: CGFloat { (whole - gap) / 2 }

    /// The row of everything that has a charge. Three need all of it, and the heat stands beside fewer. A Mac without a battery and without devices shows its heat and its fans instead.
    public static func middle(charges: Int, hasHeat: Bool, hasFan: Bool) -> [Cell] {
        if charges > 2 || !hasHeat { return [Cell(.charge, whole)] }
        if charges > 0 { return [Cell(.charge, whole - gap - narrow), Cell(.heat, narrow)] }
        return hasFan ? [Cell(.heat, half), Cell(.fan, half)] : [Cell(.heat, whole)]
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
