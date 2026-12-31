import CubeamCore
import SwiftUI

/// What can go, beside the panel: the reading, the list with its ticks, the clean-up and what came of it. The main window is not needed for any of that.
struct JunkPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        switch model.stage {
        case .looking(let l): Looking(look: l)
        case .cleaning(let s): Working(step: s, title: tr("Tozalanmoqda"))
        case .erasing(let s): Working(step: s, title: tr("Savatdan öçirilmoqda"))
        case .idle, .returning, .done:
            if let o = model.stage.outcome { Ended(outcome: o) } else { Found() }
            if let list = model.junk?.list { ByHandRows(list: list) }
            if model.junk?.isPartial == true, model.stage.outcome == nil { AccessRow() }
        }
    }
}

// MARK: Under way

/// Section by section: those behind it with what they hold, the one it is in, and those to come.
private struct Looking: View {
    let look: QuickLook
    var body: some View {
        SideHead(tr("Tekşirilmoqda"))
        Moving(text: look.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
        ForEach(look.places, id: \.self) { p in
            let isDone = look.done.contains(p)
            StepRow(place: p, size: isDone ? look.sizes[p.rawValue] : nil, mark: isDone ? .done : look.now == p ? .now : .later)
        }
    }
}
private struct Working: View {
    let step: QuickClean.Step, title: String
    @Environment(BarModel.self) private var model
    var body: some View {
        SideHead(title)
        Moving(text: model.isStopping ? tr("Joriy fayldan keyin töxtatiladi") : step.name.isEmpty ? " " : tr("Hozir: \(step.name)"))
        ForEach(QuickList.Place.allCases.filter { step.left[$0.rawValue] != nil }, id: \.self) { p in
            let left = step.left[p.rawValue] ?? 0
            StepRow(place: p, size: left > 0 ? left : nil, mark: left > 0 ? .none : .done)
        }
    }
}
/// The path or the name that changes all the time.
private struct Moving: View {
    let text: String
    var body: some View { Text(text).font(.panelText).paint(.soft).truncationMode(.middle).line().padding(.top, 2).padding(.bottom, 10).accessibilityHidden(true) }
}
private struct StepRow: View {
    enum Mark { case done, now, later, none }
    let place: QuickList.Place, size: Int64?, mark: Mark
    var body: some View {
        HStack(spacing: 0) {
            PlaceSign(place: place).padding(.trailing, 10)
            Text(place.section.title).font(.panelText).paint(.text)
            Spacer(minLength: 8)
            if let size { Text(Format.size(size)).font(.panelStrong).paint(.text).fixedSize() }
            Group {
                switch mark {
                case .done: Sign(name: "checkmark", box: 18, size: 11, weight: .medium).paint(.soft)
                case .now: ProgressView().controlSize(.mini)
                case .later, .none: Color.clear
                }
            }
            .frame(width: 18, height: 18).padding(.leading, 10)
        }
        .line(34).opacity(mark == .later ? 0.4 : 1).accessibilityElement(children: .combine)
    }
}
/// The sign of a section as it is cut into the cube.
private struct PlaceSign: View {
    let place: QuickList.Place
    private struct Lines: Shape {
        let sign: CubeSign
        func path(in r: CGRect) -> Path { Path(CubeSigns.path(sign)).applying(.init(scaleX: r.width / 24, y: r.height / 24)) }
    }
    private var sign: CubeSign? { switch place { case .junk: .crossed; case .agents: .spark; case .developer: .code; case .large: .large; case .apps: nil } }
    var body: some View {
        Group {
            if let sign { Lines(sign: sign).stroke(Ink.soft, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round)).frame(width: 17, height: 17) } else { Sign(name: "square.grid.2x2", box: 20, size: 14).paint(.soft) }
        }
        .frame(width: 20, height: 20).accessibilityHidden(true)
    }
}

// MARK: The list

