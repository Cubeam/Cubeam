import AppKit
import CubeamCore
import SwiftUI

/// The page of one block, beside the panel. As high as what it says, and never higher than the panel.
struct PanelSide: View {
    let page: BarModel.Page
    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }.scrollIndicators(.never)
        }
        .frame(width: PanelSize.side).frame(maxHeight: PanelSize.main.height, alignment: .top).fixedSize(horizontal: false, vertical: true)
        .modifier(PanelGround())
    }
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch page {
            case .processor: ProcessorPage()
            case .memory: MemoryPage()
            case .disk: DiskPage()
            case .battery: DevicesPage()
            case .network: NetPage()
            case .projects: ProjectsPage()
            case .settings: BarSettings()
            case .junk: JunkPage()
            }
        }
        .padding(.horizontal, 20).padding(.top, page == .network ? 14 : 16).padding(.bottom, 14)
        .frame(width: PanelSize.side, alignment: .leading)
    }
}

// MARK: Parts of a page

struct SideHead: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View { Text(title).font(.panelHead).tracking(0.1).paint(.text).lineLimit(1).minimumScaleFactor(0.7).frame(height: 28).accessibilityAddTraits(.isHeader) }
}
/// Quiet words under a heading or a figure.
struct SideNote: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line().padding(.top, 2) }
}
/// A line across the page with air around it.
struct SideRule: View { var body: some View { Rule().padding(.vertical, 8) } }
/// The line across the page that begins a part with a name.
struct SidePart: View {
    let title: String
    var value = ""
    var body: some View {
        VStack(spacing: 12) {
            Rule()
            HStack { Text(title).minimumScaleFactor(0.8); Spacer(minLength: 8); Text(value) }.font(.panelText).paint(.soft).line()
        }
        .padding(.top, 12).padding(.bottom, 4)
    }
}
/// Small boxes side by side, 10 below what stands above them.
struct SideBoxes<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View { HStack(spacing: 6) { content() }.padding(.top, 10).padding(.bottom, 4) }
}

/// An app at work, with the cross that closes it. Those of macOS and of projects have none.
struct BusyRow: View {
    let program: Program, value: String
    var number = 0.0, sub = "", height: CGFloat = 34
    @Environment(BarModel.self) private var model
    var body: some View {
        let now = model.running(program), name = BarText.name(program)
        PanelRow(id: "app-\(program.id.pid)", name: name, value: value, number: number, sub: sub, ask: RowAsk(title: tr("\(name) yopilsinmi?"), yes: tr("Yopiş")), height: height,
                 stop: tr("\(name)ʼni yopiş"), row: BarModel.row(program), run: now.map { p in { @MainActor in model.quit(p) } }) { ProgramIcon(program: program, size: 20) }
    }
}

// MARK: Processor

