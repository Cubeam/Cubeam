import AppKit
import CubeamCore
import SwiftUI

/// The small window under the icon in the menu bar. It never takes the keyboard: whoever is typing goes on typing.
final class FinishedPanel: NSPanel {
    static let width: CGFloat = PanelSize.side
    private var top = NSPoint.zero

    init(_ finished: FinishedGuard, _ left: LeftGuard) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        wear()
        let view = BarView(rootView: AnyView(FinishedView { [weak self] in self?.fit($0) }.environment(finished).environment(left)))
        view.sizingOptions = []
        contentView = view
        fit(view.fittingSize.height)
        setAccessibilityTitle("Cubeam")
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    func wear() { appearance = LookChoice.current.appearance }

    /// As high as its words. The upper edge stays where it is.
    private func fit(_ height: CGFloat) {
        guard height > 0, abs(height - frame.height) > 0.5 else { return }
        setFrame(NSRect(x: frame.minX, y: frame.maxY - height, width: Self.width, height: height), display: true)
        invalidateShadow()
    }

    func appear(under corner: NSPoint) {
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        setFrameOrigin(NSPoint(x: corner.x, y: corner.y - frame.height))
        alphaValue = 0
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { c in
            c.duration = calm ? 0 : 0.18
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
        }
    }
    func vanish() {
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.12
            animator().alphaValue = 0
        } completionHandler: { MainActor.assumeIsolated { self.orderOut(nil); self.contentView = nil } }
    }
}

/// One sentence, what it is about, and the answers.
struct FinishedView: View {
    var resized: (CGFloat) -> Void = { _ in }
    @Environment(FinishedGuard.self) private var finished

