import SwiftUI

/// The colours of the panel. Blue means one thing: room that can be freed, and work that can be pressed. Amber is only for trouble, and green only for power that comes in.
struct Ink: ShapeStyle {
    let dark: UInt32, light: UInt32
    /// The same colour on a block that is chosen, where it differs.
    var chosenDark: UInt32?, chosenLight: UInt32?
    init(_ dark: UInt32, _ light: UInt32, chosen: (UInt32, UInt32)? = nil) { (self.dark, self.light, chosenDark, chosenLight) = (dark, light, chosen?.0, chosen?.1) }

    func hex(isDark: Bool, isChosen: Bool = false) -> UInt32 { isDark ? isChosen ? chosenDark ?? dark : dark : isChosen ? chosenLight ?? light : light }
    func resolve(in e: EnvironmentValues) -> Color { Color(hex: hex(isDark: e.colorScheme == .dark, isChosen: e.isInChosen)) }

    static let ground = Ink(0x111a2e, 0xe6ecf6), cell = Ink(0x1c2740, 0xfbfcfe), over = Ink(0x222f4c, 0xffffff), chosen = Ink(0x2c3b5f, 0xd5e1f8)
    static let text = Ink(0xf1f4fb, 0x141d33), soft = Ink(0xa5b1ca, 0x525e7a), mark = Ink(0x9cc0ff, 0x1745bf)
    static let button = Ink(0x2b62e3, 0x1c4fd6), buttonOver = Ink(0x3167e6, 0x2c5cdc), tint = Ink(0x2a3756, 0xe4ebf8, chosen: (0x111a2e, 0xe6ecf6)), tintOver = Ink(0x344368, 0xd7e2f6)
    /// A quiet button on the ground of the panel itself.
    static let quiet = Ink(0x2a3756, 0xfbfcfe), quietOver = Ink(0x344368, 0xd5e1f8)
    static let fill = Ink(0x9ba9c8, 0x8594b3, chosen: (0xa3b2d3, 0x7284aa)), track = Ink(0x303d5b, 0xdde3ee, chosen: (0x1d2843, 0xb9c9ea)), area = Ink(0x27344f, 0xd9e3f5, chosen: (0x3a4b74, 0xbfd0f1))
    static let free = Ink(0x3f78f6, 0x3f73ee), rule = Ink(0x25314c, 0xd5dce9), edge = Ink(0x2a3650, 0xccd4e2)
    /// Pieces of the disk, and days and months from little to much.
    static let parts = [Ink(0x9ba9c8, 0x8594b3), Ink(0x7987a8, 0xa2aec6), Ink(0x5b6889, 0xb6c1d5), Ink(0x46526f, 0xc8d1e1)]
    static let heat = [Ink(0x243352, 0xd9e3f6), Ink(0x2f4470, 0xc2d1f0), Ink(0x3c578c, 0xa7bce8), Ink(0x4b6ba9, 0x8ca7e0)]
    static let low = Ink(0xe6a24a, 0xd08420), lowText = Ink(0xe6a24a, 0x955300), power = Ink(0x6cc78f, 0x2f8a59), powerText = Ink(0x7fd3a0, 0x1c7546), run = Ink(0x3c5fa8, 0xb5c9f6)
}
extension EnvironmentValues {
    /// Inside a block whose page is open beside the panel.
    @Entry var isInChosen = false
}

/// The panel and the page beside it, in points.
enum PanelSize {
    static let main = CGSize(width: 400, height: 630), side: CGFloat = 320, gap: CGFloat = 8, corner: CGFloat = 22
    static var window: CGSize { CGSize(width: main.width + gap + side, height: main.height) }
    static let block: CGFloat = 14, edge: CGFloat = 12
}
extension Font {
    /// A heading, thin and quiet.
    static let panelHead = Font.system(size: 21, weight: .light)
    static func panelFigure(_ size: CGFloat, _ weight: Weight = .medium) -> Font { .system(size: size, weight: weight).monospacedDigit() }
    static let panelText = Font.system(size: 13).monospacedDigit(), panelStrong = Font.system(size: 13, weight: .medium).monospacedDigit(), panelBold = Font.system(size: 13, weight: .semibold).monospacedDigit(), panelSmall = Font.system(size: 12)
}