struct ProcessorPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        HStack(spacing: 8) {
            SideHead(tr("Protsessor"))
            Spacer(minLength: 0)
            PanelChoice(all: BarModel.Stretch.allCases, on: model.stretch, id: "stretch", title: { BarText.title($0) }) { model.stretch = $0 }
        }
        .frame(height: 30)
        HStack(spacing: 4) {
            Text(model.who).font(.panelText).paint(model.isWhoHot ? .lowText : .soft).minimumScaleFactor(0.8).line()
            if model.pin != nil { SignButton(sign: "xmark", title: tr("Hozirgi holatga qaytiş"), id: "now", box: 20, size: 10) { model.hold(nil) } }
        }
        .frame(height: 18).padding(.top, 2)
        PastLine().frame(width: 280, height: 124).padding(.top, 12)
        HStack { Text(model.stretch == .minutes ? tr("5 daqiqa oldin") : BarText.time(model.now.addingTimeInterval(-3600))); Spacer(); Text(tr("hozir")) }.font(.panelText).paint(.soft).line().padding(.top, 5).padding(.bottom, 7)
        if let past = model.past, model.pin != nil {
            ForEach(past.busiest { $0.isSystem ? 0 : $0.cpu }.prefix(5)) { p in BusyRow(program: p, value: BarText.percent(p.cpu / Measure.cores)) }
            own(past.programs.filter(\.isSystem).reduce(0) { $0 + $1.cpu } / Measure.cores * 100)
        } else {
            ForEach(model.ordered()) { p in let v = model.live.loads[p.id] ?? 0; BusyRow(program: p, value: "\(Int(v.rounded()))%", number: v) }
            own(model.vitals?.programs.filter(\.isSystem).reduce(0) { $0 + (model.live.loads[$1.id] ?? 0) } ?? 0)
        }
        SideRule()
        HStack(spacing: 0) {
            Text(tr("Yadrolar")).font(.panelText).paint(.text).frame(width: 148, alignment: .leading)
            CoreColumns(all: model.live.cores)
        }
        .frame(height: 34)
        if let at = model.vitals?.booted { PanelFact(name: tr("Işlaş vaqti"), value: BarText.span(-at.timeIntervalSinceNow)) }
        let fans = model.live.fans, isTurning = fans.contains { $0 > 0 }
        HStack(spacing: 6) {
            if let t = model.vitals?.sensors.chip {
                box("thermometer.medium", tr("Harorat"), said: BarText.degrees(t), isLow: model.isHot) { Text(BarText.degrees(t)) }.frame(maxWidth: fans.isEmpty ? .infinity : 84)
            }
            if !fans.isEmpty {
                box("fan", tr("Ventilyator"), said: isTurning ? fans.map(BarText.turns).joined(separator: ", ") + " " + tr("ayl/daq") : tr("Jim")) {
                    if isTurning {
                        HStack(spacing: 4) {
                            HStack(spacing: 0) { ForEach(Array(fans.enumerated()), id: \.offset) { i, f in if i > 0 { Text("·").fixedSize().padding(.horizontal, 3.5) }; Figure(BarText.turns(f), f) } }
                            Text(tr("ayl/daq")).font(.panelText).paint(.soft)
                        }
                    } else { Text(tr("Jim")) }
                }
            }
        }
        .padding(.top, 12).padding(.bottom, 4)
    }
    private func own(_ v: Double) -> some View {
        PanelRow(id: "macos", name: tr("macOS özi"), value: "\(Int(v.rounded()))%", number: v) { ProgramPlate(symbol: "gearshape", isSystem: true, size: 20) }
    }
    private func box(_ sign: String, _ name: String, said: String, isLow: Bool = false, @ViewBuilder _ value: () -> some View) -> some View {
        HStack(spacing: 7) { Sign(name: sign, box: 20, size: 14).paint(isLow ? .lowText : .soft); value().font(.panelStrong).paint(isLow ? .lowText : .text).lineLimit(1).minimumScaleFactor(0.8) }
            .frame(maxWidth: .infinity).frame(height: 34).background(Ink.cell, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).hint(name, isName: true).accessibilityLabel(name + ", " + said)
    }
}
/// Every core as a small column; the saving ones stand first and a little apart.
struct CoreColumns: View {
    let all: [Double]
    private static let saving: Int = {
        var n: Int32 = 0, size = MemoryLayout<Int32>.size
        return sysctlbyname("hw.perflevel1.logicalcpu", &n, &size, nil, 0) == 0 ? Int(n) : 0
    }()
    var body: some View {
        let count = max(1, all.count), apart = min(count, count == 10 ? 2 : Self.saving), step = min(12, 128 / Double(count)), width = step * 2 / 3
        HStack(spacing: step - width) {
            ForEach(Array(all.enumerated()), id: \.offset) { i, v in
                RoundedRectangle(cornerRadius: min(2.5, width * 0.3), style: .continuous).fill(Ink.track)
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.fill).frame(height: 20 * max(0, min(1, v))) }
                    .clipShape(RoundedRectangle(cornerRadius: min(2.5, width * 0.3), style: .continuous))
                    .frame(width: width, height: 20).padding(.trailing, i == apart - 1 ? 4 : 0)
            }
        }
        .animation(.panelBar, value: all).accessibilityHidden(true)
    }
}

