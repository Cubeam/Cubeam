import CubeamCore
import SwiftUI

/// The panel under the menu bar, and the page of one of its blocks beside it.
struct PanelRoot: View {
    /// There is more room to the left of the panel than to the right of it, or the other way round.
    var isSideLeft = true
    @Environment(BarModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var isCalm

    var body: some View {
        HStack(alignment: .top, spacing: PanelSize.gap) {
            if isSideLeft { side }
            // Read as two wholes, the cards first. Side by side their lines would come mixed, by how high each stands.
            PanelMain().accessibilityElement(children: .contain).accessibilitySortPriority(1)
            if !isSideLeft { side }
        }
        .frame(width: PanelSize.window.width, height: PanelSize.window.height, alignment: .top)
        .overlay { HintLayer(width: PanelSize.window.width) }
        .coordinateSpace(.named("panel"))
        // The mark of the arrow keys is only drawn, so VoiceOver is told where it has come to, and what the press there has changed.
        .onChange(of: model.cursor) { tellPlace(after: .milliseconds(60)) }
        .onChange(of: model.pressed) { tellPlace(after: .milliseconds(300)) }
        // The page opens beside the cards and is read after them. With the arrow keys the pressed card is told instead.
        .onChange(of: model.page) { if let page = model.page, model.cursor == nil { Spoken.say(BarText.title(page), waits: true) } }
        .onChange(of: model.stage.isWork) { if !model.stage.isWork { tellEnd() } }
        .onChange(of: model.note.map { [$0.title, $0.line] }) { if let note = model.note { Spoken.say([note.title, note.line].filter { !$0.isEmpty }.joined(separator: ". ")) } }
    }
    private func tellPlace(after wait: Duration) {
        let id = model.cursor
        Spoken.tell(id, after: wait, in: { NSApp.windows.first { $0 is BarPanel } }) { model.cursor == id }
    }
    /// What the reading or the clean-up has come to. A trouble has words of its own.
    private func tellEnd() {
        Task {
            try? await Task.sleep(for: .milliseconds(100))
            guard !model.stage.isWork, model.note?.sign != .trouble else { return }
            if let o = model.stage.outcome { Spoken.say(BarText.title(o)) } else if let list = model.junk?.list { Spoken.say(list.size > 0 ? tr("\(Format.size(list.size)) keraksiz") : tr("Keraksiz fayllar aniqlanmadi")) }
        }
    }
    private var side: some View {
        ZStack(alignment: .top) {
            Color.clear
            if let page = model.page {
                PanelSide(page: page).accessibilityElement(children: .contain).accessibilityLabel(BarText.title(page))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in model.reshaped?() }
                    .transition(isCalm ? .identity : .asymmetric(insertion: .opacity.combined(with: .offset(x: isSideLeft ? 6 : -6)), removal: .identity))
            }
        }
        .frame(width: PanelSize.side)
        .animation(.easeOut(duration: 0.2), value: model.page == nil)
        .onChange(of: model.page == nil) { model.reshaped?() }
    }
}

/// The ground both of them stand on.
struct PanelGround: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Ink.ground, in: RoundedRectangle(cornerRadius: PanelSize.corner, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: PanelSize.corner, style: .continuous).strokeBorder(Ink.edge, lineWidth: 1).allowsHitTesting(false) }
            .clipShape(RoundedRectangle(cornerRadius: PanelSize.corner, style: .continuous))
    }
}
extension View {
    /// The place in a block, from its upper left corner. Only words and pictures: a press goes to the block under them.
    func at(_ x: CGFloat, _ y: CGFloat) -> some View { offset(x: x, y: y).allowsHitTesting(false) }
}

/// As high as its rows. The window keeps the height of all four.
struct PanelMain: View {
    @Environment(BarModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var isCalm
    var body: some View {
        let rows = model.rows
        VStack(spacing: 0) {
            PanelHead().frame(height: 58)
            VStack(spacing: PanelPlan.gap) { ForEach(rows) { CardRow(row: $0).transition(.card(isCalm)) } }.padding(.horizontal, PanelSize.edge)
            PanelFoot().frame(height: 46)
        }
        .frame(width: PanelSize.main.width, height: PanelPlan.height(of: rows), alignment: .top)
        .modifier(PanelGround())
        .animation(isCalm ? nil : Animation.panelBar.delay(0.1), value: rows)
        .onChange(of: PanelPlan.height(of: rows)) { model.reshaped?() }
    }
}
/// The cards that stand side by side.
struct CardRow: View {
    let row: PanelPlan.Row
    @Environment(\.accessibilityReduceMotion) private var isCalm
    var body: some View {
        HStack(spacing: PanelPlan.gap) {
            ForEach(row.cells) { c in
                Group {
                    switch c.card {
                    case .processor: ProcessorBlock()
                    case .memory: MemoryBlock()
                    case .disk: DiskBlock(width: c.width)
                    case .charge: ChargeBlock(width: c.width)
                    case .heat: HeatBlock(width: c.width)
                    case .fan: FanBlock(width: c.width)
                    case .trash: TrashBlock(width: c.width)
                    case .net: NetBlock(isWide: c.width == PanelPlan.whole)
                    case .projects: ProjectsBlock(isWide: c.width == PanelPlan.whole)
                    }
                }
                // What comes into a card that grows moves along with it.
                .geometryGroup().transition(.card(isCalm))
            }
        }
        .frame(width: PanelPlan.whole, height: row.height, alignment: .leading)
    }
}
private extension AnyTransition {
    /// A card has gone before anything moves over its place, and one that comes waits until its place is free.
    static func card(_ isCalm: Bool) -> AnyTransition {
        isCalm ? .identity : .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.36)), removal: .opacity.animation(.easeOut(duration: 0.1)))
    }
}
/// The right half of a card that has a whole row to itself. It is there in a small card too, out of sight, so that it also fades when the card becomes small.
private struct SecondHalf<Content: View>: View {
    let isShown: Bool, y: CGFloat, height: CGFloat
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var isCalm
    var body: some View {
        let fade: Animation? = isCalm ? nil : isShown ? .easeOut(duration: 0.2).delay(0.36) : .easeOut(duration: 0.1)
        content().frame(width: 178, height: height, alignment: .top)
            .animation(fade) { $0.opacity(isShown ? 1 : 0) }
            .at(184, y).accessibilityHidden(true, isEnabled: !isShown)
    }
}

