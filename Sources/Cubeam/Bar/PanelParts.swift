import AppKit
import CubeamCore
import SwiftUI

/// A figure of which only the digits that differ change: up when it grows, down when it falls. Each digit is a picture of its own that is moved and
/// not drawn again: `numericText` draws the whole figure, blurred, for every frame, and that was most of what an open panel cost.
struct Figure: View {
    let text: String, value: Double
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @State private var way = Way()
    init(_ text: String, _ value: Double) { self.text = text; self.value = value }
    var body: some View {
        let _ = way.turn(to: value)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(Self.pieces(text)) { p in
                ZStack { Text(p.text).id(p.text).transition(Roll(way: way)) }.transition(Squeezed())
            }
        }
        .lineLimit(1).fixedSize()
        .animation(isCalm ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28), value: text)
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(text)
    }

    /// Which way it goes. A digit that leaves has to know it as well, and its view is no longer made then.
    @MainActor private final class Way {
        var isUp = true
        private var last: Double?
        func turn(to v: Double) { if let last, last != v { isUp = v > last }; last = v }
    }
    struct Piece: Identifiable, Equatable { let id: Int, text: String }
    /// A digit is known by its place from the decimal sign, so 9,8 and 10,1 share theirs. What stands before and after the digits stays whole.
    static func pieces(_ text: String) -> [Piece] {
        let all = Array(text)
        guard let first = all.firstIndex(where: \.isNumber), let last = all.lastIndex(where: \.isNumber) else { return [Piece(id: 0, text: text)] }
        let sign = Character(Format.locale.decimalSeparator ?? ","), middle = all[first...last].firstIndex(of: sign) ?? last + 1
        var out = (first...last).map { Piece(id: middle - $0, text: String(all[$0])) }
        if first > 0 { out.insert(Piece(id: 1000, text: String(all[..<first])), at: 0) }
        if last + 1 < all.count { out.append(Piece(id: -1000, text: String(all[(last + 1)...]))) }
        return out
    }

    private struct Roll: Transition {
        let way: Way
        func body(content: Content, phase: TransitionPhase) -> some View {
            // 0.45 of the font's size, and a line is 1.19 of it.
            let far = phase.isIdentity ? 0 : (phase == .willAppear) == way.isUp ? 0.378 : -0.378
            content.visualEffect { v, g in v.offset(y: g.size.height * far) }.opacity(phase.isIdentity ? 1 : 0)
        }
    }
    /// A digit that comes or goes makes room for itself, and does not push the others at once.
    private struct Squeezed: Transition {
        func body(content: Content, phase: TransitionPhase) -> some View {
            Narrow(share: phase.isIdentity ? 1 : 0) { content }.opacity(phase == .didDisappear ? 0 : 1)
        }
    }
    private struct Narrow: Layout {
        var share: Double
        var animatableData: Double { get { share } set { share = newValue } }
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let s = subviews.first?.sizeThatFits(.unspecified) ?? .zero
            return CGSize(width: s.width * share, height: s.height)
        }
        func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: b.origin, proposal: .unspecified)
        }
    }
}
extension Animation {
    /// Never goes past its end, and does not jerk when the end moves on the way.
    static let panelBar = Animation.smooth(duration: 0.4)
}

/// The lines of the design are 18 points high at 13; SwiftUI takes the font's own height, so the box is given.
extension View {
    func line(_ height: CGFloat = 18) -> some View { lineLimit(1).fixedSize(horizontal: false, vertical: true).frame(height: height) }
    func paint(_ i: Ink) -> some View { foregroundStyle(i) }
}

/// An Apple symbol in a box of a fixed size.
struct Sign: View {
    let name: String, box: CGFloat
    var size: CGFloat?, weight = Font.Weight.regular, value: Double?
    var body: some View {
        Image(systemName: name, variableValue: value)
            .font(.system(size: size ?? box * 0.72, weight: weight))
            .frame(width: box, height: box)
            .accessibilityHidden(true)
    }
}

// MARK: Hints

