import Foundation

/// The ground an icon stands on. Its tile on the cube is painted with it all around, so that the app is a block of its own and not a sticker on ours.
public struct PictureGround: Sendable {
    /// The picture with its ground drawn out over the round corners to the very edges, without the bright line macOS draws around a plate.
    public let face: [UInt8]
    /// What most of the edge next to a point shows, as if the sign were not there: for the sides of the tile.
    public let sides: [UInt8]

    /// `p`: a square picture that is cut to its edge, four bytes a point with the cover last. nil when no plate fills it: a round icon or a bare sign has no ground.
    public init?(_ p: [UInt8], side n: Int) {
        precondition(p.count == n * n * 4)
        let covered = stride(from: 3, to: p.count, by: 4).count { p[$0] > 127 }
        guard Double(covered) > 0.88 * Double(n * n) else { return nil }

        // What lies within the plate, a little away from its edge.
        let line = max(1, n * 3 / 128), middle = (n / 8)..<(n - n / 8)
        func isSolid(_ x: Int, _ y: Int) -> Bool { (0..<n).contains(x) && (0..<n).contains(y) && p[(y * n + x) * 4 + 3] > 249 }
        var isInside = [Bool](repeating: false, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                isInside[y * n + x] = middle.contains(x) && middle.contains(y) || [-line, 0, line].allSatisfy { dy in [-line, 0, line].allSatisfy { dx in isSolid(x + dx, y + dy) } }
            }
        }
        func isIn(_ x: Int, _ y: Int) -> Bool { (0..<n).contains(x) && (0..<n).contains(y) && isInside[y * n + x] }
        /// Its outermost points, in the order in which one walks around it.
        var rim: [(x: Int, y: Int, turn: Double)] = []
        for y in 0..<n {
            for x in 0..<n where isInside[y * n + x] {
                if isIn(x - 1, y), isIn(x + 1, y), isIn(x, y - 1), isIn(x, y + 1) { continue }
                rim.append((x, y, atan2(Double(2 * y - n + 1), Double(2 * x - n + 1))))
            }
        }
        rim.sort { $0.turn < $1.turn }
        let colors = rim.map { p[(($0.y * n + $0.x) * 4)..<(($0.y * n + $0.x) * 4 + 3)].map(Double.init) }
        let common = Self.withoutSigns(Self.common(colors, near: n / 5, isRound: true), of: colors, wide: n)
        // Beyond it the plate goes on. A sign that reaches the edge is kept as it is drawn: in a corner the ground is seen again behind it.
        var face = p
        for y in 0..<n {
            for x in 0..<n {
                let o = (y * n + x) * 4, cover = Double(p[o + 3])
                face[o + 3] = 255
                guard !isInside[y * n + x] else { continue }
                var from = 0, far = Int.max
                for (i, r) in rim.enumerated() {
                    let d = (r.x - x) * (r.x - x) + (r.y - y) * (r.y - y)
                    if d < far { (from, far) = (i, d) }
                }
                let apart = (0..<3).map { abs(colors[from][$0] - common[from][$0]) }.max()!
                let share = min(1, max(0, (apart - 12) / 24)) * max(0, (cover - 155) / 100)
                for c in 0..<3 { face[o + c] = UInt8((common[from][c] + (min(255, Double(p[o + c]) * 255 / max(1, cover)) - common[from][c]) * share).rounded()) }
            }
        }
        self.face = face
        sides = Self.around(face, side: n)
    }

    /// The colour that is the more common around every point of a line, `near` points to both sides. A sign that only touches the line is passed over, a plate of two colours keeps both.
    private static func common(_ line: [[Double]], near: Int, isRound: Bool) -> [[Double]] {
        line.indices.map { i in
            let part = isRound ? (i - near...i + near).map { line[($0 % line.count + line.count) % line.count] } : Array(line[max(0, i - near)...min(line.count - 1, i + near)])
            return (0..<3).map { c in part.map { $0[c] }.sorted()[part.count / 2] }
        }
    }

    /// A badge or a ribbon in a corner can be the more common there. Where two thirds of the wider rim agree on another colour, the ground of its two sides goes on beneath it.
    private static func withoutSigns(_ common: [[Double]], of colors: [[Double]], wide: Int) -> [[Double]] {
        let count = colors.count
        func at(_ i: Int) -> Int { (i % count + count) % count }
        func isAlike(_ a: [Double], _ b: [Double]) -> Bool { (0..<3).allSatisfy { abs(a[$0] - b[$0]) < 40 } }
        let isFound = common.indices.map { i in
            let part = (i - wide...i + wide).map { colors[at($0)] }
            let main = (0..<3).map { c in part.map { $0[c] }.sorted()[part.count / 2] }
            return !isAlike(common[i], main) && part.count { isAlike($0, main) } * 3 > part.count * 2
        }
        // Next to it the common colour is already mixed with it.
        let isSign = isFound.indices.map { i in (i - wide / 10...i + wide / 10).contains { isFound[at($0)] } }
        guard isSign.contains(false) else { return common }
        return common.indices.map { i in
            guard isSign[i] else { return common[i] }
            let back = (1...).first { !isSign[at(i - $0)] }!, on = (1...).first { !isSign[at(i + $0)] }!
            return (0..<3).map { (common[at(i - back)][$0] * Double(on) + common[at(i + on)][$0] * Double(back)) / Double(back + on) }
        }
    }

    /// Every point takes the colour of the edge next to it.
    private static func around(_ face: [UInt8], side n: Int) -> [UInt8] {
        let last = n - 1
        func edge(_ at: (Int) -> (x: Int, y: Int)) -> [[Double]] {
            common((0..<n).map { let q = at($0), o = (q.y * n + q.x) * 4; return face[o..<o + 3].map(Double.init) }, near: n / 5, isRound: false)
        }
        let left = edge { (0, $0) }, right = edge { (last, $0) }, top = edge { ($0, 0) }, low = edge { ($0, last) }
        var all = [UInt8](repeating: 255, count: face.count)
        for y in 0..<n {
            for x in 0..<n {
                let near = [(left[y], x), (right[y], last - x), (top[x], y), (low[x], last - y)].map { (color: $0.0, weight: 1 / pow(Double($0.1) + 0.1, 2)) }
                let weight = near.reduce(0) { $0 + $1.weight }
                for c in 0..<3 { all[(y * n + x) * 4 + c] = UInt8((near.reduce(0) { $0 + $1.color[c] * $1.weight } / weight).rounded()) }
            }
        }
        return all
    }
}