// MARK: Head and foot

/// One sentence about now, and the way into Cubeam.
struct PanelHead: View {
    @Environment(BarModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @State private var hovering = false
    var body: some View {
        let s = model.sentence
        HStack(spacing: 8) {
            Button { if let page = s.page { model.go(page, at: s.at) } } label: {
                Text(s.title).font(.panelHead).tracking(0.1).paint(.text).lineLimit(1).minimumScaleFactor(0.7)
                    .id(s.title).transition(isCalm ? .identity : .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.25).delay(0.17)), removal: .opacity.animation(.easeOut(duration: 0.16))))
                    .frame(maxWidth: .infinity, alignment: .leading).frame(height: 28).contentShape(Rectangle())
            }
            .buttonStyle(.plain).allowsHitTesting(s.page != nil)
            .animation(.default, value: s.title)
            .place("say", corner: 8, run: s.page.map { p in { @MainActor in model.go(p, at: s.at) } })
            .accessibilityAddTraits(.updatesFrequently)
            Button { BarControl.openMain("") } label: {
                Image(nsImage: Self.own).resizable().interpolation(.high).frame(width: 36, height: 36)
                    .scaleEffect(hovering && !isCalm ? 1.05 : 1).animation(.easeOut(duration: 0.16), value: hovering).contentShape(Rectangle())
            }
            .buttonStyle(.plain).pointed($hovering).hint(tr("Cubeamʼni oçiş"), isName: true)
            .place("own", corner: 10, gap: 2) { BarControl.openMain("") }
        }
        .padding(.leading, 26).padding(.trailing, 12)
    }
    /// The app's own icon, also in a bare debug binary.
    private static let own: NSImage = {
        let file = BarControl.resources.appending(path: "Cubeam.icns")
        if let i = NSImage(contentsOf: file) { return i }
        #if DEBUG
        if let i = NSImage(contentsOf: URL(filePath: #filePath).appending(path: "../../../../Resources/Cubeam.iconset/icon_128x128.png").standardizedFileURL) { return i }
        #endif
        return NSApp.applicationIconImage
    }()
}

/// Sleep and settings, and until when the Mac may not go to sleep. A question that belongs to no row stands here with its words.
struct PanelFoot: View {
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    @State private var isOnCup = false
    var body: some View {
        HStack(spacing: 14) {
            if let w = model.footnote {
                Text(w.line).font(.panelText).paint(.soft).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                ForEach(Array(w.deeds.enumerated()), id: \.offset) { i, d in WordButton(title: d.title, id: "deed-\(i)", isSoft: d.isSoft, run: d.run) }
            } else {
                Button { model.askSleep() } label: {
                    HStack(spacing: 7) { Sign(name: "moon", box: 18); Text(tr("Macʼni uxlatiş")).font(.panelText) }
                        .paint(hovering ? .text : .soft).contentShape(Rectangle())
                }
                .buttonStyle(.plain).pointed($hovering).place("sleep", corner: 6) { model.askSleep() }
                Spacer(minLength: 0)
                HStack(spacing: 7) {
                    if let until = model.awakeUntil {
                        Button { model.press(.settings) } label: {
                            HStack(spacing: 7) { Sign(name: "cup.and.saucer", box: 18); Text(until == .distantFuture ? tr("Doim") : BarText.time(until)).font(.panelText) }
                                .paint(isOnCup ? .text : .soft).padding(.horizontal, 6).frame(height: 28)
                                .background { if isOnCup { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.cell) } }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).pointed($isOnCup).hint(BarText.holding(until), isName: true).place("cup", corner: 8, gap: 1) { model.press(.settings) }
                    }
                    SignButton(sign: "gearshape", title: tr("Sozlamalar"), id: "settings", size: 15, isOn: model.page == .settings) { model.press(.settings) }.padding(.trailing, -4)
                }
            }
        }
        .padding(.leading, 26).padding(.trailing, model.footnote == nil ? 20 : 26)
    }
}

