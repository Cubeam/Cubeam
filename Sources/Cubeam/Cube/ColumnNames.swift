import CubeamCore
import SwiftUI

/// The names of the disk, each on top of its column. The largest first for VoiceOver, whatever row it stands in.
struct ColumnNames: View {
    let facts: InsideFacts, words: [InsideFacts.Spot: InsideName.Words]
    let at: CubeLayout
    let touch: CubeTouch
    /// Where the keys stand, while they are here.
    let keyed: InsideFacts.Spot?
    let isOpen: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let tops = ColumnsBody.tops(facts, size: at.size)
        ZStack {
            ForEach(Array(tops.enumerated()), id: \.element.id) { i, top in
                let spot = InsideFacts.Spot.layer(top.id)
                if let own = words[spot] {
                    ColumnName(words: own, width: top.width - 18, isSmall: at.isSmall, isLit: touch.spot == spot, isKeyed: keyed == spot, isOpen: isOpen,
                               open: { app.open(spot) }, hover: { touch.name(.spot(spot), $0) }, hold: { touch.hold(.spot(spot), $0) }) { menu(top.id) }
                        .position(top.at)
                        .accessibilitySortPriority(Double(tops.count - i))
                }
            }
        }
        .opacity(touch.isRising ? 0 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: touch.isRising)
    }

    @ViewBuilder private func menu(_ id: Int) -> some View {
        if let thing = app.map.layers.first(where: { $0.id == id })?.thing, !thing.paths.isEmpty { Button(MapText.reveal) { thing.reveal() } }
    }
}

private struct ColumnName: View {
    let words: InsideName.Words
    let width: CGFloat
    let isSmall: Bool, isLit: Bool, isKeyed: Bool, isOpen: Bool
    let open: () -> Void, hover: (Bool) -> Void, hold: (Bool) -> Void
    let menu: AnyView
    @Environment(\.colorScheme) private var scheme

    init(words: InsideName.Words, width: CGFloat, isSmall: Bool, isLit: Bool, isKeyed: Bool, isOpen: Bool, open: @escaping () -> Void, hover: @escaping (Bool) -> Void, hold: @escaping (Bool) -> Void, @ViewBuilder menu: () -> some View) {
        (self.words, self.width, self.isSmall, self.isLit, self.isKeyed, self.isOpen) = (words, width, isSmall, isLit, isKeyed, isOpen)
        (self.open, self.hover, self.hold, self.menu) = (open, hover, hold, AnyView(menu()))
    }

    var body: some View {
        if words.isThing {
            Button(action: open) { label }
                .buttonStyle(Held(tell: hold))
                .allowsHitTesting(isOpen)
                .focusable(false)
                .onHover(perform: hover)
                .contextMenu { menu }
                .accessibilityLabel(words.title)
                .accessibilityValue(words.figure)
                .accessibilityAddTraits(words.isPicked ? .isSelected : [])
        } else {
            // The free room is only told of. The pointer goes through it to its column.
            label.allowsHitTesting(false).accessibilityElement(children: .ignore).accessibilityLabel(words.title).accessibilityValue(words.figure)
        }
    }

    private var label: some View {
        VStack(spacing: 1) {
            // What tells two files apart is often at the end of the name, so a long one loses its middle.
            Text(Self.parted(words.title)).font(.ui(isSmall ? .note : .body, .medium)).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.center)
            // Both of them together stand under the middle of the name.
            HStack(spacing: 5) {
                Text(words.figure).font(.ui(.note, digits: true)).lineLimit(1).opacity(0.92)
                if words.leads { Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).accessibilityHidden(true) }
            }
        }
        .foregroundStyle(ink)
        .frame(width: max(40, width))
        .padding(.vertical, 5)
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .overlay { if isKeyed { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(ink, lineWidth: 2) } }
        .opacity(words.isFaint && !isLit ? 0.8 : 1)
        .animation(.easeOut(duration: 0.18), value: isLit)
        .animation(.easeOut(duration: 0.22), value: words.isFaint)
    }
    /// A name of one long word goes on in the next line after its own signs, not in the middle of a word.
    private static func parted(_ name: String) -> String {
        name.split(separator: " ", omittingEmptySubsequences: false).map { word in
            word.count < 12 ? String(word) : word.replacingOccurrences(of: "_", with: "_\u{200B}").replacingOccurrences(of: "-", with: "-\u{200B}").replacingOccurrences(of: ".", with: "\u{200B}.")
        }.joined(separator: " ")
    }
    /// Dark on what is light. By night the light ones go dark too when another one is spoken of.
    private var ink: Color { words.isLight && !(scheme == .dark && words.isFaint) ? Color([0.05, 0.105, 0.27]) : .white }

    /// Tells how long it is pressed, so that the column under the name gives way.
    private struct Held: ButtonStyle {
        let tell: (Bool) -> Void
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.onChange(of: configuration.isPressed) { _, isPressed in tell(isPressed) }
        }
    }
}
