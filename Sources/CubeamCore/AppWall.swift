import Foundation

/// The apps on the cube, each on a tile of its own: two sides of nine tiles, read as words are, six in a row over both sides.
public enum AppWall {
    public static let room = 18, row = 6

    /// Those nobody opened for a month, the longest first: the same rows in the same order as in the list under "Bir oy oçilmagan".
    public static func idle(_ apps: [InstalledApp], now: Date = .now) -> [InstalledApp] { FlatList(apps: apps, only: .month, order: .date, now: now).apps }

    /// The tiles for so many, the first in the top row. A row that is not full stands around the edge in the middle, and an odd one leans to the left.
    public static func seats(_ count: Int) -> [Int] {
        let count = min(room, max(0, count))
        return (0..<count).map { i in
            let own = min(row, count - i / row * row)
            return i / row * row + (row - own) / 2 + i % row
        }
    }
}

/// What is drawn in the picture of an app, without the ground it is drawn on, so that it can be seen in the one ink of the cube.
public enum PictureInk {
    /// From a square of so many points, four bytes each, red first, colours as they are and not dimmed by what shines through. 255 where the ink is full.
    public static func cut(_ p: [UInt8], side: Int) -> [UInt8] {
        precondition(p.count == side * side * 4)
        let edge = Int((Double(side) * 0.12).rounded()), skip = side / 9
        // The ground is the colour seen most along the inner rim. A picture without a plate behind it has nothing there, and stands on what it has most of itself.
        let rim = (edge + skip..<side - edge - skip).flatMap { i in [(i, edge), (i, side - 1 - edge), (edge, i), (side - 1 - edge, i)] }
        let plate = ground(p, side, rim, least: 0.3), whole = plate == nil ? ground(p, side, (0..<side).flatMap { y in (0..<side).map { ($0, y) } }, least: 0.01) : nil
        guard let ground = plate ?? whole else { return [UInt8](repeating: 0, count: side * side) }
        // Past this line lies the edge of the plate with its glint and its shadow, which is no part of the drawing. Rounder than the plate, so that it stays as far from the edge in the corners.
        let half = Double(side) / 2, reach = Double(side) * 0.385
        func isOnPlate(_ x: Int, _ y: Int) -> Bool { pow(abs(Double(x) + 0.5 - half) / reach, 4) + pow(abs(Double(y) + 0.5 - half) / reach, 4) < 1 }
        var far = [Double](repeating: 0, count: side * side)
        for y in 0..<side {
            for x in 0..<side where plate == nil || isOnPlate(x, y) {
                let at = (y * side + x) * 4, r = (Double(p[at]) - ground.0) * 0.9, g = (Double(p[at + 1]) - ground.1) * 1.2, b = (Double(p[at + 2]) - ground.2) * 0.7
                far[y * side + x] = (r * r + g * g + b * b).squareRoot() * Double(p[at + 3]) / 255
            }
        }
        // A plate runs from one shade into another, and that is not drawn on it. A thin word covers hardly more than two points in a hundred, and the shade must not be measured against itself then.
        let most = max(60, far.sorted()[Int(Double(far.count) * 0.98)])
        return far.indices.map { i in
            let drawn = min(1, max(0, (far[i] / most - 0.2) / 0.5))
            return UInt8((plate == nil ? max(drawn, 0.4) * Double(p[i * 4 + 3]) : drawn * 255).rounded())
        }
    }

    /// The colour most of these points have, taken together by shades of sixteen. nil when too few of them have any.
    private static func ground(_ p: [UInt8], _ side: Int, _ points: [(Int, Int)], least: Double) -> (Double, Double, Double)? {
        var seen: [Int: (n: Double, r: Double, g: Double, b: Double)] = [:], count = 0
        for (x, y) in points {
            let at = (y * side + x) * 4
            guard p[at + 3] >= 200 else { continue }
            let key = Int(p[at] >> 4) << 8 | Int(p[at + 1] >> 4) << 4 | Int(p[at + 2] >> 4), old = seen[key] ?? (0, 0, 0, 0)
            seen[key] = (old.n + 1, old.r + Double(p[at]), old.g + Double(p[at + 1]), old.b + Double(p[at + 2]))
            count += 1
        }
        // Of two shades seen equally often always the same one, or the picture would change by chance.
        guard Double(count) >= least * Double(points.count), let best = seen.max(by: { ($0.value.n, $1.key) < ($1.value.n, $0.key) })?.value else { return nil }
        return (best.r / best.n, best.g / best.n, best.b / best.n)
    }
}