// MARK: Blocks

/// One part of the Mac. Pressed anywhere but on its button it opens its page.
struct PanelBlock<Content: View>: View {
    let page: BarModel.Page, width: CGFloat, height: CGFloat
    /// A second block of the same page has a name of its own, for the keyboard and for VoiceOver.
    var id = "", title = ""
    /// The figure of the block in words. The button says it, so the figure itself and the name above it are no stops of their own for VoiceOver.
    var said = ""
    @ViewBuilder let content: () -> Content
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        let isChosen = model.page == page || page == .disk && model.page == .junk
        ZStack(alignment: .topLeading) {
            Button { model.press(page) } label: {
                RoundedRectangle(cornerRadius: PanelSize.block, style: .continuous).fill(isChosen ? Ink.chosen : hovering ? .over : .cell).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel(tr("\(title.isEmpty ? BarText.title(page) : title), tafsilot")).accessibilityValue(said)
            .accessibilityAddTraits(isChosen ? [.updatesFrequently, .isSelected] : .updatesFrequently)
            .place("block-\(id.isEmpty ? page.rawValue : id)", corner: PanelSize.block, gap: 1) { model.press(page) }
            content()
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: PanelSize.block, style: .continuous))
        .environment(\.isInChosen, isChosen).environment(\.blockWidth, width)
        .pointed($hovering)
    }
}
private extension View {
    /// The button at the foot of a small block.
    func foot(_ height: CGFloat) -> some View { frame(width: 156, height: 32).offset(x: 14, y: height - 44) }
}
/// "11,5 GB band": the figure moves, its unit and its word stay where they are.
struct BlockFigure: View {
    let text: String, value: Double
    var unit = "", word = "", size: CGFloat = 22, weight = Font.Weight.medium, ink = Ink.text
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Figure(text, value).font(.panelFigure(size, weight)).tracking(-0.2)
            if !unit.isEmpty { Text(unit).font(.panelFigure(size, weight)).tracking(-0.2) }
            if !word.isEmpty { Text(word).font(.panelText).paint(.soft).padding(.leading, 5) }
        }
        .paint(ink).lineLimit(1).fixedSize().accessibilityHidden(true)
    }
}
private struct Caption: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.panelText).paint(.soft).line().accessibilityHidden(true) }
}

/// Who it is and how much of something they have, on one line of a block.
private struct WhoLine<Icon: View>: View {
    let name: String, value: String, number: Double
    @ViewBuilder let icon: () -> Icon
    var body: some View {
        HStack(spacing: 0) {
            icon().frame(width: 20, height: 20).padding(.trailing, 8)
            Text(name).font(.panelText).minimumScaleFactor(0.8).truncationMode(.tail)
            Spacer(minLength: 4)
            Figure(value, number).font(.panelStrong)
        }
        .paint(.text).lineLimit(1).frame(height: 20).accessibilityElement(children: .combine)
    }
}

/// What is wrong, at the upper right corner of a block.
private struct Corner: View {
    let text: String
    @Environment(\.blockWidth) private var width
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.panelStrong).paint(.lowText).fixedSize().line().frame(width: width - 28, alignment: .trailing).at(14, 12) }
}
private extension EnvironmentValues { @Entry var blockWidth: CGFloat = 184 }

struct ProcessorBlock: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        PanelBlock(page: .processor, width: PanelPlan.whole, height: 134, said: "\(max(1, Int(model.live.load.rounded())))%") {
            LoadLine(live: model.live, window: 90, top: 26, corner: PanelSize.block, isInBlock: true).frame(width: PanelPlan.whole, height: 92).at(0, 42)
            Caption(tr("Protsessor")).at(14, 12)
            // The card of the heat says it where there is one.
            if model.isHot, let t = model.vitals?.sensors.chip, !model.shows(.heat) { Corner(BarText.degrees(t)) }
            let l = model.live.load
            BlockFigure(text: "\(max(1, Int(l.rounded())))", value: l, unit: "%", size: 28, weight: .regular).frame(height: 36).at(14, 30)
        }
    }
}

