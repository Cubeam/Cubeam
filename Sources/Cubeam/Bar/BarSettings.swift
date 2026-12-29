import CubeamCore
import SwiftUI

/// The cards of the panel, what stands beside the icon, how long the Mac stays awake, and whether the panel comes up with the Mac.
struct BarSettings: View {
    @Environment(BarModel.self) private var model

    var body: some View {
        SideHead(tr("Sozlamalar"))
        Text(tr("Kartalar")).font(.panelStrong).paint(.text).line().padding(.top, 14).padding(.bottom, 10).accessibilityAddTraits(.isHeader)
        CardChoice()
        Rule().padding(.top, 12).padding(.bottom, 16)
        Text(tr("Belgi yonidagi son")).font(.panelStrong).paint(.text).line().padding(.bottom, 10).accessibilityAddTraits(.isHeader)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
            ForEach(BarModel.Beside.allCases, id: \.self) { b in
                BesideBox(beside: b, isOn: model.beside == b) { model.beside = b; BarControl.tellChanged() }
            }
        }
        Rule().padding(.top, 12).padding(.bottom, 16)
        // The person decided how long, and the Mac goes to sleep by itself again after that.
        HStack(spacing: 6) {
            Text(tr("Uyqu rejimini öçiriş")).font(.panelStrong).paint(.text).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if let until = model.awakeUntil, until != .distantFuture { Text(tr("\(BarText.time(until)) gaça")).font(.panelText).paint(.soft).fixedSize() }
        }
        .line()
        PanelChoice(all: BarModel.Awake.allCases, on: model.awakeChoice, id: "awake", isWide: true, title: BarText.title) { model.stayAwake($0) }.padding(.top, 8)
        Rule().padding(.top, 12).padding(.bottom, 16)
        HStack(spacing: 6) {
            Text(tr("Mac yonganda işga tuşiriş")).font(.panelStrong).paint(.text).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            PanelSwitch(isOn: model.startsAtLogin, isBusy: false, title: tr("Mac yonganda işga tuşiriş"), id: "login", off: Ink.parts[3]) { model.setLogin(!model.startsAtLogin) }
        }
        .frame(height: 18)
        if let a = model.attempts["login"] {
            VStack(alignment: .leading, spacing: 0) {
                Text(a.title).font(.panelStrong).paint(.lowText).line()
                Balanced(isLeading: true) { Text(a.line).font(.panelText).paint(.soft).lineSpacing(2) }
            }
            .padding(.top, 16).accessibilityElement(children: .combine)
        } else {
            // Together they would be higher than the panel, and what went wrong comes first.
            Rule().padding(.vertical, 16)
            VStack(alignment: .leading, spacing: 2) {
                WordButton(title: tr("Menyu qatoridan olib taşlaş"), id: "remove") { BarControl.remove() }.frame(height: 18)
                Text(tr("Cubeam sozlamalarida qayta yoqiladi")).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line()
            }
        }
    }
}
/// A tile for each card, two side by side. It shows what stands on the panel now, which changes beside it at the same moment.
private struct CardChoice: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        // Of an odd number the first has a row of its own, as on the panel.
        let all = model.choice, odd = all.count % 2
        VStack(spacing: 6) {
            if odd == 1 { CardTile(card: all[0]) }
            ForEach(Array(stride(from: odd, to: all.count, by: 2)), id: \.self) { i in
                HStack(spacing: 6) { CardTile(card: all[i]); CardTile(card: all[i + 1]) }
            }
        }
    }
}
private struct CardTile: View {
    let card: PanelPlan.Card
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        let isOn = model.shows(card), isLocked = card == .disk
        Button { model.turn(card) } label: {
            // "Температура" and its tick have to fit into half of the page, in letters as large as those of the other names.
            HStack(spacing: 5) {
                Sign(name: BarText.symbol(card), box: 18).paint(.soft)
                Text(BarText.name(card)).font(.panelSmall).paint(isOn ? .text : .soft).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
                if isLocked { Sign(name: "lock", box: 11, size: 11).paint(.soft) } else if isOn { Sign(name: "checkmark", box: 11, size: 11.5, weight: .semibold).paint(.mark) }
            }
            .lineLimit(1).padding(.leading, 9).padding(.trailing, 9.5).frame(maxWidth: .infinity).frame(height: 34)
            .background(isOn ? Ink.chosen : hovering ? .over : .cell, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).allowsHitTesting(!isLocked).pointed($hovering).place("card-\(card.rawValue)", corner: 11, gap: 1, run: isLocked ? nil : { model.turn(card) })
        .accessibilityElement(children: .ignore).accessibilityLabel(BarText.name(card)).accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}
/// As in the menu bar, with the figure of this moment.
private struct BesideBox: View {
    let beside: BarModel.Beside, isOn: Bool
    let run: @MainActor () -> Void
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 1) {
                Text(BarText.short(beside)).font(.panelSmall).paint(.soft).minimumScaleFactor(0.8).line(15)
                HStack(spacing: 7) {
                    Image(nsImage: BarGlyph.image()).resizable().frame(width: 16, height: 16)
                    value.font(.panelStrong)
                }
                .paint(.text).frame(height: 18)
            }
            .padding(EdgeInsets(top: 7, leading: 10, bottom: 7, trailing: 6)).frame(maxWidth: .infinity, alignment: .leading).frame(height: 48)
            .background(isOn ? Ink.chosen : hovering ? .over : .cell, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).pointed($hovering).place("beside-\(beside.rawValue)", corner: 11, gap: 1, run: run)
        .accessibilityElement(children: .ignore).accessibilityLabel(BarText.title(beside)).accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
    @ViewBuilder private var value: some View {
        switch beside {
        case .space: if let free = model.disk?.free { Text(Format.size(free)) }
        case .load: Figure("\(max(1, Int(model.live.load.rounded())))%", model.live.load)
        case .heat: if let t = model.vitals?.sensors.chip { Figure(BarText.degrees(t), t) }
        case .none: EmptyView()
        }
    }
}
