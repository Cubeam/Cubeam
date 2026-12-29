@testable import CubeamCore
import Foundation
import Testing

/// The tiles of the cube that carry the apps nobody opens.
@Suite struct AppWallTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func app(_ name: String, days: Double?, isGone: Bool = false) -> InstalledApp {
        let own = CleanItem(url: URL(filePath: "/Applications/\(name).app"), kind: .application(bundleID: "com.x.\(name)"), name: name, group: "Ilovalar", note: "", size: 1, verdict: .review)
        return InstalledApp(app: own, leftovers: [], bundleID: "com.x.\(name)", opened: days.map { now.addingTimeInterval(-$0 * 86_400) }, isGone: isGone)
    }

    @Test func theLongestUnopenedIsFirst() {
        let all = [app("Zoom", days: 52), app("Chrome", days: 0), app("E-IMZO", days: 335), app("Blender", days: nil), app("Dia", days: 400, isGone: true), app("VLC", days: 155), app("Notes", days: 29)]
        #expect(AppWall.idle(all, now: now).map(\.app.name) == ["E-IMZO", "VLC", "Zoom"])
        // What the cube shows first stands first in the list under the same word too.
        #expect(AppWall.idle(all, now: now) == FlatList(apps: all, only: .month, order: .date, now: now).apps)
    }

    @Test func rowsStandAroundTheEdgeInTheMiddle() {
        #expect(AppWall.seats(0).isEmpty && AppWall.seats(18) == Array(0..<18) && AppWall.seats(40) == Array(0..<18))
        #expect(AppWall.seats(1) == [2] && AppWall.seats(2) == [2, 3] && AppWall.seats(3) == [1, 2, 3] && AppWall.seats(5) == [0, 1, 2, 3, 4])
        // The first row is full, and the two that are left stand in the middle of the second.
        #expect(AppWall.seats(8) == [0, 1, 2, 3, 4, 5, 8, 9])
        for n in 0...18 { #expect(Set(AppWall.seats(n)).count == n) }
    }

    @Test func everyPictureFillsItsTile() {
        /// So much of a picture is covered, and a thin shadow lies around it.
        func picture(_ x: Range<Int>, _ y: Range<Int>, side: Int = 64) -> [UInt8] {
            var p = [UInt8](repeating: 0, count: side * side * 4)
            for j in 0..<side { for i in 0..<side { p[(j * side + i) * 4 + 3] = x.contains(i) && y.contains(j) ? 255 : x.contains(i) && y.contains(j - 3) ? 60 : 0 } }
            return p
        }
        func square(_ x: Range<Int>, _ y: Range<Int>) -> [Double]? { PictureEdge.square(picture(x, y), side: 64).map { [$0.x, $0.y, $0.side] } }
        // The plate macOS puts under an icon, one without a margin, and one that is higher than wide: it stays in the middle and whole.
        #expect(square(6..<58, 6..<58) == [6, 6, 52] && square(0..<64, 0..<64) == [0, 0, 64])
        #expect(square(20..<44, 4..<60) == [4, 4, 56] && square(0..<10, 20..<60) == [-15, 20, 40])
        #expect(square(0..<0, 0..<0) == nil && square(5..<6, 7..<8) == [5, 7, 1])
    }

    /// A plate from edge to edge that grows lighter downwards, with a bright line around it, a white sign in the middle and one that reaches the left edge.
    private func plate(_ side: Int = 128, bend: Double = 5, shade: Double = 60) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: side * side * 4)
        for y in 0..<side {
            for x in 0..<side {
                let u = abs((Double(x) + 0.5) / Double(side) * 2 - 1), v = abs((Double(y) + 0.5) / Double(side) * 2 - 1), far = pow(pow(u, bend) + pow(v, bend), 1 / bend), o = (y * side + x) * 4
                guard far <= 1 else { continue }
                let isSign = (50..<78).contains(x) && (50..<78).contains(y) || x < 40 && (60..<70).contains(y), blue = 100 + shade * Double(y) / Double(side)
                p.replaceSubrange(o..<o + 4, with: far > 0.97 ? [230, 230, 230, 255] : isSign ? [255, 255, 255, 255] : [20, 40, UInt8(blue), 255])
            }
        }
        return p
    }
    private func color(_ p: [UInt8], _ x: Int, _ y: Int) -> [Int] { p[((y * 128 + x) * 4)..<((y * 128 + x) * 4 + 4)].map(Int.init) }

    @Test func aTileIsPaintedInTheGroundOfItsPicture() throws {
        let picture = plate(), found = try #require(PictureGround(picture, side: 128))
        // The round corners and the bright line are gone, the signs are as they were drawn.
        for (x, y) in [(0, 0), (127, 0), (0, 127), (127, 127), (64, 0), (127, 90)] {
            let c = color(found.face, x, y)
            #expect(c[0] == 20 && c[1] == 40 && abs(c[2] - 100 - 60 * y / 128) < 12 && c[3] == 255, "\(x) \(y) \(c)")
        }
        #expect(color(found.face, 64, 64) == [255, 255, 255, 255] && color(found.face, 3, 64) == [255, 255, 255, 255] && color(found.face, 0, 64) == color(picture, 0, 64))
        // On the sides no sign is left, not even the one that reaches the edge, and the colour still runs.
        for (x, y) in [(0, 64), (127, 64), (64, 0), (64, 127), (0, 30), (127, 100)] {
            let c = color(found.sides, x, y)
            #expect(c[0] == 20 && c[1] == 40 && abs(c[2] - 100 - 60 * y / 128) < 12 && c[3] == 255, "\(x) \(y) \(c)")
        }
    }

    @Test func aPlateOfTwoColoursKeepsBoth() throws {
        // Yellow on top and white below, as a sheet of notes.
        var p = plate(shade: 0)
        for o in stride(from: 0, to: p.count, by: 4) where p[o + 3] > 0 { p.replaceSubrange(o..<o + 3, with: o / 4 / 128 < 36 ? [250, 200, 20] : [250, 250, 250]) }
        let sides = try #require(PictureGround(p, side: 128)).sides
        #expect(color(sides, 64, 0) == [250, 200, 20, 255] && color(sides, 0, 10) == [250, 200, 20, 255])
        #expect(color(sides, 0, 90) == [250, 250, 250, 255] && color(sides, 127, 90) == [250, 250, 250, 255] && color(sides, 64, 127) == [250, 250, 250, 255])
    }

    @Test func aBadgeInACornerDoesNotColourTheTile() throws {
        // A blue badge with a white ring touches both edges, wider there than the ground is.
        var p = plate(shade: 0)
        for y in 0..<128 {
            for x in 0..<128 {
                let far = (Double((x - 99) * (x - 99) + (y - 99) * (y - 99))).squareRoot(), o = (y * 128 + x) * 4
                if far < 28, p[o + 3] > 0 { p.replaceSubrange(o..<o + 3, with: far > 23 ? [255, 255, 255] : [40, 90, 230]) }
            }
        }
        let found = try #require(PictureGround(p, side: 128))
        for (x, y) in [(127, 127), (124, 124), (127, 99), (99, 127)] { #expect(color(found.sides, x, y) == [20, 40, 100, 255], "\(x) \(y)") }
        #expect(color(found.face, 127, 127) == [20, 40, 100, 255] && color(found.face, 99, 99) == [40, 90, 230, 255] && color(found.face, 124, 99) == [255, 255, 255, 255])
    }

    @Test func whatHasNoGroundIsNotPainted() throws {
        #expect(PictureGround(plate(bend: 2), side: 128) == nil)
        #expect(PictureGround([UInt8](repeating: 0, count: 128 * 128 * 4), side: 128) == nil)
        // One without round corners keeps what is in them.
        var full = [UInt8](repeating: 255, count: 128 * 128 * 4)
        for y in 0..<128 { for x in 0..<128 { for c in 0..<3 { full[(y * 128 + x) * 4 + c] = UInt8((x / 16 * 90 + y / 16 * 150 + c * 80) % 256) } } }
        let found = try #require(PictureGround(full, side: 128))
        #expect(color(found.face, 10, 10) == color(full, 10, 10))
    }
}