struct MemoryBlock: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let live = model.live, short = model.isMemoryShort, spare = model.spareMemory
        PanelBlock(page: .memory, width: 184, height: 152, said: "\(BarText.tenths(live.memory)) \(BarText.gb) \(tr("band"))") {
            Caption(tr("Xotira")).at(14, 12)
            if short {
                HStack(spacing: 0) { Text("Swap "); Figure(BarText.tenths(live.swap), live.swap); Text(" " + BarText.gb) }.font(.panelStrong).paint(.lowText).fixedSize().line()
                    .frame(width: 156, alignment: .trailing).at(14, 12)
            }
            BlockFigure(text: BarText.tenths(live.memory), value: live.memory, unit: " " + BarText.gb, word: tr("band")).frame(height: 30).at(14, 30)
            MemoryCells(used: live.memory, spare: spare, swap: short ? live.swap : 0).at(14, 68)
            if model.isRelieving {
                Text(tr("Böşatilyapti")).font(.panelText).paint(.soft).line(32).at(14, 108)
            } else if let r = model.relieved {
                Text(r.freed > 50_000_000 ? tr("\(Format.memory(r.freed)) böşadi") : tr("Yopildi")).font(.panelText).paint(.soft).line(32).at(14, 108)
            } else if spare > 0.05 {
                Button(tr("\(BarText.tenths(spare)) \(BarText.gb) böşatiş")) { model.relieve() }.buttonStyle(PanelButton(isQuiet: true))
                    .hint(model.idleApps.map(BarText.name).joined(separator: ", ")).place("relieve", corner: 11, gap: 1) { model.relieve() }.foot(152)
            } else if let p = model.heaviest, case let size = live.sizes[p.id] ?? PanelLive.gigabytes(p.memory) {
                // Nothing to free, so it says who holds the most.
                WhoLine(name: BarText.name(p), value: "\(BarText.tenths(size)) \(BarText.gb)", number: size) { ProgramIcon(program: p, size: 20) }.id(p.id).frame(width: 156, height: 32).at(14, 108)
            }
        }
    }
}

/// Sixteen cells of memory: what is taken, blue what can be freed at once, amber what macOS had to carry to the disk.
struct MemoryCells: View {
    let used: Double, spare: Double, swap: Double
    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var isCalm
    var body: some View {
        let cell = PanelLive.gigabytes(Int64(Measure.room)) / 16
        // Half a cell does not come and go.
        let cells = shown == 0 || abs(used / cell - shown) > 0.6 ? (used / cell).rounded() : shown
        let free = spare > 0.05 ? min(cells, max(1, (spare / cell).rounded())) : 0, over = swap > 0 ? min(3, max(1, (swap / 2).rounded())) : 0
        CellShape(taken: cells - free, free: free, over: over)
            .frame(width: 156, height: 24)
            .animation(isCalm ? nil : .panelBar, value: [cells, free, over])
            .onChange(of: cells, initial: true) { shown = cells }
            .accessibilityHidden(true)
    }
}
private struct CellShape: View, @preconcurrency Animatable {
    var taken: Double, free: Double, over: Double
    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { .init(taken, .init(free, over)) }
        set { (taken, free, over) = (newValue.first, newValue.second.first, newValue.second.second) }
    }
    @Environment(\.self) private var environment
    var body: some View {
        Canvas { c, size in
            let step = 9.875, width = 7.875, whole = size.width + over * step + min(1, over)
            c.scaleBy(x: size.width / whole, y: 1)
            func cells(_ from: Double, _ count: Int) -> Path { Path { p in for i in 0..<count { p.addRoundedRect(in: CGRect(x: from + Double(i) * step, y: 0, width: width, height: size.height), cornerSize: CGSize(width: 2.2, height: 2.2), style: .continuous) } } }
            var g = c
            g.clip(to: cells(0, 16))
            g.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Ink.track.resolve(in: environment)))
            g.fill(Path(CGRect(x: 0, y: 0, width: max(0, taken) * step, height: size.height)), with: .color(Ink.fill.resolve(in: environment)))
            g.fill(Path(CGRect(x: max(0, taken) * step, y: 0, width: free * step, height: size.height)), with: .color(Ink.free.resolve(in: environment)))
            guard over > 0 else { return }
            var s = c
            s.clip(to: cells(159, 3))
            s.fill(Path(CGRect(x: 159, y: 0, width: over * step, height: size.height)), with: .color(Ink.low.resolve(in: environment)))
        }
    }
}

