/// Two fingers that push a page away to the right, as in a browser. Fed with how far a scroll went, it tells when that means one page back.
/// Scrolling a list is what fingers do most, so whatever goes up or down first, or to the left, is no swipe until they are lifted.
public struct BackSwipe: Sendable {
    /// How far the fingers go before it counts, in points.
    static let far = 80.0
    /// So little says nothing about the way yet.
    static let slip = 8.0

    private enum State { case on, over }
    private var x = 0.0, y = 0.0, state = State.over

    public init() {}
    /// The fingers lie down.
    public mutating func begin() { (x, y, state) = (0, 0, .on) }
    /// They are lifted, or this is about something else.
    public mutating func end() { state = .over }
    /// True once for each swipe, in the moment it has gone far enough.
    public mutating func move(_ dx: Double, _ dy: Double) -> Bool {
        guard state != .over else { return false }
        x += dx
        y += dy
        guard max(abs(x), abs(y)) >= Self.slip else { return false }
        guard x > 1.5 * abs(y) else { state = .over; return false }
        if x >= Self.far { state = .over }
        return x >= Self.far
    }
}