/// A word over a sign that has none. It stands above everything, so a block does not cut it.
struct Hint: Equatable { var text: String, place: CGRect }
private struct Hinted: ViewModifier {
    let text: String, isName: Bool
    @Environment(BarModel.self) private var model
    @State private var place = CGRect.zero
    @State private var waiting: Task<Void, Never>?
    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("panel")) } action: { place = $0 }
            .pointed { at in
                if at == nil { waiting?.cancel(); waiting = nil; if model.hint?.place == place { model.hint = nil } } else if waiting == nil {
                    waiting = Task { try? await Task.sleep(for: .milliseconds(400)); if !Task.isCancelled, !text.isEmpty { model.hint = Hint(text: text, place: place) } }
                }
            }
            .onChange(of: text) { if model.hint?.place == place { model.hint = text.isEmpty ? nil : Hint(text: text, place: place) } }
            .onDisappear { waiting?.cancel(); if model.hint?.place == place { model.hint = nil } }
            .accessibilityLabel(text, isEnabled: isName).accessibilityHint(text, isEnabled: !isName && !text.isEmpty)
    }
}
extension View {
    /// Whatever has words of its own keeps them for VoiceOver too, and the hint comes after them. `isName` for a bare sign: there the hint is all it has.
    func hint(_ text: String, isName: Bool = false) -> some View { modifier(Hinted(text: text, isName: isName)) }
}
struct HintLayer: View {
    let width: CGFloat
    @Environment(BarModel.self) private var model
    @State private var size = CGSize.zero
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let h = model.hint {
                Text(h.text).font(.system(size: 12, weight: .medium).monospacedDigit()).paint(.ground).lineLimit(1).fixedSize().padding(.horizontal, 8).frame(height: 24)
                    .background(Ink.text, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                    .offset(x: min(max(h.place.midX - size.width / 2, 6), width - size.width - 6), y: h.place.minY - 29 < 4 ? h.place.maxY + 5 : h.place.minY - 29)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: model.hint)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

// MARK: Buttons

/// The wide button of a block: blue when it frees room or cleans, quiet otherwise.
struct PanelButton: ButtonStyle {
    var isQuiet = false, isOnGround = false, height: CGFloat = 32, corner: CGFloat = 9
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.panelBold).lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(isQuiet ? AnyShapeStyle(Ink.mark) : AnyShapeStyle(.white))
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity).frame(height: height)
            .background(isQuiet ? hovering ? isOnGround ? Ink.quietOver : .tintOver : isOnGround ? .quiet : .tint : hovering ? .buttonOver : .button, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .opacity(!isEnabled ? 0.5 : configuration.isPressed ? 0.8 : 1)
            .contentShape(Rectangle()).pointed($hovering)
    }
}
/// A sign that can be pressed, 28 by 28.
struct SignButton: View {
    let sign: String, title: String, id: String
    var box: CGFloat = 28, size: CGFloat = 13, isOff = false, isOn = false, ink = Ink.soft
    let run: @MainActor () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: run) {
            Image(systemName: sign).font(.system(size: size, weight: .regular)).foregroundStyle(isOn || hovering && !isOff ? .text : ink)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: box, height: box)
                .background { if isOn { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.chosen) } else if hovering, !isOff { RoundedRectangle(cornerRadius: box > 24 ? 8 : 6, style: .continuous).fill(Ink.cell) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(isOff).opacity(isOff ? 0.3 : 1)
        .pointed($hovering).hint(title, isName: true).accessibilityAddTraits(isOn ? .isSelected : [])
        .place(id, corner: 8, gap: 1, run: isOff ? nil : run)
    }
}
/// A word that does something.
struct WordButton: View {
    let title: String, id: String
    var isSoft = false
    /// What it is about, for whoever hears the button without the line it stands in.
    var about = ""
    let run: @MainActor () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: run) { Text(title).accessibilityLabel(Spoken.joined([about, title])).font(.panelStrong).paint(isSoft ? .soft : .mark).underline(hovering).lineLimit(1).fixedSize().contentShape(Rectangle().inset(by: -5)) }
            .buttonStyle(.plain).pointed($hovering).place(id, corner: 5, run: run)
    }
}
/// On and off, 34 by 20.
struct PanelSwitch: View {
    let isOn: Bool, isBusy: Bool, title: String, id: String
    /// What is on or off, where the title says what a press does.
    var name: String?
    /// Its ground while it is off. On a cell it is the track, on the panel itself something that stands out.
    var off = Ink.track
    let run: @MainActor () -> Void
    var body: some View {
        Button(action: run) {
            Capsule().fill(isOn ? Ink.button : off).frame(width: 34, height: 20)
                .overlay(alignment: isOn ? .trailing : .leading) { Circle().fill(.white).frame(width: 16, height: 16).padding(2) }
                .opacity(isBusy ? 0.5 : 1)
                .animation(.easeOut(duration: 0.18), value: isOn)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).hint(title).tickBox(name ?? title, isOn: isOn, isSwitch: true, press: run).disabled(isBusy)
        .place(id, corner: 11, run: isBusy ? nil : run)
    }
}
/// A few words of which one is on, as wide as the page or as wide as they are.
struct PanelChoice<T: Hashable>: View {
    let all: [T], on: T, id: String
    var isWide = false
    let title: (T) -> String, choose: @MainActor (T) -> Void
    var body: some View {
        HStack(spacing: 2) {
            ForEach(all, id: \.self) { a in
                Button { choose(a) } label: {
                    Text(title(a)).font(a == on ? .panelStrong : .panelText).paint(a == on ? .text : .soft).lineLimit(1).fixedSize()
                        .padding(.horizontal, isWide ? 0 : 11).frame(maxWidth: isWide ? .infinity : nil).frame(height: 26)
                        .background(a == on ? AnyShapeStyle(Ink.chosen) : AnyShapeStyle(.clear), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain).accessibilityAddTraits(a == on ? .isSelected : [])
                .place("\(id)-\(title(a))", corner: 14, gap: 1) { choose(a) }
            }
        }
        .padding(2).background(Ink.cell, in: Capsule())
    }
}

// MARK: Shapes

/// How full something is, as one round bar.
struct Gauge: View {
    let share: Double
    var isLow = false, isFed = false
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Ink.track).overlay(alignment: .leading) { Capsule().fill(isLow ? Ink.low : isFed ? .power : .fill).frame(width: max(0, min(1, share)) * g.size.width) }.clipShape(Capsule())
        }
        .frame(height: 6).animation(.panelBar, value: share).accessibilityHidden(true)
    }
}
struct Rule: View {
    var body: some View { Rectangle().fill(Ink.rule).frame(height: 1) }
}