/// The disk. Alone in its row it has a longer bar, and beside the button the one that takes the most room.
struct DiskBlock: View {
    let width: CGFloat
    @Environment(BarModel.self) private var model
    private var long: CGFloat { width - 28 }
    var body: some View {
        PanelBlock(page: .disk, width: width, height: 152, said: said) {
            let stage = model.stage, out = stage.outcome
            Caption(title).at(14, 12)
            if let out, out.failed > 0 { Corner(tr("\(out.failed) tasi qoldi")) }
            switch stage {
            case .looking(let l): looking(l)
            case .cleaning(let s), .erasing(let s): progress(s.done, s.total)
            case .idle, .returning, .done: room
            }
            Group {
                if stage.isWork {
                    if stage != .returning { button(tr("Töxtatiş"), isQuiet: true) { model.stopCleaning() }.disabled(model.isStopping) }
                } else if let out, out.freed > 0 || model.binned > 0 {
                    Text(out.freed > 0 ? tr("\(Format.size(out.freed)) böşadi") : tr("Savatga köçirildi")).font(.panelText).paint(.soft).line().frame(maxWidth: .infinity, alignment: .leading)
                } else if model.found > 0 {
                    let run = { @MainActor in model.showFound() }
                    Button(action: run) {
                        HStack(spacing: 7) { Image(systemName: "chevron.left").font(.system(size: 10, weight: .semibold)); Text(tr("\(Format.size(model.found)) keraksiz")) }
                    }
                    .buttonStyle(PanelButton()).place("clean", corner: 11, gap: 1, run: run)
                } else { button(tr("Tekşiriş"), isQuiet: true) { model.look() } }
            }
            .foot(152)
            SecondHalf(isShown: width == PanelPlan.whole && !stage.isWork, y: 114, height: 20) {
                if let o = model.largest { WhoLine(name: HistoryText.name(o.owner), value: Format.size(o.size), number: Double(o.size)) { OwnerSign(owner: o.owner) } }
            }
        }
    }
    private var said: String {
        switch model.stage {
        case .idle, .returning, .done: model.disk.map { tr("\(Format.size($0.free)) böş") } ?? ""
        case .looking(let l): "\(title), \(l.found > 0 ? tr("\(Format.size(l.found)) topildi") : "\(l.done.count) / \(l.places.count)")"
        case .cleaning(let s), .erasing(let s): "\(title), \(BarText.part(s.done, of: s.total)) / \(Format.size(s.total))"
        }
    }
    private var title: String {
        switch model.stage {
        case .idle, .returning, .done: tr("Disk")
        case .looking: tr("Tekşirilmoqda")
        case .cleaning: tr("Tozalanmoqda")
        case .erasing: tr("Savatdan öçirilmoqda")
        }
    }
    private func button(_ title: String, isQuiet: Bool = false, _ run: @escaping @MainActor () -> Void) -> some View {
        Button(title, action: run).buttonStyle(PanelButton(isQuiet: isQuiet)).place("clean", corner: 11, gap: 1, run: run)
    }
    /// The free room, and in the bar the part of the used one that can go. What lies in the Trash because of the panel takes up room too.
    @ViewBuilder private var room: some View {
        if let d = model.disk {
            let free = Format.parts(d.free), isTight = model.isDiskTight, total = Double(max(1, d.total)), used = Double(d.used) / total
            let can = min(used, Double((model.stage.outcome == nil ? model.found : 0) + model.binned) / total)
            BlockFigure(text: free.number, value: Double(d.free), unit: " " + free.unit, word: tr("böş"), ink: isTight ? .lowText : .text).frame(height: 30).at(14, 30)
            HStack(spacing: 0) {
                Rectangle().fill(Ink.fill).frame(width: long * (used - can))
                Rectangle().fill(Ink.free).frame(width: long * can)
                Spacer(minLength: 0)
            }
            .modifier(Bar(width: long, value: [used, can]))
        }
    }
    /// One piece of the bar for each section.
    @ViewBuilder private func looking(_ l: QuickLook) -> some View {
        let size = Format.size(l.found)
        // Before anything is found it says how far it is.
        BlockFigure(text: l.found > 0 ? tr("\(size) topildi") : "\(l.done.count) / \(l.places.count)", value: Double(l.found), size: 20).frame(height: 30).at(14, 30)
        HStack(spacing: 3) { ForEach(l.places, id: \.self) { p in Rectangle().fill(l.done.contains(p) ? Ink.free : .track) } }.modifier(Bar(width: long, value: [Double(l.done.count)], isParted: true))
    }
    @ViewBuilder private func progress(_ done: Int64, _ total: Int64) -> some View {
        let all = Format.parts(total), share = min(1, Double(done) / Double(max(1, total)))
        BlockFigure(text: BarText.part(done, of: total), value: Double(done), unit: " / \(all.number) \(all.unit)", size: 20).frame(height: 30).at(14, 30)
        HStack(spacing: 0) { Rectangle().fill(Ink.free).frame(width: long * share); Spacer(minLength: 0) }.modifier(Bar(width: long, value: [share]))
    }
    private struct Bar: ViewModifier {
        let width: CGFloat, value: [Double]
        var isParted = false
        func body(content: Content) -> some View {
            content.frame(width: width, height: 24).background(isParted ? AnyShapeStyle(.clear) : AnyShapeStyle(Ink.track)).clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .animation(.panelBar, value: value).accessibilityHidden(true).at(14, 68)
        }
    }
}

