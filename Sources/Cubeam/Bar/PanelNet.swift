import AppKit
import CubeamCore
import SwiftUI

/// What the page of the internet shows: now, the days of a month or the months of a year, and what is chosen among them.
struct NetCalendar: Equatable {
    enum View: Hashable, CaseIterable { case now, days, months }
    /// The present, or one network by itself in the days and months.
    var view = View.now, network: KnownNetwork.ID?
    /// Months counted from the year 0, and the year.
    var month = Self.month(of: .now), year = Self.month(of: .now) / 12
    var days: ClosedRange<Int>?, chosen: Int?, kind: LinkKind?
    var isNaming = false
    /// Where the finger went down.
    var from: Int?

    /// One step back; false when there is none.
    mutating func back() -> Bool {
        if isNaming { isNaming = false } else if days != nil || chosen != nil { days = nil; chosen = nil } else if network != nil { network = nil } else if kind != nil { kind = nil } else if view != .now { view = .now } else { return false }
        return true
    }
    mutating func show(_ v: View) {
        // The days open at the month that was chosen among the months, and the months at the year of the days.
        if v == .days, view == .months { month = chosen ?? (year == Self.month(of: .now) / 12 ? Self.month(of: .now) : year * 12 + 11) }
        if v == .months { year = month / 12 }
        if v == .now || v == view { network = nil }
        view = v; days = nil; chosen = nil; isNaming = false; from = nil
    }
    mutating func turn(_ n: Int) {
        days = nil; chosen = nil
        if view == .months { year += n } else { month += n }
    }
    static func month(of d: Date) -> Int { let c = Calendar.current.dateComponents([.year, .month], from: d); return (c.year ?? 0) * 12 + (c.month ?? 1) - 1 }
    static func date(ofMonth m: Int) -> Date { Calendar.current.date(from: DateComponents(year: m / 12, month: m % 12 + 1, day: 1)) ?? .now }
    /// All days of the month, or of the year.
    static func days(ofMonth m: Int) -> ClosedRange<Int> { NetworkBook.days(of: .month, around: date(ofMonth: m)) }
    /// Everything that is looked at now.
    var span: ClosedRange<Int> {
        if view == .months { return chosen.map(Self.days(ofMonth:)) ?? Self.days(ofMonth: year * 12).lowerBound...Self.days(ofMonth: year * 12 + 11).upperBound }
        return days ?? Self.days(ofMonth: month)
    }
}

struct NetPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        PanelChoice(all: NetCalendar.View.allCases, on: model.calendar.view, id: "view", isWide: true, title: { switch $0 { case .now: tr("Hozir"); case .days: tr("Kunlar"); case .months: tr("Oylar") } }) { model.calendar.show($0) }
            .padding(.bottom, 14)
        if model.calendar.view == .now { NetNow() } else { NetPast() }
    }
}

/// Names one presses instead of typing.
struct NameChips: View {
    let network: KnownNetwork.ID
    @Environment(BarModel.self) private var model
    var body: some View {
        HStack(spacing: 6) {
            ForEach([tr("Uy"), tr("Işxona"), tr("Kafe"), tr("Boşqa joy")], id: \.self) { n in
                Chip(title: n, id: "chip-\(n)") { model.rename(network, to: n); model.calendar.isNaming = false }
            }
        }
        .padding(.top, 10).padding(.bottom, 4)
    }
}
struct Chip: View {
    let title: String, id: String, run: @MainActor () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: run) {
            Text(title).font(.panelStrong).paint(.mark).lineLimit(1).fixedSize().padding(.horizontal, 11).frame(height: 28)
                .background(scheme == .light && !hovering ? Ink.cell : hovering ? .tintOver : .tint, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).pointed($hovering).place(id, corner: 11, gap: 1, run: run)
    }
}
/// How much a phone may give in a month. Nothing until it is set.
struct CapRow: View {
    let network: KnownNetwork.ID
    @Environment(BarModel.self) private var model
    var body: some View {
        let cap = model.cap(of: network)
        HStack(spacing: 6) {
            Text(tr("Oylik çegara")).font(.panelText).paint(.text).frame(width: 142, alignment: .leading)
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                SignButton(sign: "minus", title: tr("Kamaytiriş"), id: "cap-less", isOff: cap == 0) { model.setCap(cap - 5, of: network) }
                Text(cap == 0 ? BarText.no : "\(cap) \(BarText.gb)").font(.panelStrong).paint(.text).frame(minWidth: 44)
                SignButton(sign: "plus", title: tr("Köpaytiriş"), id: "cap-more", isOff: cap >= 100) { model.setCap(cap + 5, of: network) }.padding(.trailing, -4)
            }
        }
        .frame(height: 34)
    }
}