/// A small box with its name above the figure.
struct FactBox: View {
    let name: String, value: String
    var isLow = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.panelSmall).paint(.soft).minimumScaleFactor(0.8).line(17)
            Text(value).font(.panelStrong).paint(isLow ? .lowText : .text).minimumScaleFactor(0.75).line(19)
        }
        .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 48)
        .background(Ink.cell, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Rows

/// What waits for a yes in the place of its own row.
struct RowAsk: Equatable { var title: String, line = "", yes: String }

/// One of those at work: its picture, its name, its figure beside the name, and a cross that asks first.
struct PanelRow<Icon: View>: View {
    let id: String, name: String, value: String
    var number = 0.0, sub = "", ask: RowAsk?, height: CGFloat = 34, stop = ""
    /// Under which name the model tells what became of it.
    var row: String?
    var run: (@MainActor () -> Void)?
    @ViewBuilder let icon: () -> Icon
    @Environment(BarModel.self) private var model

    var body: some View {
        if let row, let a = model.attempts[row] {
            AttemptRow(row: row, attempt: a, name: name, height: height, icon: icon)
        } else if let ask, model.asked == id {
            RowQuestion(ask: ask, height: height) { yes in model.asked = nil; if yes { run?() } }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    icon().frame(width: 20, height: 20).padding(.trailing, 10)
                    Text(name).font(.panelText).paint(.text).truncationMode(.tail).frame(width: 108, alignment: .leading).padding(.trailing, 10)
                    Figure(value, number).font(.panelStrong).paint(.text).fixedSize()
                    Spacer(minLength: 4)
                    if run != nil { SignButton(sign: "xmark", title: stop, id: id) { model.asked = id }.padding(.trailing, -4) }
                }
                .line(sub.isEmpty ? height : 28)
                if !sub.isEmpty { Text(sub).font(.panelText).paint(.soft).line().padding(.leading, 30) }
            }
            .padding(.vertical, sub.isEmpty ? 0 : 7)
        }
    }
}
/// What became of something tried on a row, in the place of that row.
struct AttemptRow<Icon: View>: View {
    let row: String, attempt: BarModel.Attempt, name: String
    var height: CGFloat = 34, air: CGFloat = 8
    @ViewBuilder let icon: () -> Icon
    @Environment(BarModel.self) private var model
    var body: some View {
        if attempt.stage == .waits {
            HStack(spacing: 10) {
                if Icon.self != EmptyView.self { icon().frame(width: 20, height: 20) }
                Text(name).font(.panelText).paint(.text).truncationMode(.middle)
                Spacer(minLength: 4)
                Text(attempt.title).font(.panelText).paint(.soft).fixedSize()
            }
            .line(height)
        } else {
            HStack(alignment: .top, spacing: 10) {
                if Icon.self != EmptyView.self { icon().frame(width: 20, height: 20) }
                VStack(alignment: .leading, spacing: 0) {
                    let isAsking = attempt.stage == .asks, force = attempt.force
                    Text(isAsking ? force?.title ?? "" : attempt.title).font(.panelStrong).paint(isAsking ? .text : .lowText).minimumScaleFactor(0.8).line()
                    Text(isAsking ? force?.line ?? "" : attempt.line).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line()
                    if let force {
                        HStack(spacing: 18) {
                            if isAsking {
                                WordButton(title: BarText.no, id: row + "-no", isSoft: true) { model.answer(false, in: row) }
                                WordButton(title: force.yes, id: row + "-yes") { model.answer(true, in: row) }
                            } else { WordButton(title: force.word, id: row + "-force") { model.askToForce(row) } }
                        }
                        .frame(height: 18).padding(.top, 4)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, air).accessibilityElement(children: .contain)
        }
    }
}
struct RowQuestion: View {
    let ask: RowAsk
    var height: CGFloat = 34
    let answer: @MainActor (Bool) -> Void
    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(ask.title).font(.panelText).paint(.text).minimumScaleFactor(0.8).line()
                if !ask.line.isEmpty { Text(ask.line).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line() }
            }
            Spacer(minLength: 0)
            WordButton(title: BarText.no, id: "ask-no", isSoft: true) { answer(false) }
            WordButton(title: ask.yes, id: "ask-yes") { answer(true) }
        }
        .frame(height: height)
    }
}
/// A fact without a picture: name, figure, and something at its end.
struct PanelFact<End: View>: View {
    let name: String, value: String
    var number = 0.0, height: CGFloat = 34, isLow = false
    @ViewBuilder var end: () -> End
    var body: some View {
        HStack(spacing: 0) {
            Text(name).font(.panelText).paint(.text).frame(width: 142, alignment: .leading).padding(.trailing, 6)
            // What does not change is a plain text, which can also give way a little to what stands at the end.
            Group { if number == 0 { Text(value).minimumScaleFactor(0.8) } else { Figure(value, number) } }.font(.panelStrong).paint(isLow ? .lowText : .text)
            Spacer(minLength: 4)
            end().fixedSize()
        }
        .line(height)
    }
}
extension PanelFact where End == EmptyView {
    init(name: String, value: String, number: Double = 0, height: CGFloat = 34, isLow: Bool = false) { self.init(name: name, value: value, number: number, height: height, isLow: isLow) { EmptyView() } }
}