/// Everything with a charge: three in a whole row, and as many as there is room for in a part of it.
struct ChargeBlock: View {
    let width: CGFloat
    @Environment(BarModel.self) private var model
    var body: some View {
        let all = model.shownCharges(in: width), one = (width - 28 - 22 * CGFloat(max(1, all.count) - 1)) / CGFloat(max(1, all.count))
        // Alone in more than the narrowest card the Mac has room to say how long it lasts.
        let left = all.count == 1 && all[0].id == "mac" && width > PanelPlan.narrow ? model.vitals?.battery.map(BarText.left) ?? [] : []
        PanelBlock(page: .battery, width: width, height: 78) {
            HStack(alignment: .top, spacing: 22) {
                ForEach(all) { c in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 9) {
                            DeviceSign(name: c.sign, box: 22, bolt: c.isUnderfed ? .lowText : c.isFed ? .powerText : nil).foregroundStyle(c.isLow || c.isUnderfed ? Ink.lowText : .soft)
                            if let n = c.charge { Figure("\(n)%", Double(n)).font(.panelFigure(20)).tracking(-0.2).paint(c.isLow || c.isUnderfed ? .lowText : .text) } else { Text(tr("Uzilgan")).font(.panelText).paint(.soft).minimumScaleFactor(0.8).lineLimit(1) }
                            if !left.isEmpty {
                                ViewThatFits(in: .horizontal) { ForEach(left, id: \.self) { Text($0).minimumScaleFactor($0 == left.last ? 0.8 : 1) } }
                                    .font(.panelText).paint(.soft).lineLimit(1).frame(maxWidth: .infinity, alignment: .trailing)
                            }
                        }
                        .frame(height: 30)
                        Gauge(share: Double(c.charge ?? 0) / 100, isLow: c.isLow || c.isUnderfed, isFed: c.isFed)
                    }
                    .frame(width: one, alignment: .leading)
                    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(([c.words] + left.prefix(1)).joined(separator: ", "))
                }
            }
            .at(14, 16)
            if all.isEmpty, model.isWhole { Text(tr("Zaryadli qurilma yöq")).font(.panelText).paint(.soft).lineLimit(2).minimumScaleFactor(0.8).frame(width: width - 28, height: 50, alignment: .leading).at(14, 14) }
        }
    }
}
/// How warm the chip is. The words follow macOS: it is too hot only when the Mac is slowed down because of it.
struct HeatBlock: View {
    let width: CGFloat
    @Environment(BarModel.self) private var model
    var body: some View {
        let t = model.vitals?.sensors.chip
        SmallBlock(id: "heat", title: tr("Harorat"), sign: "thermometer.medium", width: width, text: t.map(BarText.degrees) ?? "", value: t ?? 0,
                   word: t.map { model.isHot ? tr("qizib ketgan") : $0 < 80 ? tr("meʼyorda") : tr("yuqori") } ?? "", isLow: model.isHot)
    }
}
/// The faster of the fans. It stands beside the heat where there is no charge.
struct FanBlock: View {
    let width: CGFloat
    @Environment(BarModel.self) private var model
    var body: some View {
        let top = model.live.fans.max() ?? 0
        SmallBlock(id: "fan", title: tr("Ventilyator"), sign: "fan", width: width, text: top > 0 ? BarText.turns(top) : tr("Jim"), value: top, word: top > 0 ? tr("ayl/daq") : tr("ventilyator"))
    }
}
/// What lies in the Trash. Its page is that of the disk, where it can be opened and emptied.
struct TrashBlock: View {
    let width: CGFloat
    @Environment(BarModel.self) private var model
    var body: some View {
        let bin = model.trash, isEmpty = bin?.isEmpty == true, size = bin.map { Format.parts($0.size) }
        SmallBlock(page: .disk, id: "trash", title: tr("Savat"), sign: "trash", width: width, text: isEmpty ? tr("Böş") : size?.number ?? BarText.none, value: Double(bin?.size ?? 0),
                   unit: isEmpty ? "" : size?.unit ?? "", word: isEmpty || bin == nil ? tr("Savat") : tr("Savatda"))
    }
}
/// A sign, its figure and a word under it. In a row of its own the word stands at the other end.
private struct SmallBlock: View {
    var page = BarModel.Page.processor
    let id: String, title: String, sign: String, width: CGFloat, text: String, value: Double
    var unit = ""
    let word: String
    var isLow = false
    var body: some View {
        // "Savat, böş" and not "Savat, böş, Savat".
        PanelBlock(page: page, width: width, height: 78, id: id, title: title, said: [[text, unit].filter { !$0.isEmpty }.joined(separator: " "), word.lowercased() == title.lowercased() ? "" : word].filter { !$0.isEmpty }.joined(separator: ", ")) {
            Group {
                if width == PanelPlan.whole { HStack(spacing: 8) { figure; Spacer(minLength: 0); about } } else { VStack(alignment: .leading, spacing: 2) { figure; about } }
            }
            .frame(width: width - 28, height: 50, alignment: .leading).accessibilityHidden(true).at(14, width == PanelPlan.whole ? 14 : 16)
        }
    }
    private var figure: some View {
        HStack(spacing: 9) {
            Image(systemName: sign).font(.system(size: 16.7)).paint(isLow ? .lowText : .soft).accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Figure(text, value).font(.panelFigure(20)).tracking(-0.2).paint(isLow ? .lowText : .text)
                if !unit.isEmpty { Text(unit).font(.panelText).paint(.soft).fixedSize() }
            }
        }
        .frame(height: 30)
    }
    private var about: some View { Text(word).font(.panelText).paint(isLow ? .lowText : .soft).minimumScaleFactor(0.8).line() }
}

/// Apple's own sign of a device. While power comes in a bolt stands beside it, never upon it.
struct DeviceSign: View {
    let name: String, box: CGFloat
    var bolt: Ink?
    var body: some View {
        HStack(spacing: 1) {
            Image(systemName: name).font(.system(size: box * 0.76, weight: .regular)).frame(width: box, height: box)
            if let bolt { Bolt(box: box).paint(bolt) }
        }
        .accessibilityHidden(true)
    }
}
struct Bolt: View {
    let box: CGFloat
    var body: some View { Image(systemName: "bolt.fill").font(.system(size: box * 0.48)).frame(width: box * 0.42, height: box).accessibilityHidden(true) }
}

