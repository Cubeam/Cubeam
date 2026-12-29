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

    /// A square picture: a plate of one colour, as macOS cuts them, with something drawn in its middle.
    private func picture(_ side: Int = 128, plate: [UInt8]?, rim: [UInt8]? = nil, drawn: [UInt8], half: Int = 20) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: side * side * 4)
        for y in 0..<side {
            for x in 0..<side {
                let isIn = max(abs(x - side / 2), abs(y - side / 2)) < half, isOn = (13..<side - 13).contains(x) && (13..<side - 13).contains(y)
                let isRim = isOn && !((15..<side - 15).contains(x) && (15..<side - 15).contains(y))
                guard let c = isIn ? drawn : isRim ? rim ?? plate : isOn ? plate : nil else { continue }
                let at = (y * side + x) * 4
                (p[at], p[at + 1], p[at + 2], p[at + 3]) = (c[0], c[1], c[2], 255)
            }
        }
        return p
    }

    @Test func onlyWhatIsDrawnTakesTheInk() {
        // White on blue, black on white, and grey on black.
        for (plate, drawn) in [([20, 90, 230], [255, 255, 255]), ([255, 255, 255], [0, 0, 0]), ([10, 10, 12], [200, 200, 200])] as [([UInt8], [UInt8])] {
            let ink = PictureInk.cut(picture(plate: plate, drawn: drawn), side: 128)
            #expect(ink[64 * 128 + 64] == 255 && ink[64 * 128 + 22] == 0 && ink[0] == 0, "\(plate)")
        }
        // The glint macOS puts on the edge of a plate would stand around the drawing as a thin line.
        let glint = PictureInk.cut(picture(plate: [30, 100, 240], rim: [130, 180, 255], drawn: [255, 255, 255]), side: 128)
        #expect((0..<128 * 128).allSatisfy { i in glint[i] == 0 || max(abs(i % 128 - 64), abs(i / 128 - 64)) <= 20 })
        // A plate that grows lighter towards a corner, as that of zoom, with one thin word on it: the corner stays empty.
        var shaded = picture(plate: [0, 90, 250], drawn: [255, 255, 255], half: 10)
        for y in 0..<128 { for x in 0..<128 where shaded[(y * 128 + x) * 4 + 1] == 90 { shaded[(y * 128 + x) * 4 + 1] += UInt8(max(0, x - y) * 50 / 127) } }
        let word = PictureInk.cut(shaded, side: 128)
        #expect(word[64 * 128 + 64] == 255 && (0..<128 * 128).allSatisfy { i in word[i] == 0 || max(abs(i % 128 - 64), abs(i / 128 - 64)) <= 10 })
        // Without a plate the thing itself is seen, all of it.
        let bare = PictureInk.cut(picture(plate: nil, drawn: [240, 130, 20]), side: 128)
        #expect(bare[64 * 128 + 64] > 90 && bare[64 * 128 + 22] == 0)
        // A picture with nothing on it, and none at all.
        #expect(PictureInk.cut(picture(plate: [40, 40, 40], drawn: [40, 40, 40]), side: 128).allSatisfy { $0 == 0 })
        #expect(PictureInk.cut([UInt8](repeating: 0, count: 128 * 128 * 4), side: 128).allSatisfy { $0 == 0 })
    }
}