/// Five minutes as a line that goes on, or an hour in columns joined to one. A press holds a moment.
struct PastLine: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let isHour = model.stretch == .hour, shown = model.pin ?? model.peek
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Ink.cell)
            if isHour { HourLine(strip: model.hour, mark: shown) } else {
                LoadLine(live: model.live, window: 300, top: 28, corner: 12, mark: shown.map { CACurrentMediaTime() + $0.at.timeIntervalSinceNow })
            }
        }
        .contentShape(Rectangle())
        .pointed { at in model.point(at.flatMap { second($0.x) }) }
        .gesture(SpatialTapGesture().onEnded { tap in tap.location.x > 274 ? model.hold(nil) : model.hold(second(tap.location.x, isMeant: true)) })
        .onChange(of: model.steps) { old, new in
            let each = isHour ? 25.0 : 5.0, from = model.pin ?? second(270)
            guard let from, model.cursor == BarModel.line else { return }
            model.hold(model.near(from.at.addingTimeInterval(Double(new - old) * each)))
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(tr("Protsessor")).accessibilityValue(model.who)
        .accessibilityAdjustableAction { model.move(by: $0 == .increment ? 1 : -1) }
        .place(BarModel.line, corner: 12) { model.hold(model.pin == nil ? second(140) : nil) }
    }
    /// A freeze close by is what was meant.
    private func second(_ x: CGFloat, isMeant: Bool = false) -> Second? {
        let long = model.stretch.rawValue, at = model.now.addingTimeInterval(-(280 - x) / 280 * long)
        if isMeant || model.stretch == .hour, let f = model.frozen.min(by: { abs($0.at.timeIntervalSince(at)) < abs($1.at.timeIntervalSince(at)) }), abs(f.at.timeIntervalSince(at)) < long / 36 { return f }
        return model.near(at)
    }
}
struct HourLine: View {
    let strip: Strip?, mark: Second?
    @Environment(BarModel.self) private var model
    @Environment(\.self) private var environment
    nonisolated static let top = 28.0
    var body: some View {
        let icons = icons
        ZStack(alignment: .topLeading) {
            Canvas { c, size in
                guard let strip else { return }
                let foot = size.height - 14, step = size.width / Double(strip.columns.count)
                func point(_ i: Int) -> CGPoint? { strip.columns[i].map { CGPoint(x: (Double(i) + 0.5) * step, y: foot - min(1, max(0, $0.load)) * (foot - Self.top)) } }
                // Where the Mac slept the line has a gap.
                for run in strip.runs({ strip.columns[$0] != nil }) {
                    var all = run.compactMap(point)
                    // The line reaches both edges, and columns are drawn in their middle.
                    if run.lowerBound == 0, let a = all.first { all.insert(CGPoint(x: 0, y: a.y), at: 0) }
                    if run.upperBound >= strip.columns.count - 1, let b = all.last { all.append(CGPoint(x: size.width, y: b.y)) }
                    guard let first = all.first, let last = all.last else { continue }
                    var line = Path()
                    line.move(to: first)
                    for (a, b) in zip(all, all.dropFirst()) { line.addCurve(to: b, control1: CGPoint(x: (a.x + b.x) / 2, y: a.y), control2: CGPoint(x: (a.x + b.x) / 2, y: b.y)) }
                    var under = line
                    under.addLine(to: CGPoint(x: last.x, y: size.height)); under.addLine(to: CGPoint(x: first.x, y: size.height)); under.closeSubpath()
                    c.fill(under, with: .color(Ink.area.resolve(in: environment)))
                    c.stroke(line, with: .color(Ink.fill.resolve(in: environment)), style: StrokeStyle(lineWidth: 1.75, lineJoin: .round))
                }
                for (i, s) in strip.columns.enumerated() where s?.isFrozen == true && (i == 0 || strip.columns[i - 1]?.isFrozen != true) {
                    c.fill(Path(roundedRect: CGRect(x: (Double(i) + 0.5) * step - 1, y: Self.top - 2, width: 2, height: foot - Self.top + 16), cornerRadius: 1), with: .color(Ink.low.resolve(in: environment)))
                }
                if let mark, let i = strip.place(of: mark) {
                    let x = (Double(i) + 0.5) * step, ink = GraphicsContext.Shading.color(Ink.text.resolve(in: environment))
                    c.fill(Path(CGRect(x: x - 0.5, y: 0, width: 1, height: size.height)), with: ink)
                    if let p = point(i) { c.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: ink) }
                }
            }
            ForEach(icons, id: \.x) { i in
                ProgramIcon(program: i.program, size: 18)
                    .overlay(alignment: .topTrailing) { if i.isFrozen { Circle().fill(Ink.low).frame(width: 8, height: 8).background { Circle().fill(Ink.cell).padding(-1.5) }.offset(x: 3, y: -3) } }
                    .offset(x: i.x - 9, y: i.y).allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    /// Freezes first, then the highest hills, none nearer than 24 points to another.
    private var icons: [(x: Double, y: Double, program: Program, isFrozen: Bool)] {
        guard let strip else { return [] }
        let step = 280 / Double(strip.columns.count), foot = 110.0
        var out: [(x: Double, y: Double, program: Program, isFrozen: Bool)] = []
        for i in strip.peaks.sorted(by: { a, b in (strip.columns[a]!.isFrozen ? 2 : strip.columns[a]!.load) > (strip.columns[b]!.isFrozen ? 2 : strip.columns[b]!.load) }) {
            guard let s = strip.columns[i], out.count < 9, let m = model.moment(of: s), let who = s.isFrozen ? m.culprit ?? m.busiest(by: { $0.cpu }).first : m.busiest(by: { $0.cpu }).first else { continue }
            let place = (Double(i) + 0.5) * step, x = s.isFrozen ? min(267, place) : place
            guard x > 14, x < 268, !out.contains(where: { abs($0.x - x) < 24 }) else { continue }
            out.append((x, s.isFrozen ? Self.top + 1 : max(2, foot - s.load * (foot - Self.top) - 25), who, s.isFrozen))
        }
        return out
    }
}

// MARK: Memory

struct MemoryPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let m = model.vitals?.memory
        SideHead(tr("Xotira"))
        SideNote(tr("Jami \(Int((Measure.room / 1_073_741_824).rounded())) \(BarText.gb)")).padding(.bottom, 8)
        ForEach(model.ordered()) { p in
            let v = model.live.sizes[p.id] ?? 0
            BusyRow(program: p, value: "\(BarText.tenths(v)) \(BarText.gb)", number: v, sub: model.story(p), height: 42)
        }
        SideRule()
        PanelFact(name: "Swap", value: "\(BarText.tenths(model.live.swap)) \(BarText.gb)", number: model.live.swap) {
            Text(model.isMemoryShort ? tr("Faol") : tr("Tinç")).font(model.isMemoryShort ? .panelStrong : .panelText).paint(model.isMemoryShort ? .lowText : .soft)
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isStaticText).hint(tr("Diskka köçirilgan xotira"))
        if let r = model.relieved, !r.apps.isEmpty {
            PanelFact(name: tr("Bekor ilovalar"), value: tr("Yopildi")) { WordButton(title: tr("Qayta oçiş"), id: "reopen") { model.bringBack() } }
        } else if model.spareMemory > 0.05 {
            PanelFact(name: tr("Bekor ilovalar"), value: "\(BarText.tenths(model.spareMemory)) \(BarText.gb)") {
                // The card of the memory has this button, unless it has been taken off the panel.
                if !model.shows(.memory), !model.isRelieving { WordButton(title: tr("Böşatiş"), id: "relieve-all") { model.relieve() } }
            }
            .hint(model.idleApps.map(BarText.name).joined(separator: ", "))
        }
        let servers = model.idleServers
        if !servers.isEmpty {
            let g = PanelLive.gigabytes(servers.reduce(0) { $0 + $1.memory })
            FactAsk(id: "idle-servers", name: tr("Bekor serverlar"), value: "\(BarText.tenths(g)) \(BarText.gb)", ask: RowAsk(title: tr("Serverlar töxtatilsinmi?"), yes: tr("Töxtatiş")), stop: tr("Serverlarni töxtatiş")) { model.stop(servers) }
        } else if let a = model.attempts["idle-servers"] { AttemptRow(row: "idle-servers", attempt: a, name: tr("Bekor serverlar")) { EmptyView() } }
        SideBoxes {
            FactBox(name: "macOS", value: Format.memory(m?.wired ?? 0))
            FactBox(name: tr("Siqilgan"), value: Format.memory(m?.compressed ?? 0))
            FactBox(name: tr("Zaxira"), value: Format.memory(m?.cached ?? 0))
        }
    }
}
/// A fact that can be ended, asked in its own place.
struct FactAsk: View {
    let id: String, name: String, value: String, ask: RowAsk, stop: String
    let run: @MainActor () -> Void
    @Environment(BarModel.self) private var model
    var body: some View {
        if let a = model.attempts[id] { AttemptRow(row: id, attempt: a, name: name) { EmptyView() } } else if model.asked == id { RowQuestion(ask: ask) { yes in model.asked = nil; if yes { run() } } } else {
            PanelFact(name: name, value: value) { SignButton(sign: "xmark", title: stop, id: id) { model.asked = id }.padding(.trailing, -4) }
        }
    }
}