struct NetBlock: View {
    let isWide: Bool
    @Environment(BarModel.self) private var model
    var body: some View {
        PanelBlock(page: .network, width: isWide ? 376 : 184, height: 138, said: model.outage == nil ? BarText.ways(down: "\(BarText.flow(model.live.down)) \(BarText.mbs)", up: "\(BarText.flow(model.live.up)) \(BarText.mbs)") : "") {
            HStack(spacing: 6) {
                NetSign(kind: model.linkKind, signal: model.vitals?.network.signal, box: 18)
                Text(model.linkName).font(.panelText).lineLimit(1).truncationMode(.tail)
            }
            .paint(.soft).frame(width: 156, height: 18, alignment: .leading).at(14, 12)
            if let o = model.outage { broken(o) } else {
                flowing
                SecondHalf(isShown: isWide, y: 11, height: 109) { NetUsers() }
            }
        }
    }
    @ViewBuilder private var flowing: some View {
        let live = model.live
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            way("arrow.down", live.down).frame(width: 60, alignment: .leading)
            way("arrow.up", live.up).frame(width: 58, alignment: .leading)
            Text(BarText.mbs).font(.panelText).paint(.soft).fixedSize()
        }
        .frame(height: 30).accessibilityHidden(true).at(14, 30)
        if model.book.now != nil {
            HStack(spacing: 0) { Figure(BarText.sum(live.spent), live.spent); Text(" " + tr("\(BarText.gb) sarflandi")) }.font(.panelText).paint(.soft).fixedSize().line().accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(BarText.sum(live.spent) + " " + tr("\(BarText.gb) sarflandi")).at(14, 60)
        }
        SpeedButton().foot(138)
    }
    private func way(_ sign: String, _ v: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Image(systemName: sign).font(.system(size: 13, weight: .medium)).paint(.soft).frame(width: 13.5).accessibilityHidden(true)
            Figure(BarText.flow(v), v).font(.panelFigure(22)).tracking(-0.2).paint(.text)
        }
        .fixedSize()
    }
    @ViewBuilder private func broken(_ o: Outage) -> some View {
        let f = BarText.fault(o, model.linkKind, since: model.outageSince), why = model.attempts["wifi"]?.title ?? f.why
        let width: CGFloat = isWide ? 348 : 156
        ChainPicture(outage: o, kind: model.linkKind).frame(width: width, height: 30).at(14, 30)
        if !why.isEmpty { Text(why).font(.panelText).paint(.lowText).minimumScaleFactor(0.8).line().frame(width: width, alignment: .leading).at(14, 60) }
        if o == .link, model.linkKind == .wifi, model.isJoining {
            Text(tr("Ulanmoqda")).font(.panelText).paint(.soft).line(32).at(14, 94)
        } else if o == .link, model.linkKind == .wifi {
            Button(tr("Qayta ulaş")) { model.rejoinNow() }.buttonStyle(PanelButton(isQuiet: true)).place("rejoin", corner: 11, gap: 1) { model.rejoinNow() }.foot(138)
        } else { Text(f.tip).font(.panelText).paint(.soft).line(32).at(14, 94) }
        // The words about the provider say it already.
        if isWide, o == .link || o == .router { Text(BarText.since(cut: model.outageSince)).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line(32).frame(width: 178, alignment: .trailing).at(184, 94) }
    }
}

/// Who uses the internet, where nothing else stands beside it: level with the name of the network, half way, and with the button.
struct NetUsers: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        VStack(spacing: 24.5) {
            ForEach(model.netUsers, id: \.user) { u in WhoLine(name: BarText.name(u.user), value: BarText.traffic(u.bytes), number: Double(u.bytes)) { UserIcon(user: u.user, size: 20) } }
        }
    }
}

