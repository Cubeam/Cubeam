/// How evenly the cube moved lately. Only the time between two pictures is kept, only in memory, and only while something moves:
/// a cube that breathes or sleeps is drawn seldom on purpose.
public struct Smoothness: Sendable {
    public struct Summary: Equatable, Sendable {
        /// Pictures in a second, and the longest wait for the next one in thousandths of a second.
        public let rate: Int, pause: Int
        public init(rate: Int, pause: Int) { (self.rate, self.pause) = (rate, pause) }
    }
    /// About ten seconds of motion. Fewer than a second of it says nothing.
    static let most = 600, least = 60

    private var gaps: [Double] = [], next = 0

    public init() {}
    public mutating func add(_ gap: Double) {
        guard gap > 0 else { return }
        if gaps.count < Self.most { gaps.append(gap) } else { gaps[next] = gap }
        next = (next + 1) % Self.most
    }
    public var summary: Summary? {
        guard gaps.count >= Self.least, let longest = gaps.max() else { return nil }
        return Summary(rate: Int((Double(gaps.count) / gaps.reduce(0, +)).rounded()), pause: Int((longest * 1000).rounded()))
    }
}