    var body: some View {
        content
            .padding(EdgeInsets(top: 18, leading: 20, bottom: 16, trailing: 20))
            .frame(width: FinishedPanel.width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(Ink.ground, in: RoundedRectangle(cornerRadius: PanelSize.corner, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: PanelSize.corner, style: .continuous).strokeBorder(Ink.edge, lineWidth: 1) }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { resized($0) }
            .frame(maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder private var content: some View {
        switch finished.scene {
        case .room(let word, let free, let offer): room(word, free, offer)
        case .ask(let works): ask(works)
        case .onlyHere(let w): onlyHere(w)
        case .busy(let isBack): page(isBack ? tr("Qaytarilmoqda…") : tr("Tozalanmoqda…"), "") { Going(step: isBack ? nil : finished.step).padding(.top, 2) }
        case .done(let out): done(out)
        case .back(let names, let withFiles):
            let w = FinishedText.back(names, withFiles: withFiles)
            page(w.title, w.line)
        case .trouble(let isBack, let why): page(isBack ? tr("Qaytmadi") : tr("Öçmadi"), why, isBad: true)
        case .left(let s): LeftView(scene: s)
        case nil: Color.clear.frame(height: 1)
        }
    }

    private func page(_ title: String, _ line: String, isBad: Bool = false, @ViewBuilder rest: () -> some View = { EmptyView() }) -> some View { SmallPage(title, line, isBad: isBad, rest: rest) }
    private func deeds(@ViewBuilder _ all: () -> some View) -> some View { SmallDeeds(all) }
    private func deed(_ title: String, isQuiet: Bool = false, _ run: @escaping () -> Void) -> some View { SmallDeed(title, isQuiet: isQuiet, run) }

    // MARK: Space runs short

    private func room(_ word: RoomRule.Word, _ free: Int64, _ o: RoomOffer) -> some View {
        let w = FinishedText.room(word, free: free, o, chosen: finished.chosen, withCaches: finished.withCaches, isList: finished.isList)
        return page(w.title, w.line, isBad: free < RoomRule.tight) {
            if finished.isList {
                offers(o)
                deeds {
                    deed(tr("Tozalaş · \(Format.size(w.freed))")) { finished.yes() }.disabled(w.freed == 0)
                    deed(tr("Keyinroq"), isQuiet: true) { finished.later() }
                }
            } else {
                RoomGauge(now: free, after: free + w.freed, limit: finished.limitBytes).padding(.top, 13)
                deeds {
                    deed(tr("Tozalaş")) { finished.yes() }
                    deed(tr("Köriş"), isQuiet: true) { finished.isList = true }
                    deed(tr("Keyinroq"), isQuiet: true) { finished.later() }
                }
            }
        }
    }

    private func offers(_ o: RoomOffer) -> some View {
        rows(o.works.count + (o.caches.isEmpty ? 0 : 1) + o.unfinished.count) {
            ForEach(o.works) { w in tick(w, o.sizes.own[w.path] ?? w.size) }
            let shared = o.sizes.shared(finished.chosen), n = finished.chosen.count
            if n > 1, shared > 50_000_000 {
                OfferRow(name: n == 2 ? tr("Ikkalasiga umumiy fayllar") : n == 3 ? tr("Uçalasiga umumiy fayllar") : tr("\(n) tasiga umumiy fayllar"), detail: tr("Hammasi birga öçsa böşaydi"), size: shared)
            }
            if !o.caches.isEmpty {
                OfferRow(isOn: finished.withCaches, name: tr("Qayta yaratiladigan keş"), detail: FinishedText.names(o.caches), size: o.cacheBytes) { finished.withCaches.toggle() }
            }
            if !o.unfinished.isEmpty {
                Text(tr("Tugamagan, tegilmaydi")).font(.panelText).paint(.soft).line().padding(.top, 10).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
                ForEach(o.unfinished) { w in OfferRow(isLocked: true, name: w.name, detail: FinishedText.why(w), size: w.size) }
            }
        }
    }
    private func rows(_ count: Int, @ViewBuilder _ all: @escaping () -> some View) -> some View { OfferRows(count: count, all: all) }
    private func tick(_ w: FinishedWork, _ size: Int64?) -> some View {
        OfferRow(isOn: finished.chosen.contains(w.path), name: w.name, detail: FinishedText.state(w), size: size) {
            if finished.chosen.remove(w.path) == nil { finished.chosen.insert(w.path) }
        }
    }

    // MARK: Work that is done

    private func ask(_ works: [FinishedWork]) -> some View {
        let w = FinishedText.ask(works)
        return page(w.title, w.line) {
            if works.count == 1 {
                deeds {
                    deed(tr("Butunlay öçiriş")) { finished.yes() }
                    deed(tr("Hozir emas"), isQuiet: true) { finished.later() }
                }
                WordLink(tr("Bu loyihada doim ha")) { finished.always() }.frame(maxWidth: .infinity).padding(.top, 10)
            } else {
                let size = works.filter { finished.chosen.contains($0.path) }.reduce(0) { $0 + ($1.size ?? 0) }
                rows(works.count) { ForEach(works) { tick($0, $0.size) } }
                deeds {
                    deed(tr("Öçiriş · \(Format.size(size))")) { finished.yes() }.disabled(finished.chosen.isEmpty)
                    deed(tr("Hozir emas"), isQuiet: true) { finished.later() }
                }
            }
        }
    }

    private func onlyHere(_ work: FinishedWork) -> some View {
        let w = FinishedText.onlyHere(work)
        return page(w.title, w.line) {
            deeds {
                deed(tr("Joyida qoldiriş")) { finished.later() }
                deed(tr("Baribir öçiriş"), isQuiet: true) { finished.yes() }
            }
        }
    }

    private func done(_ out: FinishedOutcome) -> some View {
        let w = FinishedText.done(out)
        return page(w.title, w.line) {
            if !out.gone.isEmpty { deeds { deed(tr("Qaytariş"), isQuiet: true) { finished.undo() } } }
        }
    }
}

// MARK: What every small window is made of

/// A title, a line under it, and perhaps the icon of the app it is about.
struct SmallPage<Rest: View>: View {
    let title: String, line: String, isBad: Bool, picture: AnyView?, rest: Rest
    init(_ title: String, _ line: String = "", isBad: Bool = false, picture: AnyView? = nil, @ViewBuilder rest: () -> Rest = { EmptyView() }) { self.title = title; self.line = line; self.isBad = isBad; self.picture = picture; self.rest = rest() }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let picture { HStack(spacing: 13) { picture.accessibilityHidden(true); words } } else { words }
            rest
        }
    }
    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                ForEach([21, 19], id: \.self) { Text(title).font(.system(size: $0, weight: .light)).lineLimit(1).fixedSize() }
                Text(title).font(.system(size: 19, weight: .light)).lineLimit(2).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
            }
            .monospacedDigit().paint(isBad ? .lowText : .text).frame(minHeight: 28).accessibilityAddTraits(.isHeader)
            if !line.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(line.split(separator: "\n").enumerated()), id: \.offset) { _, l in Balanced(isLeading: true) { Text(l).font(.panelText).paint(.soft).lineSpacing(2) } }
                }
                .padding(.top, picture == nil ? 5 : 1)
            }
        }
    }
}
struct SmallDeeds<All: View>: View {
    let all: All
    init(@ViewBuilder _ all: () -> All) { self.all = all() }
    var body: some View { Shares { all }.padding(.top, 15) }
}
struct SmallDeed: View {
    let title: String, isQuiet: Bool, run: () -> Void
    init(_ title: String, isQuiet: Bool = false, _ run: @escaping () -> Void) { self.title = title; self.isQuiet = isQuiet; self.run = run }
    var body: some View { Button(title, action: run).buttonStyle(PanelButton(isQuiet: isQuiet, isOnGround: true)) }
}
/// More than fit scroll under the hand.
struct OfferRows<All: View>: View {
    let count: Int
    @ViewBuilder let all: () -> All
    var body: some View {
        Group { if count > 8 { ScrollView { VStack(alignment: .leading, spacing: 0, content: all) }.frame(height: 366) } else { VStack(alignment: .leading, spacing: 0, content: all) } }.padding(.top, 10)
    }
}
struct WordLink: View {
    let title: String, run: () -> Void
    init(_ title: String, _ run: @escaping () -> Void) { self.title = title; self.run = run }
    @State private var hovering = false
    var body: some View {
        Button(action: run) { Text(title).font(.panelStrong).paint(.mark).underline(hovering).lineLimit(1).frame(height: 18).contentShape(Rectangle().inset(by: -5)) }.buttonStyle(.plain).pointed($hovering)
    }
}

