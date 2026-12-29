import SwiftUI

/// Buttons beside each other are the same size, that of the longest word among them, and stand evenly about the middle.
/// Which one is meant to be pressed is told by its fill, never by its size.
struct ButtonRow<Buttons: View>: View {
    var least: CGFloat = CubeButtonStyle.width
    @ViewBuilder let buttons: Buttons
    var body: some View { EvenRow(least: least) { buttons }.environment(\.isInButtonRow, true) }
}

/// The last line of a sheet: its buttons at the right.
struct SheetButtons<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons
    var body: some View { ButtonRow(least: 112) { buttons }.frame(maxWidth: .infinity, alignment: .trailing) }
}

extension EnvironmentValues {
    /// The row decides how wide a button is.
    @Entry var isInButtonRow = false
}

struct EvenRow: Layout {
    static let gap: CGFloat = 12
    let least: CGFloat

    /// How wide each of them is. In too narrow a place all give way alike.
    static func width(_ widths: [CGFloat], least: CGFloat, in room: CGFloat?) -> CGFloat {
        let want = max(least, widths.max() ?? 0).rounded(.up), n = CGFloat(max(1, widths.count))
        guard let room, room.isFinite, room > 0 else { return want }
        return min(want, ((room - gap * (n - 1)) / n).rounded(.down))
    }
    private func width(_ all: Subviews, _ room: CGFloat?) -> CGFloat { Self.width(all.map { $0.sizeThatFits(.unspecified).width }, least: least, in: room) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let one = width(subviews, proposal.width), n = CGFloat(subviews.count)
        return CGSize(width: one * n + Self.gap * (n - 1), height: subviews.map { $0.sizeThatFits(.init(width: one, height: nil)).height }.max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let one = width(subviews, bounds.width)
        for (i, s) in subviews.enumerated() {
            s.place(at: CGPoint(x: bounds.minX + (one + Self.gap) * CGFloat(i) + one / 2, y: bounds.midY), anchor: .center, proposal: .init(width: one, height: nil))
        }
    }
}