// MARK: Now

struct NetNow: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let now = model.book.now, id = now?.network.id, kind = model.linkKind, live = model.live, n = model.vitals?.network
        HStack(spacing: 8) {
            NetSign(kind: kind, signal: n?.signal, box: 22).paint(.soft)
            Text(model.linkName).font(.panelHead).tracking(0.1).paint(.text).lineLimit(1).truncationMode(.tail)
            if id != nil, now?.network.device == nil { SignButton(sign: "pencil", title: tr("Nomini özgartiriş"), id: "name", size: 13) { model.calendar.isNaming.toggle() }.padding(.leading, -4) }
        }
        .frame(height: 28)
        SideNote(model.outage != nil ? BarText.since(cut: model.outageSince) : now.map { BarText.since($0.began) } ?? (n?.link == NetworkState.Link.none ? tr("Ulanmagan") : ""))
        if let o = model.outage {
            VStack(alignment: .leading, spacing: 0) { ForEach(Hop.all(o, kind)) { HopRow(hop: $0) } }.padding(.top, 8)
            // The card of the internet has this button, unless it has been taken off the panel.
            if o == .link, kind == .wifi, !model.shows(.net) {
                if model.isJoining { Text(tr("Ulanmoqda")).font(.panelText).paint(.soft).line(32).padding(.vertical, 6) } else {
                    Button(tr("Qayta ulaş")) { model.rejoinNow() }.buttonStyle(PanelButton(isQuiet: true, isOnGround: true)).place("rejoin", corner: 11, gap: 1) { model.rejoinNow() }.padding(.vertical, 6)
                }
            }
            if let a = model.attempts["wifi"] { Balanced(isLeading: true) { Text(a.line).font(.panelText).paint(.soft).lineSpacing(2) }.padding(.top, 4).padding(.bottom, 6) }
            SideRule()
        }
        if let id, model.calendar.isNaming || now?.network.isNew == true { NameChips(network: id) }
        if let now {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HStack(spacing: 0) { Figure(BarText.sum(live.spent), live.spent); Text(" " + BarText.gb) }.font(.panelFigure(28, .regular)).tracking(-0.2).paint(.text)
                Text(tr("sarflandi")).font(.panelText).paint(.soft)
            }
            .lineLimit(1).frame(height: 36).padding(.top, 8)
            let users = model.netUsers
            if !users.isEmpty {
                VStack(alignment: .leading, spacing: 0) { ForEach(users, id: \.user) { UserRow(user: $0.user, bytes: $0.bytes, canStop: true) } }.padding(.top, 6)
            }
            SideRule()
            PanelFact(name: tr("Bugun"), value: "\(BarText.sum(live.today)) \(BarText.gb)", number: live.today)
            PanelFact(name: tr("Şu oy"), value: BarText.traffic(model.book.use(of: now.network.id, in: NetworkBook.days(of: .month)).bytes))
            if kind == .iPhone || kind == .hotspot { CapRow(network: now.network.id) }
        }
        let isKnown = if case .known = model.speed { true } else { false }
        // Cut off, there may be nothing more to say.
        if model.outage == nil || isKnown || n?.hasTunnel == true || n?.address != nil || n?.router != nil { SideRule() }
        if model.outage == nil, let s = n?.signal, kind == .wifi || kind == .iPhone, n?.link == .wifi {
            let isWeak = s < 0.4
            VStack(alignment: .leading, spacing: 0) {
                PanelFact(name: tr("Internet sifati"), value: isWeak ? tr("Örtaça") : tr("Yaxşi"), height: isWeak ? 20 : 34)
                if isWeak { Text(tr("Signal kuçsiz")).font(.panelText).paint(.soft).line().padding(.leading, 148) }
            }
            .padding(.vertical, isWeak ? 7 : 0)
        }
        if case .known(let s) = model.speed { PanelFact(name: tr("Tezligi"), value: BarText.speeds(s)) }
        if model.speed == .failed, model.outage == nil { AttemptRow(row: "speed", attempt: .init(stage: .failed, title: tr("Tezlik ölçanmadi"), line: tr("Internet ulanişini tekşiriş kerak")), name: "") { EmptyView() } }
        if n?.hasTunnel == true { PanelFact(name: "VPN", value: tr("Yoqilgan")) }
        AddressBoxes()
    }
}
/// The Mac's own link, the router, and what lies beyond: who answers and who does not.
struct Hop: Identifiable {
    var id: String { name }
    let name: String, sign: String, value: String, isDead: Bool, isUnknown: Bool
    @MainActor static func all(_ o: Outage, _ k: LinkKind) -> [Hop] {
        let isPhone = k == .iPhone || k == .hotspot, at = switch o { case .link: 0; case .router: 1; case .provider: 2; case .unknown: 3 }
        let steps = [(BarText.name(k), k == .cable ? "cable.connector" : isPhone ? "iphone" : "wifi", tr("Uzilgan")),
                     (isPhone ? tr("Modem rejimi") : tr("Router"), isPhone ? "personalhotspot" : "wifi.router", tr("Javob bermayapti")),
                     (isPhone ? tr("Mobil aloqa") : tr("Provayder"), "globe", tr("Javob bermayapti"))]
        return steps.enumerated().map { i, s in Hop(name: s.0, sign: s.1, value: at == 3 ? BarText.none : i < at ? tr("Işlayapti") : i == at ? s.2 : "", isDead: i == at, isUnknown: i > at || at == 3) }
    }
}
struct HopRow: View {
    let hop: Hop
    var body: some View {
        HStack(spacing: 0) {
            Sign(name: hop.sign, box: 20, size: 14).paint(hop.isDead ? .lowText : .soft).opacity(hop.isUnknown ? 0.4 : 1).padding(.trailing, 10)
            Text(hop.name).font(.panelText).paint(.text).frame(width: 118, alignment: .leading)
            Text(hop.value).font(.panelStrong).paint(hop.isDead ? .lowText : hop.isUnknown ? .soft : .text)
            Spacer(minLength: 0)
        }
        .line(34)
    }
}
struct UserRow: View {
    let user: NetworkBook.User, bytes: Int64
    var canStop = false
    @Environment(BarModel.self) private var model
    var body: some View {
        let p = canStop && !user.isSystem ? model.vitals?.programs.first { $0.name == user.name && $0.bundle == user.bundle }.flatMap(model.running) : nil
        let name = p.map(BarText.name) ?? BarText.name(user), id = "user-\(user.name)"
        PanelRow(id: id, name: name, value: BarText.traffic(bytes), number: Double(bytes), ask: RowAsk(title: tr("\(name) yopilsinmi?"), yes: tr("Yopiş")), stop: tr("\(name)ʼni yopiş"), row: p.map(BarModel.row), run: p.map { p in { @MainActor in model.quit(p) } }) {
            UserIcon(user: user, size: 20)
        }
    }
}
struct UserIcon: View {
    let user: NetworkBook.User, size: CGFloat
    var body: some View { AppPicture(source: user.picture, size: size) { ProgramPlate(symbol: user.picture.symbol, isSystem: user.isSystem, size: size) } }
}
/// Addresses, each copied with one press.
struct AddressBoxes: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let n = model.vitals?.network, isCut = model.outage != nil
        let outside: String? = switch model.outside { case .known(let a): a; case .asking: "…"; default: nil }
        let all = [(tr("Lokal IP"), n?.address), (tr("Taşqi IP"), isCut ? nil : outside), (tr("Router"), n?.router), ("DNS", isCut ? nil : n?.names.first)].compactMap { t, v in v.map { (name: t, value: $0) } }
        if !all.isEmpty, n?.link != NetworkState.Link.none {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
                ForEach(all, id: \.name) { AddressBox(name: $0.name, value: $0.value) }
            }
            .padding(.top, 10).padding(.bottom, 4)
        }
    }
}
struct AddressBox: View {
    let name: String, value: String
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        let isDone = model.copied == value, canCopy = value != "…"
        Button { if canCopy { model.copy(value) } } label: {
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.panelSmall).paint(.soft).line(17)
                    Text(value).font(.panelStrong).paint(.text).minimumScaleFactor(0.6).line(19)
                }
                Spacer(minLength: 0)
                Image(systemName: isDone ? "checkmark" : "document.on.document").font(.system(size: 11)).paint(isDone ? .mark : .soft).contentTransition(.symbolEffect(.replace)).frame(width: 18, height: 18).accessibilityHidden(true)
            }
            .padding(.leading, 10).padding(.trailing, 8).frame(height: 48)
            .background(hovering ? Ink.over : .cell, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).pointed($hovering).hint(isDone ? tr("Nusxa olindi") : tr("\(name), nusxa oliş")).place("copy-\(name)", corner: 11, gap: 1) { if canCopy { model.copy(value) } }
        .onChange(of: isDone) { if isDone { Spoken.say(tr("Nusxa olindi")) } }
    }
}