/// How far it is. The end of the one under way is not known, so the bar only comes near it.
private struct Going: View {
    let step: (now: Int, all: Int)?
    @State private var share = 0.0
    var body: some View {
        HStack(spacing: 12) {
            if let step {
                Capsule().fill(Ink.track).overlay { GeometryReader { g in Capsule().fill(Ink.free).frame(width: g.size.width * share) } }.clipShape(Capsule()).frame(height: 6)
                    .onChange(of: step.now, initial: true) { withAnimation(.easeOut(duration: 6)) { share = max(0, Double(step.now) - 0.1) / Double(max(1, step.all)) } }
                if step.all > 1, step.now > 0 { Text("\(step.now) / \(step.all)").font(.panelText).paint(.soft).fixedSize() }
            } else { ProgressView().controlSize(.small) }
        }
        .frame(height: 18).accessibilityElement(children: .combine)
    }
}

/// Buttons side by side: each as wide as its word, and what is left is shared out.
private struct Shares: Layout {
    private let gap: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: proposal.width ?? 280, height: subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let own = subviews.map { $0.sizeThatFits(.unspecified).width }, left = bounds.width - own.reduce(0, +) - gap * CGFloat(subviews.count - 1)
        var x = bounds.minX
        for (v, w) in zip(subviews, own) {
            let width = max(0, w + left / CGFloat(subviews.count))
            v.place(at: CGPoint(x: x, y: bounds.minY), proposal: .init(width: width, height: bounds.height))
            x += width + gap
        }
    }
}