// MARK: Disk

struct DiskPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let d = model.disk, parts = model.parts?.all ?? [], total = Double(max(1, d?.total ?? 1))
        HStack(spacing: 8) {
            SideHead(tr("Disk"))
            Spacer(minLength: 0)
            WordButton(title: tr("Disk orbitasi"), id: "map") { BarControl.openMain("map") }
        }
        if let o = model.stage.outcome, o.failed > 0 {
            Text(o.why).font(.panelText).paint(.lowText).lineLimit(2).fixedSize(horizontal: false, vertical: true).lineSpacing(2).frame(minHeight: 18).padding(.top, 2)
        } else { SideNote([d.map { Format.size($0.total) }, BarText.filling(model.forecast)].compactMap(\.self).joined(separator: ", ")) }
        HStack(spacing: 2) {
            ForEach(Array(parts.enumerated()), id: \.offset) { i, p in Rectangle().fill(ink(i, p.kind)).frame(width: max(1, 280 * Double(p.bytes) / total - 2)) }
            Spacer(minLength: 0)
        }
        .frame(width: 280, height: 14).background(Ink.track).clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous)).padding(.top, 14).padding(.bottom, 8).accessibilityHidden(true)
        ForEach(Array(parts.enumerated()), id: \.offset) { i, p in
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(ink(i, p.kind)).frame(width: 10, height: 10).padding(.leading, 5).padding(.trailing, 15)
                Text(BarText.name(p.kind)).font(.panelText).paint(.text).frame(width: 118, alignment: .leading)
                Text(Format.size(p.bytes)).font(.panelStrong).paint(.text)
                Spacer(minLength: 0)
                if p.kind == .junk, model.found > 0, !model.stage.isWork { WordButton(title: tr("Köriş"), id: "junk") { model.showFound() } }
            }
            .line(30).accessibilityElement(children: p.kind == .junk ? .contain : .combine)
        }
        if model.week.count > 1 || !model.growers.isEmpty {
            SidePart(title: tr("Şu hafta qöşildi"))
            if model.week.count > 1 { WeekLine().padding(.top, 2).padding(.bottom, 6) }
            ForEach(model.growers.prefix(3)) { g in PanelRow(id: "grower-\(g.id)", name: HistoryText.name(g.owner), value: g.net < 0 ? HistoryText.removed(-g.net) : HistoryText.added(g.net)) { OwnerSign(owner: g.owner) } }
        }
        SideRule()
        let disks = model.gadgets.filter { $0.kind == .disk }
        ForEach(disks + model.ejected.filter { e in !disks.contains { $0.id == e.id } }) { g in
            let a = model.attempts["disk-\(g.id)"], isBusy = a?.stage == .failed
            PanelFact(name: g.name, value: a?.title ?? g.space.map { tr("\(Format.size($0.free)) böş") } ?? "", isLow: isBusy) {
                if a?.stage == .done { Sign(name: "checkmark", box: 28, size: 13).paint(.mark).padding(.trailing, -4) } else {
                    SignButton(sign: "eject", title: a?.line ?? tr("\(g.name)ʼni çiqariş"), id: "eject-\(g.id)", isOff: model.leaving.contains(g.id)) { model.eject(g) }
                        .background { if isBusy { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.cell) } }.padding(.trailing, -4)
                }
            }
        }
        // What the panel itself has put there can come back or go for good right here.
        if model.binned > 0, !model.stage.isWork { BinRow() } else if let bin = model.trash {
            PanelFact(name: tr("Savat"), value: bin.isEmpty ? tr("Böş") : Format.size(bin.size)) {
                if !bin.isEmpty, !model.stage.isWork { WordButton(title: model.waiting > 0 ? tr("Böşatiş") : tr("Oçiş"), id: "bin") { model.waiting > 0 ? BarControl.openMain("trash") : BarControl.openTrash() } } }
        }
        SideBoxes {
            let w = model.live.written
            FactBox(name: tr("Yozilyapti"), value: "\(BarText.flow(w)) \(BarText.mbs)")
            if let h = model.slow?.drive {
                FactBox(name: tr("Jami yozilgan"), value: Format.size(h.written)).frame(width: 97.4)
                FactBox(name: tr("Salomatligi"), value: "\(max(0, 100 - h.worn))%", isLow: h.warns)
            }
        }
    }
    private func ink(_ i: Int, _ k: DiskParts.Kind) -> Ink { k == .junk ? .free : Ink.parts[min(3, i - (model.parts?.all.first?.kind == .junk ? 1 : 0))] }
}
/// The free space of the last days.
struct WeekLine: View {
    @Environment(BarModel.self) private var model
    @Environment(\.self) private var environment
    var body: some View {
        let days = model.week, today = DiskHistory.day(), all = days.map { (day: $0.day, free: $0.day == today ? model.disk?.free ?? $0.free : $0.free) }
        let low = all.map(\.free).min() ?? 0, high = max(low + 1, all.map(\.free).max() ?? 1), from = all.first?.day ?? today, long = Double(max(1, today - from))
        func place(_ i: Int) -> CGPoint { CGPoint(x: 4 + Double(all[i].day - from) / long * 272, y: 6 + Double(high - all[i].free) / Double(high - low) * 28) }
        let chosen = all.lastIndex { $0.day == model.day } ?? all.count - 1
        return VStack(spacing: 4) {
            Canvas { c, _ in
                guard all.count > 1 else { return }
                var line = Path()
                line.addLines(all.indices.map(place))
                c.stroke(line, with: .color(Ink.fill.resolve(in: environment)), style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
                let p = place(chosen)
                c.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(Ink.text.resolve(in: environment)))
            }
            .frame(width: 280, height: 40).contentShape(Rectangle())
            .pointed { at in model.day = at.flatMap { p in all.indices.min { abs(place($0).x - p.x) < abs(place($1).x - p.x) }.map { all[$0].day } } }
            HStack {
                let first = model.day.flatMap { d in d == today ? nil : all.first { $0.day == d } } ?? all.first
                if let first { Text(tr("\(BarText.weekday(first.day)), \(Format.size(first.free)) böş")) }
                Spacer(minLength: 8)
                if let last = all.last { Text(tr("Bugun, \(Format.size(last.free)) böş")) }
            }
            .font(.panelText).paint(.soft).minimumScaleFactor(0.8).line()
        }
        // One day at a time, as the pointer goes over them.
        .accessibilityElement(children: .ignore).accessibilityLabel(tr("Böş joy"))
        .accessibilityValue(all.isEmpty ? "" : all[chosen].day == today ? tr("Bugun, \(Format.size(all[chosen].free)) böş") : tr("\(BarText.weekday(all[chosen].day)), \(Format.size(all[chosen].free)) böş"))
        .accessibilityAdjustableAction { way in if !all.isEmpty { model.day = all[min(all.count - 1, max(0, chosen + (way == .increment ? 1 : -1)))].day } }
    }
}
/// Who a part of the disk belongs to.
struct OwnerSign: View {
    let owner: DiskOwner
    var body: some View {
        if case .program(let name) = owner {
            let known: [String: [String]] = ["Claude": Tool.claude.picture.ids, "VS Code": ["com.microsoft.VSCode"], "Xcode": Tool.xcode.picture.ids, "Docker": Tool.docker.picture.ids]
            AppPicture(source: PictureSource(bundles: ["/Applications/\(name).app", "/System/Applications/\(name).app", NSHomeDirectory() + "/Applications/\(name).app"], ids: known[name] ?? [], symbol: ""), size: 20) { sign("app.dashed") }
        } else { sign(BarText.symbol(owner)) }
    }
    private func sign(_ name: String) -> some View { Sign(name: name, box: 20, size: 14).paint(.soft) }
}

