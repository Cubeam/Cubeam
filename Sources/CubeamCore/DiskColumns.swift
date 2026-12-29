import Foundation

/// The plan of the disk as columns that make one block: where each of them stands and how high it is. A column is 1 wide here.
/// The largest stands at the back in the middle and no higher one stands before a lower one, so every name can be read. The left and the right are the same.
public struct DiskColumns: Equatable, Sendable {
    /// Where a column stands: `x` to the right and `z` towards the reader, from the middle of the block.
    public struct Seat: Equatable, Sendable {
        public var x: Float, z: Float
        public init(x: Float, z: Float) { (self.x, self.z) = (x, z) }
    }
    /// The same place while the columns are still one cube, 3 wide and 3 deep: without a gap, however many they are.
    public struct Tile: Equatable, Sendable { public var x: Float, z: Float, wide: Float, deep: Float }

    /// More would be too small to read. The rest of the things are one column then.
    public static let most = 9
    /// The room between two columns.
    public static let gap: Float = 0.05
    /// Even the smallest has a height, or it could not be pressed. All above that is its size.
    public static let low: Float = 0.16, high: Float = 1.55
    /// How steeply the reader looks down on them.
    public static let angle: Float = 46 * .pi / 180

    /// Those of the things in the order they were given in.
    public let seats: [Seat], tiles: [Tile], heights: [Float]

    /// `shares`: of the largest, 0...1, the largest first. `hasRest`: the last one is all that has no column of its own.
    public init(shares: [Float], hasRest: Bool = false) {
        let n = min(Self.most, shares.count)
        heights = shares.prefix(n).map { Self.low + Self.high * min(1, max(0, $0)) }
        let all = Self.places(n)
        var order = Array(all.indices)
        if hasRest, n > 1 { order = Self.withRest(heights) }
        seats = order.map { all[$0].seat }
        tiles = order.map { all[$0].tile }
    }

    /// How many stand in each row, from the back to the front.
    static func rows(_ n: Int) -> [Int] {
        switch n {
        case ...0: []
        case 1...3: [n]
        case 4: [2, 2]
        case 5: [3, 2]
        case 6: [3, 3]
        case 7: [3, 3, 1]
        case 8: [3, 3, 2]
        default: [3, 3, 3]
        }
    }
    /// By size: the middle of a row first, then its left and its right.
    private static func places(_ n: Int) -> [(seat: Seat, tile: Tile)] {
        let rows = rows(n), deep = 3 / Float(max(1, rows.count))
        return rows.enumerated().flatMap { r, count -> [(seat: Seat, tile: Tile)] in
            let z = Float(r) - Float(rows.count - 1) / 2, wide = 3 / Float(count)
            let xs: [Float] = count == 1 ? [0] : count == 2 ? [-0.5, 0.5] : [0, -1, 1]
            return xs.map { (Seat(x: $0, z: z), Tile(x: $0 * wide, z: z * deep, wide: wide, deep: deep)) }
        }
    }

    /// The rest is no thing of its own, so it never takes the high place in the middle: it stands at the right end of a row, the nearest one in which it hides no name.
    /// All the others keep their order around it.
    private static func withRest(_ heights: [Float]) -> [Int] {
        let n = heights.count, all = places(n).map(\.seat), rows = rows(n)
        var best: (order: [Int], lost: Float)?, end = n
        for count in rows.reversed() {
            var order = Array(0..<n)
            order.append(order.remove(at: end - 1))
            let lost = lost(order.map { all[$0] }, heights)
            if lost < (best?.lost ?? .infinity) - 0.0001 { best = (order, lost) }
            end -= count
        }
        return best?.order ?? Array(0..<n)
    }
    /// How much of the worst hidden top cannot be seen. 0 where every name is in sight.
    static func lost(_ seats: [Seat], _ heights: [Float]) -> Float {
        var most: Float = 0
        for (front, a) in zip(seats, heights) {
            for (back, b) in zip(seats, heights) where front.z - back.z > 0.5 && abs(front.x - back.x) < 1 {
                // The name stands in the middle of a top, so the edge in front of it may be lost.
                most = max(most, a - b - (front.z - back.z - 1 + 0.2) * tan(angle))
            }
        }
        return most
    }

    /// The one next to it that way, for the arrow keys.
    public func next(to i: Int, x: Float, z: Float) -> Int? {
        guard seats.indices.contains(i) else { return nil }
        let from = seats[i]
        var best: (i: Int, far: Float)?
        for (n, seat) in seats.enumerated() where n != i {
            let ahead = (seat.x - from.x) * x + (seat.z - from.z) * z, aside = abs((seat.x - from.x) * z) + abs((seat.z - from.z) * x)
            guard ahead > 0.1 else { continue }
            let far = ahead + aside * 2
            if far < (best?.far ?? .infinity) - 0.0001 { best = (n, far) }
        }
        return best?.i
    }

    /// How many things have a column of their own. `hasSmall`: there is more that is too small for a name.
    static func own(of count: Int, hasSmall: Bool) -> Int { count <= most && !hasSmall ? count : min(count, most - 1) }

    /// What has a column of its own and all the others, both with the largest first; what is too small for a name comes last. The free room is no thing: the title says how much there is.
    public static func parted(_ things: [DiskThing]) -> (own: [DiskThing], others: [DiskThing]) {
        let named = things.filter { $0.kind != .free && $0.kind != .small && $0.size > 0 }, small = things.filter { $0.kind == .small }, n = own(of: named.count, hasSmall: !small.isEmpty)
        return (Array(named.prefix(n)), named.dropFirst(n) + small)
    }
}