// MARK: Days and months

struct NetPast: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let c = model.calendar, book = model.book, span = c.span, one = c.network.flatMap { id in book.networks.first { $0.id == id } }
        let shares = book.shares(in: span), mine = c.network.map { id in shares.filter { $0.network.id == id } } ?? shares.filter { s in c.kind.map { LinkKind(s.network.kind).group == $0 } ?? true }
        let sum = mine.reduce(into: NetworkBook.Use()) { $0.down += $1.use.down; $0.up += $1.use.up; $0.seconds += $1.use.seconds }
        if let one {
            HStack(spacing: 4) {
                SignButton(sign: "chevron.left", title: tr("Orqaga"), id: "all") { model.calendar.network = nil; model.calendar.isNaming = false }
                Text(model.networkName(one)).font(.panelBold).paint(.text).lineLimit(1)
                if one.device == nil { SignButton(sign: "pencil", title: tr("Nomini özgartiriş"), id: "name") { model.calendar.isNaming.toggle() } }
            }
            .frame(height: 28).padding(.leading, -8).padding(.top, -4).padding(.bottom, 6)
            if c.isNaming { NameChips(network: one.id).padding(.bottom, 6) }
        }
        HStack(spacing: 8) {
            SideHead(c.view == .months ? tr("\(String(c.year))-yil") : BarText.month(c.month))
            Spacer(minLength: 0)
            let first = book.began.map(BarText.month(ofDay:)) ?? NetCalendar.month(of: .now), last = NetCalendar.month(of: .now)
            HStack(spacing: 2) {
                SignButton(sign: "chevron.left", title: tr("Oldingi"), id: "before", isOff: c.view == .months ? c.year <= first / 12 : c.month <= first) { model.calendar.turn(-1) }
                SignButton(sign: "chevron.right", title: tr("Keyingi"), id: "after", isOff: c.view == .months ? c.year >= last / 12 : c.month >= last) { model.calendar.turn(1) }
            }
            .padding(.trailing, -4)
        }
        .frame(height: 28)
        Text(BarText.traffic(sum.bytes)).font(.panelFigure(28, .regular)).tracking(-0.2).paint(.text).lineLimit(1).frame(height: 36).padding(.top, 8)
        HStack(spacing: 4) {
            Text([BarText.chosen(c, began: book.began), BarText.hours(sum.seconds)].compactMap(\.self).joined(separator: ", ")).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line()
            if c.days != nil || c.chosen != nil { SignButton(sign: "xmark", title: tr("Tanlovni bekor qiliş"), id: "unpick", box: 20, size: 10) { model.calendar.days = nil; model.calendar.chosen = nil } }
        }
        .frame(height: 18).padding(.top, 2)
        if c.view == .days { DayGrid(uses: uses(shares: mine, all: c.network == nil && c.kind == nil)) } else { MonthGrid(uses: uses(shares: mine, all: c.network == nil && c.kind == nil)) }
        if let one {
            let users = book.users(of: one.id, in: span).filter { $0.bytes > 1_000_000 }.prefix(5)
            if !users.isEmpty {
                SidePart(title: tr("Eng köp işlatgani"))
                ForEach(users, id: \.user) { UserRow(user: $0.user, bytes: $0.bytes) }
            }
            if one.kind == .iPhone || one.kind == .hotspot { SideRule(); CapRow(network: one.id) }
        } else {
            KindBoxes(shares: shares).padding(.bottom, 6)
            ForEach(mine.filter { $0.use.bytes > 100_000 }, id: \.network.id) { ShareRow(network: $0.network, use: $0.use) }
        }
    }
    /// Bytes by day over everything the calendar shows, not only what is chosen in it.
    private func uses(shares: [(network: KnownNetwork, use: NetworkBook.Use)], all: Bool) -> [Int: Int64] {
        let c = model.calendar, whole = c.view == .months ? NetCalendar.days(ofMonth: c.year * 12).lowerBound...NetCalendar.days(ofMonth: c.year * 12 + 11).upperBound : NetCalendar.days(ofMonth: c.month)
        let ids: [KnownNetwork.ID?] = all ? [nil] : c.network.map { [$0] } ?? model.book.networks.filter { LinkKind($0.kind).group == c.kind }.map(\.id)
        var out: [Int: Int64] = [:]
        for id in ids { for d in model.book.daily(of: id, in: whole) { out[d.day, default: 0] += d.use.bytes } }
        return out
    }
}
/// Four shades from little to much. With few days they follow the largest one, or two days would be as far apart as they can be.
private func shade(_ v: Int64, among all: [Int64]) -> Ink {
    let some = all.filter { $0 > 0 }.sorted()
    guard v > 0, let most = some.last else { return .cell }
    if some.count < 4 { return Ink.heat[min(3, max(0, Int((Double(v) / Double(most) * 4).rounded(.up)) - 1))] }
    return Ink.heat[min(3, (some.firstIndex { $0 >= v } ?? 0) * 4 / some.count)]
}
struct DayGrid: View {
    let uses: [Int: Int64]
    @Environment(BarModel.self) private var model
    @State private var over: Int?
    var body: some View {
        let c = model.calendar, days = NetCalendar.days(ofMonth: c.month), today = DiskHistory.day(), began = model.book.began ?? today, all = Array(uses.values)
        let calendar = Calendar.current, first = NetCalendar.date(ofMonth: c.month), lead = (calendar.component(.weekday, from: first) + 5) % 7
        let step = 280.0 / 7 + 4.0 / 7, width = step - 4
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) { ForEach(Array(BarText.weekdays.enumerated()), id: \.offset) { Text($1).font(.panelSmall).paint(.soft).frame(width: width) } }.frame(height: 18).accessibilityHidden(true)
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(Array(days), id: \.self) { d in
                    let i = d - days.lowerBound + lead, isOff = d > today || d < began, isChosen = c.days.map { $0.contains(d) }
                    let choose = { @MainActor in model.calendar.days = model.calendar.days == d...d ? nil : d...d }
                    Text("\(d - days.lowerBound + 1)").font(.panelStrong).paint(isOff ? .soft : .text)
                        .frame(width: width, height: 30)
                        .background { if !isOff { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(shade(uses[d] ?? 0, among: all)) } }
                        .overlay { if isChosen == true, c.days?.count == 1 { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Ink.text, lineWidth: 2) } else if over == d, !isOff { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Ink.soft, lineWidth: 1.5) } }
                        .overlay(alignment: .bottom) { if d == today { Circle().fill(Ink.text).frame(width: 4, height: 4).padding(.bottom, 3) } }
                        .opacity(isOff ? 0.45 : isChosen == false ? 0.42 : 1)
                        .accessibilityLabel("\(BarText.date(d)): \(BarText.traffic(uses[d] ?? 0))").accessibilityHidden(true, isEnabled: isOff)
                        .accessibilityAddTraits(isChosen == true ? [.isButton, .isSelected] : .isButton).accessibilityAction { choose() }
                        .place("day-\(d)", corner: 10, gap: 2, run: isOff ? nil : choose)
                        .offset(x: Double(i % 7) * step, y: Double(i / 7) * 34)
                }
            }
            .frame(width: 280, height: Double((days.count + lead + 6) / 7) * 34 - 4)
            .contentShape(Rectangle())
            .pointed { at in
                let d = at.flatMap { day($0, days, lead, step) }.flatMap { $0 > today || $0 < began ? nil : $0 }
                if over != d { over = d; model.hint = d.map { d in Hint(text: "\(BarText.date(d)): \(BarText.traffic(uses[d] ?? 0))", place: place(d, days, lead, step)) } }
            }
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                guard let d = day(g.location, days, lead, step), d <= today, d >= began else { return }
                if let from = model.calendar.from { if from != d || model.calendar.days?.count ?? 0 > 1 { model.calendar.days = min(from, d)...max(from, d) } } else {
                    let wasAlone = model.calendar.days == d...d
                    model.calendar.from = d
                    model.calendar.days = wasAlone ? nil : d...d
                }
            }.onEnded { _ in model.calendar.from = nil })
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("panel")) } action: { frame = $0 }
            .onDisappear { if over != nil { model.hint = nil } }
        }
        .padding(.vertical, 12)
    }
    @State private var frame = CGRect.zero
    private func day(_ p: CGPoint, _ days: ClosedRange<Int>, _ lead: Int, _ step: Double) -> Int? {
        guard p.x >= 0, p.y >= 0, p.x < 280 else { return nil }
        let d = days.lowerBound + Int(p.y / 34) * 7 + Int(p.x / step) - lead
        return days.contains(d) ? d : nil
    }
    private func place(_ d: Int, _ days: ClosedRange<Int>, _ lead: Int, _ step: Double) -> CGRect {
        let i = d - days.lowerBound + lead
        return CGRect(x: frame.minX + Double(i % 7) * step, y: frame.minY + Double(i / 7) * 34, width: step - 4, height: 30)
    }
}
struct MonthGrid: View {
    let uses: [Int: Int64]
    @Environment(BarModel.self) private var model
    var body: some View {
        let c = model.calendar, now = NetCalendar.month(of: .now), first = model.book.began.map(BarText.month(ofDay:)) ?? now
        let sums = (0..<12).map { m in let days = NetCalendar.days(ofMonth: c.year * 12 + m); return uses.reduce(Int64(0)) { days.contains($1.key) ? $0 + $1.value : $0 } }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
            ForEach(0..<12, id: \.self) { i in
                let m = c.year * 12 + i, isOff = m < first || m > now
                MonthCell(name: BarText.monthName(i + 1), value: isOff ? "" : BarText.traffic(sums[i]), ink: isOff ? nil : shade(sums[i], among: sums), isChosen: c.chosen.map { $0 == m }, id: "month-\(i)") {
                    if !isOff { model.calendar.chosen = c.chosen == m ? nil : m }
                }
            }
        }
        .padding(.vertical, 12)
    }
}
struct MonthCell: View {
    let name: String, value: String, ink: Ink?, isChosen: Bool?, id: String
    let run: @MainActor () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.panelText).paint(ink == nil ? .soft : .text).minimumScaleFactor(0.8).line()
                Text(value).font(.panelText).paint(.text).minimumScaleFactor(0.8).line()
            }
            .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 47)
            .background { if let ink { RoundedRectangle(cornerRadius: 9, style: .continuous).fill(ink) } }
            .overlay { if isChosen == true { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Ink.text, lineWidth: 2) } else if hovering, ink != nil { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Ink.soft, lineWidth: 1.5) } }
            .opacity(ink == nil ? 0.45 : isChosen == false ? 0.42 : 1).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(ink == nil).pointed($hovering).place(id, corner: 11, gap: 1, run: ink == nil ? nil : run).accessibilityAddTraits(isChosen == true ? .isSelected : [])
    }
}
/// Wi-Fi, phones and cables, each with its sum. A press leaves only its own networks.
struct KindBoxes: View {
    let shares: [(network: KnownNetwork, use: NetworkBook.Use)]
    @Environment(BarModel.self) private var model
    var body: some View {
        HStack(spacing: 6) {
            ForEach([LinkKind.wifi, .iPhone, .cable], id: \.self) { k in
                let sum = shares.reduce(Int64(0)) { LinkKind($1.network.kind).group == k ? $0 + $1.use.bytes : $0 }
                KindBox(kind: k, value: BarText.traffic(sum), isOn: model.calendar.kind == k) { model.calendar.kind = model.calendar.kind == k ? nil : k }
            }
        }
    }
}
private struct KindBox: View {
    let kind: LinkKind, value: String, isOn: Bool
    let run: @MainActor () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: run) {
            HStack(spacing: 5) { NetSign(kind: kind, box: 17).paint(.soft); Text(value).font(.panelBold).paint(.text).lineLimit(1).minimumScaleFactor(0.75) }
                .padding(.horizontal, 4).frame(maxWidth: .infinity).frame(height: 34)
                .background(isOn ? Ink.chosen : hovering ? .over : .cell, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).pointed($hovering).hint(BarText.name(kind), isName: true).accessibilityValue(value).place("kind-\(kind)", corner: 11, gap: 1, run: run).accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
private struct ShareRow: View {
    let network: KnownNetwork, use: NetworkBook.Use
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        func open() { model.calendar.network = network.id; model.calendar.isNaming = false }
        return Button(action: open) {
            HStack(spacing: 0) {
                NetSign(kind: LinkKind(network.kind), box: 17).paint(.soft).frame(width: 20, alignment: .leading).padding(.trailing, 10)
                Text(model.networkName(network)).font(.panelText).paint(.text).lineLimit(1).frame(width: 108, alignment: .leading).padding(.trailing, 10)
                Text(BarText.traffic(use.bytes)).font(.panelStrong).paint(.text).lineLimit(1)
                Spacer(minLength: 6)
                Text(BarText.hours(use.seconds)).font(.panelText).paint(.soft).lineLimit(1)
            }
            .padding(.horizontal, 8).frame(height: 30)
            .background { if hovering { RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Ink.cell) } }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).pointed($hovering).place("net-\(network.id)", corner: 9, gap: 1, run: open).padding(.horizontal, -8)
    }
}
extension LinkKind {
    /// A phone that is not known to be an iPhone counts among the phones.
    var group: LinkKind { self == .hotspot ? .iPhone : self }
}