private struct Found: View {
    @Environment(BarModel.self) private var model
    @State private var open: Set<QuickList.Place> = []
    var body: some View {
        if let list = model.junk?.list, list.size > 0 {
            HStack(spacing: 8) {
                SideHead(tr("\(Format.size(list.size)) keraksiz"))
                Spacer(minLength: 0)
                again
            }
            Text(BarText.plan(list)).font(.panelText).paint(.soft).lineSpacing(2).fixedSize(horizontal: false, vertical: true).frame(minHeight: 18).padding(.top, 2).padding(.bottom, 10)
            ForEach(list.places, id: \.self) { p in
                let parts = list.parts(of: p), isOpen = open.contains(p)
                JunkRow(id: p.rawValue, title: p.section.title, parts: parts, isOpen: isOpen) { model.tick(p) } fold: {
                    withAnimation(.easeOut(duration: 0.18)) { if isOpen { open.remove(p) } else { open.insert(p) } }
                }
                if isOpen { ForEach(parts) { part in JunkRow(id: part.id, title: part.reason.title.text, parts: [part]) { model.tick(p, part.reason) } } }
            }
            let run = { @MainActor in model.clean() }
            Button(action: run) { Text(list.chosen > 0 ? tr("Tozalaş") + " " + Format.size(list.chosen) : tr("Tozalaş")) }
                .buttonStyle(PanelButton(height: 36, corner: 10)).disabled(list.chosen == 0 || model.stage.isWork)
                .place("run", corner: 12, gap: 1, run: list.chosen > 0 ? run : nil)
                .padding(.top, 12).padding(.bottom, model.binned > 0 || !list.rest.isEmpty ? 2 : 6)
        } else {
            HStack(spacing: 8) {
                SideHead(tr("Keraksiz fayllar aniqlanmadi"))
                Spacer(minLength: 0)
                again
            }
            SideNote(tr("\(Format.size(model.disk?.free ?? 0)) böş"))
        }
        if model.binned > 0 { SideRule(); BinRow() }
    }
    private var again: some View {
        SignButton(sign: "arrow.clockwise", title: tr("Qayta tekşiriş"), id: "again", isOff: model.stage.isWork) { model.look() }.padding(.trailing, -6)
    }
}
/// One section, or one reason of it. The box ticks all of it, and the rest of a section's row opens its reasons.
private struct JunkRow: View {
    let id: String, title: String, parts: [QuickList.Part]
    var isOpen = false
    let tick: @MainActor () -> Void
    var fold: (@MainActor () -> Void)?
    @Environment(\.accessibilityReduceMotion) private var isCalm
    var body: some View {
        let state = QuickList.tick(parts), size = Format.size(parts.reduce(0) { $0 + $1.size })
        HStack(spacing: 0) {
            Button(action: tick) {
                PanelTick(state: state).padding(5).contentShape(Rectangle())
            }
            .buttonStyle(.plain).padding(.leading, -5).padding(.trailing, 5)
            .tickBox(fold == nil ? "\(title), \(size)" : title, isOn: state == .some ? nil : state == .on, press: tick)
            .place("tick-\(id)", corner: 7, run: tick)
            if let fold {
                Button(action: fold) {
                    HStack(spacing: 7) {
                        Text(title).font(.panelText).paint(.text)
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).paint(.soft).rotationEffect(.degrees(isOpen ? 90 : 0)).animation(isCalm ? nil : .easeOut(duration: 0.18), value: isOpen)
                        Spacer(minLength: 8)
                        Text(size).font(.panelStrong).paint(.text).fixedSize()
                    }
                    .frame(maxHeight: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("\(title), \(size)").accessibilityValue(isOpen ? tr("oçiq") : tr("yopiq")).place("fold-\(id)", corner: 7, run: fold)
            } else {
                Text(title).font(.panelText).paint(.soft).accessibilityHidden(true)
                Spacer(minLength: 8)
                Text(size).font(.panelText).paint(.soft).fixedSize().accessibilityHidden(true)
            }
        }
        .padding(.leading, fold == nil ? 28 : 0).line(fold == nil ? 30 : 36)
    }
}
private struct PanelTick: View {
    let state: QuickList.Tick
    var body: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous).fill(state == .off ? AnyShapeStyle(.clear) : AnyShapeStyle(Ink.button))
            .overlay { if state == .off { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Ink.soft, lineWidth: 1.5) } else { Image(systemName: state == .on ? "checkmark" : "minus").font(.system(size: 10, weight: .bold)).foregroundStyle(.white) } }
            .frame(width: 18, height: 18)
    }
}

// MARK: Afterwards