// MARK: Devices

struct DevicesPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        SideHead(tr("Qurilmalar")).padding(.bottom, 4)
        if let b = model.vitals?.battery {
            card {
                head(DeviceSigns.mac, "Mac", BarText.lasting(b), charge: b.charge, isLow: b.isUnderfed || (b.charge <= 20 && !b.isPluggedIn), isFed: b.isPluggedIn) { EmptyView() }
                ForEach(model.wakers.prefix(2)) { WakerRow(waker: $0) }
            }
        }
        ForEach(model.gear) { g in
            card {
                let parts = parts(g)
                head(DeviceSigns.of(g), g.kind == .headphones || g.kind == .phone || g.kind == .other ? g.name : BarText.short(g), BarText.state(g), charge: g.isConnected && parts.isEmpty ? g.charge : nil, isLow: g.isLow, isFed: g.isFed) {
                    if g.canJoin {
                        PanelSwitch(isOn: g.isConnected, isBusy: model.joining.contains(g.id), title: g.isConnected ? tr("\(g.name)ʼni uziş") : tr("\(g.name)ʼni ulaş"), id: "join-\(g.id)", name: g.name) { model.join(g) }
                    }
                }
                if !parts.isEmpty {
                    HStack(spacing: 18) {
                        ForEach(parts, id: \.name) { p in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 7) {
                                    HStack(spacing: 0) {
                                        Sign(name: p.sign, box: 22, size: 16).paint(.soft)
                                        if p.isFed { Bolt(box: 22).paint(.powerText).padding(.trailing, -3) }
                                    }
                                    Text("\(p.charge)%").font(.panelBold).paint(p.isLow ? .lowText : .text).fixedSize()
                                }
                                .frame(height: 26)
                                Gauge(share: Double(p.charge) / 100, isLow: p.isLow, isFed: p.isFed)
                            }
                            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
                            .hint("\(p.name) \(p.charge)%" + (p.isFed ? ", " + tr("tokda") : ""), isName: true)
                        }
                    }
                    .padding(.top, 6).padding(.bottom, 8)
                }
            }
        }
        let all = model.vitals?.programs.reduce(0) { $0 + $1.power } ?? 0
        // Whoever keeps the Mac awake has a row above already.
        let awake = Set(model.vitals?.battery == nil ? [] : model.wakers.prefix(2).map { model.program(of: $0)?.id.pid ?? $0.pid }), users = model.ordered(4).filter { model.attempts[BarModel.row($0)] == nil || !awake.contains($0.id.pid) }
        if all > 0.05, !users.isEmpty {
            SidePart(title: tr("Batareyani eng köp sarflayotgani"), value: model.vitals?.sensors.watts.map { "\(Int($0.rounded())) \(tr("W"))" } ?? "")
            ForEach(users) { p in
                let share = p.power / max(all, model.vitals?.sensors.watts ?? 0) * 100
                BusyRow(program: p, value: "\(Int(share.rounded()))%", number: share)
            }
        }
        if let c = model.slow?.health?.capacity {
            SideRule()
            PanelFact(name: tr("Batareya salomatligi"), value: "\(c)%", isLow: model.slow?.health?.needsService == true) {
                if let n = model.vitals?.battery?.cycles { Text(tr("\(n) sikl")).font(.panelText).paint(.soft) }
            }
        }
    }
    private struct Part { var name: String, sign: String, charge: Int, isFed: Bool; var isLow: Bool { charge <= 20 && !isFed } }
    private func parts(_ g: Gadget) -> [Part] {
        guard g.kind == .headphones, g.left != nil || g.right != nil || !g.isConnected && g.caseCharge != nil else { return [] }
        let s = DeviceSigns.airpods(g)
        return [(tr("Çap quloqçin"), s.left, g.left, Gadget.Part.left), (tr("Öng quloqçin"), s.right, g.right, .right), (tr("Quti"), s.box, g.caseCharge, .box)].compactMap { n, sign, c, part in c.map { Part(name: n, sign: sign, charge: $0, isFed: g.fed.contains(part)) } }
    }
    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }.padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.cell, in: RoundedRectangle(cornerRadius: PanelSize.block, style: .continuous)).padding(.top, 8)
    }
    private func head(_ sign: String, _ name: String, _ sub: String, charge: Int?, isLow: Bool, isFed: Bool, @ViewBuilder _ end: () -> some View) -> some View {
        HStack(spacing: 12) {
            DeviceSign(name: sign, box: 22, bolt: !isFed ? nil : isLow ? .lowText : .powerText).paint(.soft).offset(x: isFed ? -5 : 0).frame(width: 22, alignment: .leading)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.panelStrong).paint(.text).line()
                if !sub.isEmpty { Text(sub).font(.panelText).paint(isFed && !isLow ? .powerText : .soft).minimumScaleFactor(0.8).line() }
            }
            Spacer(minLength: 0)
            if let charge { Text("\(charge)%").font(.panelBold).paint(isLow ? .lowText : .text) }
            end()
        }
        .frame(minHeight: 36)
    }
}
/// Somebody who does not let the Mac sleep, inside the card of the Mac.
struct WakerRow: View {
    let waker: Waker
    @Environment(BarModel.self) private var model
    var body: some View {
        let p = model.program(of: waker), name = p.map(BarText.name) ?? waker.name, id = "waker-\(waker.pid)", now = p.flatMap(model.running)
        VStack(spacing: 4) {
            Rule()
            if let p, let a = model.attempts[BarModel.row(p)] {
                AttemptRow(row: BarModel.row(p), attempt: a, name: name, height: 36, air: 4) { ProgramIcon(program: p, size: 20) }.padding(.leading, 1)
            } else if model.asked == id, let now {
                RowQuestion(ask: RowAsk(title: tr("\(name) yopilsinmi?"), yes: tr("Yopiş")), height: 36) { yes in model.asked = nil; if yes { model.quit(now) } }
            } else {
                HStack(spacing: 12) {
                    Group {
                        if let p { ProgramIcon(program: p, size: 20) } else {
                            // It may have started after the last look at the programs.
                            let own = NSRunningApplication(processIdentifier: waker.pid)?.bundleURL.map { [$0.path] } ?? []
                            AppPicture(source: PictureSource(bundles: own, symbol: "moon.zzz"), size: 20) { Sign(name: "moon.zzz", box: 20, size: 14).paint(.soft) }
                        }
                    }
                    .padding(.horizontal, 1)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(name).font(.panelStrong).paint(.text).line()
                        Text(tr("Uyqu rejimini bloklamoqda")).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line()
                    }
                    Spacer(minLength: 0)
                    if now != nil { SignButton(sign: "xmark", title: tr("\(name)ʼni yopiş"), id: id) { model.asked = id }.padding(.trailing, -4) }
                }
                .frame(height: 36)
            }
        }
        .padding(.top, 5).padding(.bottom, -2)
    }
}

