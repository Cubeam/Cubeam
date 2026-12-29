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
}