private struct Ended: View {
    let outcome: BarModel.Outcome
    @Environment(BarModel.self) private var model
    var body: some View {
        let o = outcome
        SideHead(BarText.title(o))
        if o.erased > 0 {
            Text(BarText.room(o)).font(.panelText).paint(.soft).lineSpacing(2).fixedSize(horizontal: false, vertical: true).frame(minHeight: 18).padding(.top, 2)
        }
        if o.failed > 0 {
            VStack(alignment: .leading, spacing: 0) {
                if !o.name.isEmpty { Text(tr("\(o.failed) tasi öçirilmadi: \(o.name)")).font(.panelStrong).paint(.lowText).truncationMode(.middle).line() }
                Text(o.why).font(.panelText).paint(o.name.isEmpty ? .lowText : .soft).lineSpacing(2).fixedSize(horizontal: false, vertical: true).frame(minHeight: 18)
            }
            .padding(.vertical, 8).accessibilityElement(children: .combine)
        }
        if model.binned > 0 { SideRule(); BinRow() } else if o.back > 0, o.erased > 0 {
            SideRule()
            Text(tr("\(o.back) ta fayl joyiga qaytarildi")).font(.panelText).paint(.soft).line(34)
        }
    }
}
/// What the panel has moved to the Trash, and the question before it goes for good, in the same place.
struct BinRow: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let isOff = model.stage.isWork
        if model.asksBin {
            VStack(alignment: .leading, spacing: 0) {
                Text(tr("\(Format.size(model.binned)) butunlay öçiriladi")).font(.panelStrong).paint(.text).line()
                Text(tr("Qayta tiklab bölmaydi")).font(.panelText).paint(.soft).line()
                HStack(spacing: 8) {
                    button(tr("Qoldiriş"), id: "keep", isQuiet: true) { model.asksBin = false }
                    button(tr("Butunlay öçiriş"), id: "erase") { model.eraseCleaned() }
                }
                .padding(.top, 10)
            }
            .padding(.vertical, 8)
        } else {
            HStack(spacing: 10) {
                Text(tr("Savat")).font(.panelText).paint(.text)
                Text(Format.size(model.binned)).font(.panelStrong).paint(.text)
                Spacer(minLength: 4)
                WordButton(title: tr("Qaytariş"), id: "back") { model.bringBackFiles() }.padding(.trailing, 4)
                WordButton(title: tr("Böşatiş"), id: "empty") { model.asksBin = true }
            }
            .line(34).disabled(isOff).opacity(isOff ? 0.4 : 1)
        }
    }
    private func button(_ title: String, id: String, isQuiet: Bool = false, _ run: @escaping @MainActor () -> Void) -> some View {
        Button(title, action: run).buttonStyle(PanelButton(isQuiet: isQuiet, isOnGround: true)).place(id, corner: 11, gap: 1, run: run)
    }
}

// MARK: Left to the window

/// What somebody has to look at first. It is chosen in the main window, in the list of its section.
private struct ByHandRows: View {
    let list: QuickList
    var body: some View {
        if !list.rest.isEmpty {
            SidePart(title: tr("Cubeamʼda tanlanadi"))
            ForEach(list.rest) { r in
                HStack(spacing: 10) {
                    PlaceSign(place: r.place)
                    Text(BarText.name(r)).font(.panelText).paint(.text).truncationMode(.middle)
                    Spacer(minLength: 4)
                    Text(Format.size(r.size)).font(.panelText).paint(.soft).fixedSize()
                    WordButton(title: tr("Oçiş"), id: "open-\(r.id)", about: BarText.name(r)) { BarControl.openMain(r.place.rawValue) }
                }
                .line(34)
            }
        }
    }
}
/// Said only under a list, where it explains why there may be more.
private struct AccessRow: View {
    var body: some View {
        SideRule()
        HStack(spacing: 10) {
            Sign(name: "key", box: 20, size: 13).paint(.soft)
            Text(tr("Töliq disk ruxsati yöq")).font(.panelText).paint(.text).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            WordButton(title: tr("Oçiş"), id: "access", about: tr("Töliq disk ruxsati yöq")) { BarControl.openMain("access") }
        }
        .line(34)
    }
}

extension BarText {
    /// What one press would do to what is ticked.
    static func plan(_ l: QuickList) -> String {
        let gone = Format.size(l.erased), kept = Format.size(l.trashed)
        // Where one line is not enough for both, the second one begins with its own number.
        return l.chosen == 0 ? tr("Öçiriladigan fayllarni tanlaş kerak") : l.erased > 0 && l.trashed > 0
            ? tr("\(gone) butunlay öçiriladi, \(kept) Savatga köçiriladi").components(separatedBy: ", ").map { $0.replacingOccurrences(of: " ", with: "\u{A0}") }.joined(separator: ", ")
            : l.erased > 0 ? tr("\(gone) butunlay öçiriladi") : tr("\(kept) Savatga köçiriladi")
    }
    static func title(_ o: BarModel.Outcome) -> String {
        if o.freed > 0 { return tr("\(Format.size(o.freed)) joy böşatildi") }
        if o.erased > 0 { return tr("\(Format.size(o.erased)) öçirildi") }
        if o.moved > 0 { return tr("\(Format.size(o.moved)) Savatga köçirildi") }
        return o.back > 0 ? tr("\(o.back) ta fayl joyiga qaytarildi") : tr("Fayllar öçirilmadi")
    }
    static func room(_ o: BarModel.Outcome) -> String {
        if !o.held.isEmpty { return o.held }
        guard o.freed > 0 else { return tr("Böş joy macOS hisobida hali özgarmadi") }
        let before = Format.size(o.before), after = Format.size(o.before + o.freed)
        return before == after ? tr("\(after) böş") : tr("Böş joy \(before) dan \(after) ga yetdi")
    }
    static func name(_ r: QuickList.Rest) -> String { r.place == .large ? r.place.section.title : r.reason?.title.text ?? r.name ?? r.place.section.title }
}
extension BarModel { typealias Outcome = CleanStage.Outcome }
