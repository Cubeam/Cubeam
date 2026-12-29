import CoreGraphics
import Testing
@testable import CubeamCore

/// The panel once stood seven points under the menu bar and the notch: it went by the icon, which is shorter than the bar.
@Suite struct BarRoomTests {
    struct Screen: Sendable, CustomTestStringConvertible {
        var testDescription: String, frame: CGRect, bar: CGFloat, notch: CGFloat = 0, dock: CGFloat = 78, hidesBar = false, icon: CGFloat = 20
        var room: BarRoom { BarRoom(screen: frame, free: CGRect(x: frame.minX, y: frame.minY + dock, width: frame.width, height: frame.height - dock - (hidesBar ? 0 : bar)), notch: notch) }
        /// 20 points from the top of the screen to its lower edge, as measured on a MacBook Pro 16.
        func button(_ x: CGFloat) -> CGRect { CGRect(x: frame.minX + x, y: frame.maxY - icon, width: 60, height: 20) }
    }
    static let screens = [
        Screen(testDescription: "MacBook Pro 16, measured", frame: CGRect(x: 0, y: 0, width: 1728, height: 1117), bar: 33, notch: 32),
        Screen(testDescription: "the same, larger text", frame: CGRect(x: 0, y: 0, width: 1168, height: 755), bar: 25, notch: 22),
        Screen(testDescription: "MacBook Pro 14, more space", frame: CGRect(x: 0, y: 0, width: 1800, height: 1169), bar: 39, notch: 38),
        Screen(testDescription: "MacBook Air, larger text", frame: CGRect(x: 0, y: 0, width: 1024, height: 665), bar: 24, notch: 23),
        Screen(testDescription: "notch, menu bar hides", frame: CGRect(x: 0, y: 0, width: 1512, height: 982), bar: 33, notch: 32, dock: 0, hidesBar: true),
        Screen(testDescription: "no notch", frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), bar: 24),
        Screen(testDescription: "no notch, menu bar hides", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), bar: 24, dock: 0, hidesBar: true),
        Screen(testDescription: "no notch, lower than the panel", frame: CGRect(x: 0, y: 0, width: 1024, height: 640), bar: 24),
        Screen(testDescription: "second screen, above on the left", frame: CGRect(x: -2560, y: 1117, width: 2560, height: 1440), bar: 30, dock: 0),
        Screen(testDescription: "second screen, below", frame: CGRect(x: 200, y: -1080, width: 1920, height: 1080), bar: 24, dock: 0),
    ]
    static let panel = CGSize(width: 400, height: 630)

    @Test(arguments: screens) func standsBetweenTheMenuBarAndTheFootOfTheScreen(_ s: Screen) {
        for x in [0, s.frame.width / 2, s.frame.width - 60] {
            let (corner, scale) = s.room.place(Self.panel, under: s.button(x)), height = Self.panel.height * scale, width = Self.panel.width * scale
            #expect(s.frame.maxY - corner.y == max(s.bar, s.notch) + BarRoom.gap)
            #expect(corner.y - height >= s.frame.minY + BarRoom.foot - 0.001)
            #expect(corner.x >= s.frame.minX + BarRoom.side && corner.x + width <= s.frame.maxX - BarRoom.side)
            // Only the one screen that is lower than the panel makes it smaller, and hardly.
            #expect(s.frame.height == 640 ? (0.95..<1).contains(scale) : scale == 1)
        }
    }
    @Test func standsUnderTheMiddleOfItsIcon() {
        let s = Self.screens[0], b = s.button(900)
        #expect(s.room.place(Self.panel, under: b).corner.x + 200 == b.midX)
    }
}
