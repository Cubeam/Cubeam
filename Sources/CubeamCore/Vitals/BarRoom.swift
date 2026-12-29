import CoreGraphics

/// Where a window opens under the menu bar. As everywhere in macOS, heights are counted from the bottom of the main screen.
public struct BarRoom: Sendable, Equatable {
    /// The whole screen, and what macOS leaves of it to windows.
    public var screen: CGRect, free: CGRect
    /// How deep the camera housing reaches into the screen. 0 without one.
    public var notch: CGFloat
    public init(screen: CGRect, free: CGRect, notch: CGFloat) { self.screen = screen; self.free = free; self.notch = notch }

    /// Between the menu bar and the window, and between the window and the other edges of the screen.
    public static let gap: CGFloat = 6, side: CGFloat = 8, foot: CGFloat = 4

    /// The lower edge of the menu bar. An icon is shorter than the bar beside a notch, so where the icon ends says too little.
    /// A menu bar that hides leaves its place to windows, and still comes back over them: 24 points, or one more than the notch.
    func bar(over icon: CGRect) -> CGFloat { min(free.maxY, icon.minY, screen.maxY - max(24, notch > 0 ? notch + 1 : 0)) }

    /// The upper left corner of a window that stands under the middle of `icon`, and how much smaller it has to be drawn where the screen is too low for it.
    public func place(_ size: CGSize, under icon: CGRect) -> (corner: CGPoint, scale: CGFloat) {
        let top = bar(over: icon) - Self.gap, scale = min(1, (top - screen.minY - Self.foot) / size.height), width = size.width * scale
        return (CGPoint(x: min(max(icon.midX - width / 2, free.minX + Self.side), free.maxX - width - Self.side), y: top), scale)
    }
}