// MARK: Projects

struct ProjectsPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let all = model.projects, sessions = all.reduce(0) { $0 + $1.sessions }, servers = all.reduce(0) { $0 + $1.servers.count }
        let rows = Set(all.map { BarModel.row($0) }), background = model.background
        if background.isEmpty {
            SideHead(tr("Loyihalar"))
            SideNote([sessions > 0 ? tr("\(sessions) ta Claude") : nil, servers > 0 ? tr("\(servers) ta server") : nil].compactMap(\.self).joined(separator: ", ")).padding(.bottom, 8)
        } else {
            PanelChoice(all: [false, true], on: background.isShown, id: "projects", isWide: true) { $0 ? tr("Orqa fonda") : tr("Loyihalar") } choose: { background.show($0) }
                .padding(.top, -2).padding(.bottom, background.isShown ? 4 : 12)
        }
        if background.isShown, !background.isEmpty { BackgroundPage() } else { ForEach(all) { p in
            let id = "project-\(p.id)", value = "\(BarText.tenths(PanelLive.gigabytes(p.memory))) \(BarText.gb)"
            if let a = model.attempt(on: p, among: rows) { AttemptRow(row: a.row, attempt: a.what, name: p.name, height: 46) { EmptyView() } } else if model.asked == id {
                RowQuestion(ask: RowAsk(title: tr("\(p.name) töxtatilsinmi?"), line: p.hasDatabase ? tr("Unga ulangan saytlar işlamay qoladi") : tr("Kodga tegilmaydi"), yes: tr("Töxtatiş")), height: 46) { yes in model.asked = nil; if yes { model.stop(p) } }
            } else {
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.name).font(.panelText).paint(.text).truncationMode(.middle).line()
                        Text(BarText.line(p)).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line()
                    }
                    .frame(width: 142, alignment: .leading)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(value).font(.panelStrong).paint(.text).line()
                        if let s = p.only { Ports(server: s) }
                    }
                    Spacer(minLength: 0)
                    if !p.heads.isEmpty { SignButton(sign: "xmark", title: tr("\(p.name)ʼni töxtatiş"), id: id) { model.asked = id }.padding(.trailing, -4) }
                }
                .frame(height: 46)
            }
            if p.only == nil { ForEach(p.each) { PanelServerRow(server: $0) } }
        } }
    }
}
/// One server of a project that has more in it, with the cross that stops only this one.
struct PanelServerRow: View {
    let server: PanelServer
    @Environment(BarModel.self) private var model
    var body: some View {
        let id = BarModel.row(server), name = BarText.name(server.listener)
        Group {
            if let a = model.attempts[id] { AttemptRow(row: id, attempt: a, name: name, height: 38) { EmptyView() } } else if model.asked == id {
                RowQuestion(ask: RowAsk(title: tr("\(name) töxtatilsinmi?"), line: BarText.loss(server.listener), yes: tr("Töxtatiş")), height: 38) { yes in model.asked = nil; if yes { model.stop(server) } }
            } else {
                HStack(spacing: 6) {
                    Text(name).font(.panelText).paint(.text).truncationMode(.middle).line().frame(width: 128, alignment: .leading)
                    Ports(server: server)
                    Spacer(minLength: 0)
                    SignButton(sign: "xmark", title: tr("\(name)ʼni töxtatiş"), id: id) { model.asked = id }.padding(.trailing, -4)
                }
                .frame(height: 38)
            }
        }
        .padding(.leading, 14)
    }
}
/// Where a server stands. A press opens it in the browser; a database has nothing to show there.
struct Ports: View {
    let server: PanelServer
    var body: some View {
        HStack(spacing: 8) {
            ForEach(server.ports.prefix(2), id: \.self) { port in
                if server.listener.tool == .database { Text(verbatim: ":\(port)").font(.panelText).paint(.soft).line() } else {
                    WordButton(title: ":\(port)", id: "port-\(port)") { BarControl.open(port: port) }.hint("localhost:\(port)")
                }
            }
        }
    }
}