/// Measures the speed right where it is pressed: the ground fills while it goes on, and the answer stays.
struct SpeedButton: View {
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        switch model.speed {
        case .unknown:
            Button { model.measureSpeed() } label: { HStack(spacing: 7) { Sign(name: "gauge.with.dots.needle.67percent", box: 18, size: 14); Text(tr("Tezlikni ölçaş")) } }
                .buttonStyle(PanelButton(isQuiet: true)).place("speed", corner: 11, gap: 1) { model.measureSpeed() }
        case .failed: again(tr("Tezlik ölçanmadi"))
        case .known(let s): again(BarText.speeds(s), said: BarText.said(s))
        case .measuring(let run):
            Button { model.stopMeasuring() } label: {
                HStack(spacing: 0) { Text(BarText.arrow(run.way)); Figure("\(Int((model.speedNow / 1e6).rounded()))", model.speedNow); Text(" " + tr("Mbit/s")) }
                    .font(.panelBold).paint(.text).frame(maxWidth: .infinity).frame(height: 32)
                    .background(alignment: .leading) { GeometryReader { g in Rectangle().fill(Ink.run).frame(width: g.size.width * model.speedShare).animation(.linear(duration: 1), value: model.speedShare) } }
                    .background(Ink.track).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
            }
            .buttonStyle(.plain).hint(tr("Töxtatiş")).place("speed", corner: 11, gap: 1) { model.stopMeasuring() }
        }
    }
    /// What came of it, and pressed it is measured anew.
    private func again(_ text: String, said: String? = nil) -> some View {
        Button { model.measureSpeed() } label: {
            HStack(spacing: 5) {
                Text(text).font(.panelStrong).paint(.text).minimumScaleFactor(0.8).accessibilityLabel(said ?? text)
                Image(systemName: "arrow.clockwise").font(.system(size: 11)).paint(.soft).frame(width: 16).accessibilityHidden(true)
            }
            .lineLimit(1).padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 32)
            .background(hovering ? Ink.tintOver : .tint, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).pointed($hovering).hint(tr("Qayta ölçaş")).place("speed", corner: 11, gap: 1) { model.measureSpeed() }
    }
}

/// How the Mac is joined to the internet.
enum LinkKind: Equatable { case none, wifi, iPhone, hotspot, cable }
struct NetSign: View {
    let kind: LinkKind
    var signal: Double?
    let box: CGFloat
    var body: some View {
        switch kind {
        case .wifi: Sign(name: "wifi", box: box, value: signal ?? 1)
        case .none: Sign(name: "wifi.slash", box: box)
        case .iPhone, .hotspot: Sign(name: "iphone", box: box)
        case .cable: Sign(name: "cable.connector", box: box)
        }
    }
}
/// The Mac, the router and the internet beyond it, and where it is cut.
struct ChainPicture: View {
    let outage: Outage, kind: LinkKind
    var body: some View {
        HStack(spacing: 0) {
            Sign(name: "macbook", box: 20, size: 15)
            wire(isCut: outage == .link, isDead: false)
            Sign(name: kind == .iPhone ? "iphone" : "wifi.router", box: 20, size: 15).foregroundStyle(outage == .router ? Ink.lowText : .soft)
            wire(isCut: outage == .provider, isDead: outage != .provider)
            Sign(name: "globe", box: 20, size: 15)
        }
        .paint(.soft).accessibilityHidden(true)
    }
    private func wire(isCut: Bool, isDead: Bool) -> some View {
        GeometryReader { g in
            let w = g.size.width, y = g.size.height / 2
            if isCut {
                Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: w * 0.26, y: y)); p.move(to: CGPoint(x: w * 0.74, y: y)); p.addLine(to: CGPoint(x: w, y: y)) }.stroke(Ink.low, lineWidth: 2)
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).paint(.lowText).position(x: w / 2, y: y)
            } else { Capsule().fill(isDead ? Ink.track : .fill).frame(height: 2).position(x: w / 2, y: y) }
        }
        .padding(.horizontal, 6)
    }
}

struct ProjectsBlock: View {
    let isWide: Bool
    @Environment(BarModel.self) private var model
    var body: some View {
        let all = model.projects, sessions = all.reduce(0) { $0 + $1.sessions }, servers = all.reduce(0) { $0 + $1.servers.count }
        let count = all.isEmpty ? model.isWhole ? BarText.no : BarText.none : tr("\(all.count) ta")
        PanelBlock(page: .projects, width: isWide ? 376 : 184, height: 138, said: count) {
            Caption(tr("Loyihalar")).at(14, 12)
            // The upper right corner of a wide block belongs to the projects.
            if model.background.news > 0 { Corner(tr("\(model.background.news) ta xato")).environment(\.blockWidth, 184) }
            SecondHalf(isShown: isWide, y: 11, height: 109) {
                VStack(spacing: 24.5) {
                    ForEach(all.prefix(3)) { p in
                        let size = PanelLive.gigabytes(p.memory)
                        WhoLine(name: p.name, value: "\(BarText.tenths(size)) \(BarText.gb)", number: size) { Sign(name: p.isShared ? "square.stack" : "folder", box: 20, size: 14).paint(.soft) }
                    }
                }
            }
            Text(count).font(.panelFigure(22)).tracking(-0.2).paint(.text).frame(height: 30).accessibilityHidden(true).at(14, 30)
            VStack(alignment: .leading, spacing: 8) {
                if sessions > 0 { line(tr("\(sessions) ta Claude")) { AppPicture(source: Tool.claude.picture, size: 18) { Sign(name: Tool.claude.picture.symbol, box: 18) } } }
                if servers > 0 { line(tr("\(servers) ta server")) { Sign(name: "server.rack", box: 18) } }
            }
            .frame(height: 112, alignment: .bottomLeading).at(14, 13)
        }
    }
    private func line(_ text: String, @ViewBuilder _ icon: () -> some View) -> some View {
        HStack(spacing: 8) { icon().frame(width: 18, height: 18); Text(text).font(.panelText).lineLimit(1).fixedSize() }.paint(.soft).frame(height: 20)
    }
}
