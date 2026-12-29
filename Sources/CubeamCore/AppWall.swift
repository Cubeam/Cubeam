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

/// Every icon leaves another margin around itself. On the cube they are all equally large, and nothing but the icon itself is seen on its tile.
public enum PictureEdge {
    /// The square around all that can be seen in a picture of so many points, four bytes each with the cover last: its upper left corner and its side. What is hardly there, such as a shadow, does not count. nil when nothing is.
    public static func square(_ p: [UInt8], side: Int) -> (x: Double, y: Double, side: Double)? {
        precondition(p.count == side * side * 4)
        var left = side, right = -1, top = side, low = -1
        for y in 0..<side {
            for x in 0..<side where p[(y * side + x) * 4 + 3] > 127 { (left, right, top, low) = (min(left, x), max(right, x), min(top, y), max(low, y)) }
        }
        guard right >= left else { return nil }
        let long = Double(max(right - left, low - top) + 1)
        return (Double(left + right + 1) / 2 - long / 2, Double(top + low + 1) / 2 - long / 2, long)
    }
}