/// How much is free, how much would be, and the limit the person has set.
struct RoomGauge: View {
    let now: Int64, after: Int64, limit: Int64
    var body: some View {
        GeometryReader { geo in
            let top = Double(max(after, limit)) * 1.22, w = geo.size.width
            let x = { @Sendable (v: Int64) in w * Double(v) / top }
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Ink.track)
                    .overlay(alignment: .leading) { Rectangle().fill(Ink.free).frame(width: x(after)) }
                    .overlay(alignment: .leading) { Rectangle().fill(Ink.fill).frame(width: x(now)) }
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous)).frame(height: 16).offset(y: 22)
                Capsule().fill(Ink.text).frame(width: 2, height: 24).offset(x: x(limit) - 1, y: 18)
                Text(tr("çegara \(Int(limit / 1_000_000_000))")).fixedSize().paint(.soft).alignmentGuide(.leading) { d in -min(max(0, x(limit) - d.width / 2), w - d.width) }
                // Where they would run into each other the title has said it already.
                if x(after) - x(now) > 96 { Text(tr("hozir \(Format.parts(now).number)")).fixedSize().paint(.soft).alignmentGuide(.leading) { d in -max(0, x(now) - d.width) }.offset(y: 44) }
                Text(tr("keyin \(Format.size(after))")).fontWeight(.semibold).paint(.text).fixedSize().alignmentGuide(.leading) { d in -max(0, x(after) - d.width) }.offset(y: 44)
            }
            .font(.panelSmall)
        }
        .frame(height: 62)
        .accessibilityElement()
        .accessibilityLabel(tr("hozir \(Format.size(now))") + ", " + tr("keyin \(Format.size(after))"))
    }
}

/// One line of an offer: ticked or not, or only shown.
struct OfferRow: View {
    /// nil where nothing can be chosen.
    var isOn: Bool?
    var isLocked = false
    let name: String, detail: String, size: Int64?
    var toggle: (() -> Void)?

    var body: some View {
        if let toggle, let isOn {
            Button(action: toggle) { row }.buttonStyle(.plain).accessibilityElement(children: .combine).tickRow(isOn, press: toggle)
        } else { row.accessibilityElement(children: .combine) }
    }
    private var row: some View {
        HStack(spacing: 10) {
            Group {
                if let isOn { tick(isOn) } else if isLocked { Image(systemName: "lock").font(.system(size: 12)).paint(.soft) } else { Color.clear }
            }
            .frame(width: 18, height: 18).frame(width: 20, alignment: .leading)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.panelStrong).paint(.text).truncationMode(.middle).line(17)
                Text(detail).font(.panelText).paint(.soft).line(17)
            }
            Spacer(minLength: 4)
            if let size { Text(Format.size(size)).font(.panelText).paint(isLocked ? .soft : .text).fixedSize() }
        }
        .frame(height: 42)
        .contentShape(Rectangle())
    }
    @ViewBuilder private func tick(_ isOn: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        if isOn { shape.fill(Ink.button).overlay { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white) } } else { shape.strokeBorder(Ink.soft, lineWidth: 1.5) }
    }
}

/// A box to tick, as large as a line of text.
struct SquareTick: View {
    let isOn: Bool
    var isByTheCube = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous), isDark = scheme == .dark
        ZStack {
            if isOn { shape.fill(Color(hex: 0x1c4fd6)); Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white) }
            else {
                shape.fill(isByTheCube ? (isDark ? Color(hex: 0x0a1432, 0.35) : .white.opacity(0.6)) : .white.opacity(isDark ? 0.05 : 1))
                shape.strokeBorder(Color(hex: isByTheCube ? (isDark ? 0x5b6c9c : 0x8499cc) : isDark ? 0x6d7385 : 0xaab2c4), lineWidth: 1.6)
            }
        }
        .frame(width: 20, height: 20)
        .accessibilityHidden(true)
    }
}

/// Lines of about the same length instead of a long one and a single word.
struct Balanced: Layout {
    var isLeading = false
    private func width(_ v: LayoutSubview, in room: CGFloat) -> CGFloat {
        let height = v.sizeThatFits(.init(width: room, height: nil)).height
        guard v.sizeThatFits(.unspecified).height < height else { return room }
        var (low, high) = (room / 2, room)
        while high - low > 4 {
            let mid = (low + high) / 2
            if v.sizeThatFits(.init(width: mid, height: nil)).height > height { low = mid } else { high = mid }
        }
        return high
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let v = subviews.first else { return .zero }
        return v.sizeThatFits(.init(width: width(v, in: proposal.width ?? 352), height: nil))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: isLeading ? bounds.minX : bounds.midX, y: bounds.minY), anchor: isLeading ? .topLeading : .top, proposal: .init(width: width(subviews[0], in: proposal.width ?? 352), height: nil))
    }
}
