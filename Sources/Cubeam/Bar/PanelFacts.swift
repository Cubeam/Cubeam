import AppKit
import CubeamCore
import SwiftUI

/// What the line at the top says, and which page it is about.
struct PanelSay: Equatable {
    var title: String
    var page: BarModel.Page? = nil
    /// The one it names, and the moment it is about.
    var who: Running.ID? = nil, at: Second? = nil
    /// Somebody is waiting for this right now, so it does not wait for its turn.
    var isUrgent = false
}

/// What runs for one project.
struct PanelProject: Identifiable, Equatable {
    var id: String, name: String, memory: Int64
    var sessions = 0, servers: [Listener] = [], others: [String] = []
    /// Whom to ask when it is stopped.
    var heads: [Running.ID] = []
    /// Not a project of the person's: simulators, containers, a database that serves them all.
    var isShared = false, hasDatabase = false
}

/// A server that can be stopped by itself. One process, at however many ports.
struct PanelServer: Identifiable, Equatable {
    var listener: Listener, ports: [Int]
    var id: Running.ID { listener.process }
}
extension PanelProject {
    var each: [PanelServer] {
        servers.reduce(into: []) { all, l in
            if let i = all.firstIndex(where: { $0.id == l.process }) { all[i].ports.append(l.port) } else { all.append(PanelServer(listener: l, ports: [l.port])) }
        }
    }
    /// There is nothing else in it to stop, so its own cross is the server's too. One that no tool is known for is not among the heads.
    var only: PanelServer? {
        guard sessions == 0, heads.count == 1, each.count == 1, let s = each.first, s.id == heads[0] || s.listener.tool != .other else { return nil }
        return s
    }
}

/// The Mac or a device of the first page. Without a charge it has just been cut off.
struct PanelCharge: Identifiable, Equatable {
    var id: String, name: String, sign: String, charge: Int?, isLow: Bool, isFed = false, isUnderfed = false
    var words: String { [name, charge.map { "\($0)%" } ?? tr("Uzilgan"), isFed ? tr("tokda") : nil].compactMap(\.self).joined(separator: ", ") }
}

extension BarModel {
    // MARK: The sentence

    /// The most important thing now. The first that holds is said.
    func nextSay() -> PanelSay {
        if isCleaning { return PanelSay(title: tr("Disk tozalanyapti"), page: .junk, isUrgent: true) }
        if let f = unseen { return PanelSay(title: f.moment.culprit.map { tr("\(BarText.name($0)) Macʼni qotirdi") } ?? BarText.froze(f.length), page: .processor, at: f.moment.second, isUrgent: true) }
        if let o = outage { return PanelSay(title: BarText.cut(o, linkKind), page: .network, isUrgent: true) }
        guard let v = vitals, isWhole else { return PanelSay(title: said.title.isEmpty ? tr("Mac tinç işlayapti") : said.title, page: said.page, who: said.who) }
        if isMemoryShort { return PanelSay(title: memoryTaker.map { tr("Xotira yetişmayapti: \(BarText.name($0))") } ?? tr("Xotira yetişmayapti"), page: .memory, who: memoryTaker?.id, isUrgent: true) }
        if isDiskTight { return PanelSay(title: tr("Diskda joy qolmadi"), page: .disk, isUrgent: true) }
        let top = busiest
        if isHot { return PanelSay(title: top.map { tr("Mac qizib ketgan: \(BarText.name($0))") } ?? tr("Mac qizib ketgan"), page: .processor, who: top?.id, isUrgent: true) }
        if let t = taker, t.at.timeIntervalSinceNow > -120, t.bytes >= 2_000_000_000, !closing.contains(t.program.id), v.programs.contains(where: { $0.id == t.program.id }) {
            return PanelSay(title: tr("\(BarText.name(t.program)) \(Format.memory(t.bytes)) xotira oldi"), page: .memory, who: t.program.id, isUrgent: true)
        }
        if v.battery?.isUnderfed == true { return PanelSay(title: v.battery?.adapterWatts.map { tr("Zaryadlagiç kuçsiz: \(BarText.watts(Double($0)))") } ?? tr("Zaryadlagiç kuçsiz"), page: .battery, isUrgent: true) }
        if let g = gadgets.first(where: \.isGoingOut), openedAt.timeIntervalSinceNow > -12 { return PanelSay(title: tr("\(BarText.short(g)) zaryadi tugayapti"), page: .battery, isUrgent: true) }
        if let p = top { return PanelSay(title: tr("\(BarText.name(p)) Macʼni band qilyapti"), page: .processor, who: p.id) }
        if v.network.link == .wifi, v.network.security == .open { return PanelSay(title: tr("Bu Wi‑Fi himoyasiz"), page: .network) }
        if case .ill(let d) = headline, ![.memory, .processor, .disk, .heat].contains(d.cause) { return PanelSay(title: BarText.title(d, v.memory), page: headline.page) }
        return PanelSay(title: tr("Mac tinç işlayapti"), page: nil)
    }
    /// A question or a word about what has just been done comes before everything.
    var sentence: PanelSay {
        if let question { return PanelSay(title: question.title) }
        if let note { return PanelSay(title: note.title) }
        return said
    }
    /// The one who has a good part of the processor. Whoever has been named stays named until much less is left.
    var busiest: Program? {
        guard let top = live.loads.filter({ !closing.contains($0.key) }).max(by: { ($0.value, $0.key.pid) < ($1.value, $1.key.pid) }), let p = vitals?.programs.first(where: { $0.id == top.key }) else { return nil }
        if let old = vitals?.programs.first(where: { p in p.id == said.who && [tr("\(BarText.name(p)) Macʼni band qilyapti"), tr("Mac qizib ketgan: \(BarText.name(p))")].contains(said.title) }), !closing.contains(old.id), live.loads[old.id] ?? 0 >= 18, top.value < 27 || old.id == top.key { return old }
        return top.value >= 27 ? p : nil
    }
    private var memoryTaker: Program? {
        if let p = recent?.strain == .memory ? recent?.culprit : nil, !p.isSystem { return p }
        return vitals?.programs.filter { !$0.isSystem }.max { $0.memory < $1.memory }
    }

    /// What stands in place of the lowest line: the answer to a question that belongs to no row, or what can be done about the thing said above.
    var footnote: (line: String, deeds: [BarDeed])? {
        if let q = question { return (q.line, [BarDeed(BarText.no, isSoft: true) { [weak self] in self?.answer(false) }, BarDeed(q.yes) { [weak self] in self?.answer(true) }]) }
        if let note, !note.line.isEmpty || !note.deeds.isEmpty { return (note.line, note.deeds) }
        guard note == nil else { return nil }
        switch headline {
        case .ill(let d) where ![.disk, .heat].contains(d.cause) && said.title == BarText.title(d, vitals?.memory):
            let line = BarText.line(d, vitals, grower: growers.first), deed = deed(d.step)
            if !line.isEmpty || deed != nil { return (line, deed.map { [$0] } ?? []) }
        default: break
        }
        if said.title == tr("Bu Wi‑Fi himoyasiz"), slow?.firewall == false { return (tr("Himoya devori öçiq"), [BarDeed(tr("Yoqiş")) { BarControl.openSettings(.firewall) }]) }
        // Asked once, and only when there is nothing more important.
        if asksAboutLogin, said.page == nil { return (tr("Mac yonganda işga tuşiriş"), [BarDeed(BarText.no, isSoft: true) { [weak self] in self?.setLogin(false) }, BarDeed(tr("Yoqiş")) { [weak self] in self?.setLogin(true) }]) }
        return nil
    }
    private func deed(_ s: Diagnosis.Step) -> BarDeed? {
        switch s {
        case .none, .wait: nil
        case .clean: BarDeed(tr("Joy böşatiş")) { BarControl.openMain("check") }
        case .history: BarDeed(tr("Köriş")) { [weak self] in self?.go(.disk) }
        case .close(let p): BarDeed(tr("Yopiş")) { [weak self] in self?.quit(p) }
        case .stop(let l): BarDeed(tr("Töxtatiş")) { [weak self] in self?.ask(stop: l) }
        case .look: BarDeed(tr("Köriş")) { [weak self] in self?.go(.projects) }
        }
    }

    // MARK: Memory

    var idleApps: [Program] { idle.compactMap { if case .app(let p) = $0, !closing.contains(p.id) { p } else { nil } } }
    var idleServers: [Listener] { idle.compactMap { if case .server(let l) = $0, !closing.contains(l.process) { l } else { nil } } }
    /// Gigabytes held by apps nobody uses.
    var spareMemory: Double { PanelLive.gigabytes(idleApps.reduce(0) { $0 + $1.memory }) }

    /// Who holds the most of it.
    var heaviest: Program? { vitals?.programs.first { $0.id == heavy } }

    // MARK: Who is at work

    /// The programs of a page in the order they stood in when it was opened. Whoever did not close has a row in any case.
    func ordered(_ count: Int = 5) -> [Program] {
        guard let all = vitals?.programs else { return [] }
        let first = order.prefix(count).compactMap { id in closing.contains(id) ? nil : all.first { $0.id == id } }
        return first + all.filter { p in attempts[Self.row(p)] != nil && !first.contains { $0.id == p.id } }
    }

    /// Who uses the internet now, as far as the page names them.
    var netUsers: [(user: NetworkBook.User, bytes: Int64)] { book.usersNow.filter { $0.bytes > 1_000_000 }.prefix(3).map { ($0.user, $0.bytes) } }

    /// The line under a program: what it has just done, or how long it has been there.
    func story(_ p: Program) -> String {
        if let t = taker, t.program.id == p.id, t.at.timeIntervalSinceNow > -120, t.bytes >= 1_000_000_000 { return tr("Hozirgina \(Format.memory(t.bytes)) oldi") }
        if let g = grown[p.id], g >= 500_000_000 { return tr("Bir soatda \(BarText.tenths(PanelLive.gigabytes(g))) \(BarText.gb) oşdi") }
        let days = Int((Date.now.timeIntervalSince1970 - Double(p.id.start)) / 86_400)
        return days >= 3 ? tr("\(days) kundan beri oçiq") : ""
    }

    // MARK: The past

    /// The words are about the heat, and not about a moment that is looked at.
    var isWhoHot: Bool { isHot && pin == nil && peek == nil }
    /// The words over the line of the processor.
    var who: String {
        if let s = pin ?? peek {
            let when = -s.at.timeIntervalSinceNow < 2 ? tr("Hozir") : -s.at.timeIntervalSinceNow < 300 ? BarText.ago(s.at) : BarText.time(s.at)
            let by = s.isFrozen ? past?.culprit ?? past?.busiest { $0.cpu }.first : past?.busiest { $0.cpu }.first
            if s.isFrozen { return [tr("\(BarText.time(s.at)) da \(max(1, Int(s.span.rounded()))) soniya qotgan"), by.map(BarText.name)].compactMap(\.self).joined(separator: ": ") }
            return "\(when): " + [by.map { "\(BarText.name($0)) \(BarText.percent($0.cpu / Measure.cores))" }, tr("jami \(BarText.percent(s.load))")].compactMap(\.self).joined(separator: ", ")
        }
        if isHot { return tr("Mac tezligi pasaytirilgan") }
        if stretch == .minutes, let b = busy, case let n = Int(-b.since.timeIntervalSinceNow), n >= 5 {
            return n < 60 ? tr("\(BarText.name(b.program)) \(n) soniyadan beri band") : tr("\(BarText.name(b.program)) \(BarText.span(Double(n)))dan beri band")
        }
        guard let top else { return "" }
        return [tr("Eng yuqorisi \(BarText.percent(top.share))"), top.program.map(BarText.name)].compactMap(\.self).joined(separator: ", ")
    }

    // MARK: Devices

    /// Everything that can be joined or has a charge, those that are here first.
    var gear: [Gadget] {
        let all = gadgets.filter { $0.kind != .disk && ($0.isConnected ? $0.charge != nil || $0.canJoin : true) }.sorted { (Self.rank($0), $0.id) < (Self.rank($1), $1.id) }
        return all.filter(\.isConnected) + all.filter { !$0.isConnected }.prefix(3)
    }

    /// The Mac first, then what is joined to it.
    var charges: [PanelCharge] {
        var out: [PanelCharge] = []
        if let b = vitals?.battery { out.append(PanelCharge(id: "mac", name: "Mac", sign: DeviceSigns.mac, charge: b.charge, isLow: b.charge <= 20 && !b.isPluggedIn, isFed: b.isPluggedIn, isUnderfed: b.isUnderfed)) }
        let all = gadgets.filter { $0.kind != .disk && ($0.isConnected ? $0.charge != nil : cutNow.contains($0.id)) }
        out += all.sorted { Self.rank($0) < Self.rank($1) }.map { g in
            // Earphones that were just put into their case are filled there, and that says more than "gone".
            let charge = g.isConnected ? g.charge : g.isFed ? [g.left, g.right].compactMap(\.self).min() : nil
            return PanelCharge(id: g.id, name: g.name, sign: DeviceSigns.of(g), charge: charge, isLow: g.isConnected && g.isLow, isFed: charge != nil && g.isFed) }
        return out
    }
    /// Those that have room in a card of this width.
    func shownCharges(in width: CGFloat) -> [PanelCharge] {
        let all = charges
        return PanelPlan.fitting(all.map { $0.isLow || $0.isUnderfed }, in: PanelPlan.places(in: width)).map { all[$0] }
    }

    // MARK: Cards

    /// What there is to show. Before the first look the Mac is taken for the most common one: a battery, and nothing or little joined to it.
    private var offer: PanelPlan.Offer {
        var out = PanelPlan.Offer(hasTrash: seesTrash, hasProjects: isForDeveloper)
        if let v = vitals { out.charges = charges.count; out.hasHeat = v.sensors.chip != nil; out.hasFan = !v.sensors.fans.isEmpty }
        return out
    }
    var rows: [PanelPlan.Row] { PanelPlan.rows(cards, on: offer) }
    /// Those the settings let one choose from.
    var choice: [PanelPlan.Card] { PanelPlan.choice(on: offer) }
    func shows(_ c: PanelPlan.Card) -> Bool { PanelPlan.shown(cards, on: offer).contains(c) }
    /// On the panel or off it, and from now on it stays as it was said here.
    func turn(_ c: PanelPlan.Card) { if c != .disk { cards[c] = !shows(c) } }

    static func rank(_ g: Gadget) -> Int { [.headphones: 0, .mouse: 1, .trackpad: 2, .keyboard: 3, .phone: 4][g.kind] ?? 5 }

    // MARK: Projects

    var projects: [PanelProject] {
        guard let v = vitals else { return [] }
        var out = v.benches.map { b in
            let isShared = b.folder == Bench.simulators || b.folder == Bench.containers
            var p = PanelProject(id: b.id, name: BarText.name(b), memory: b.memory, sessions: b.sessions, servers: isShared ? [] : v.listeners.filter { $0.project == b.name && $0.tool != .docker && !closing.contains($0.process) }, isShared: isShared)
            p.others = b.tools.filter { ![.claude, .shell, .other, .docker].contains($0.tool) }.prefix(2).map { BarText.name($0.tool) }
            p.heads = b.tools.filter { ![.shell, .other, .docker].contains($0.tool) }.flatMap(\.heads)
            p.hasDatabase = b.tools.contains { $0.tool == .database }
            return p
        }
        let there = Set(v.benches.filter { $0.folder != Bench.simulators && $0.folder != Bench.containers }.map(\.name))
        for l in v.listeners where l.tool != .docker && !closing.contains(l.process) && !(l.project.map(there.contains) ?? false) {
            if let i = out.firstIndex(where: { $0.id == "servers:" + (l.project ?? l.id) }) {
                if !out[i].servers.contains(where: { $0.process == l.process }) { out[i].memory += l.memory; out[i].heads.append(l.process) }
                out[i].servers.append(l)
            } else { out.append(PanelProject(id: "servers:" + (l.project ?? l.id), name: l.project ?? BarText.name(l), memory: l.memory, servers: [l], heads: [l.process], isShared: l.project == nil, hasDatabase: l.tool == .database)) }
        }
        // One server may go while the rest of its project stays.
        return out.filter { p in p.heads.isEmpty || !p.heads.allSatisfy(closing.contains) }.sorted { ($0.isShared ? 1 : 0, -$0.memory, $0.id) < ($1.isShared ? 1 : 0, -$1.memory, $1.id) }
    }

    // MARK: The internet

    var linkKind: LinkKind {
        if let n = book.now?.network { return LinkKind(n.kind) }
        switch vitals?.network.link { case .wifi: return .wifi; case .cable: return .cable; case .other: return .cable; case .some(.none), nil: return lastLink }
    }
    var linkName: String { book.now.map { networkName($0.network) } ?? BarText.name(linkKind) }
    /// Given by the person, or what a phone calls itself, or its kind. Several without a name are told apart by a number.
    func networkName(_ n: KnownNetwork) -> String {
        if let name = n.name ?? n.device { return name }
        #if DEBUG
        let isAlone = isPretending
        #else
        let isAlone = false
        #endif
        let alike = book.networks.filter { $0.kind == n.kind && $0.name == nil && $0.device == nil }, kind = BarText.name(LinkKind(n.kind))
        guard !isAlone, alike.count > 1, let i = alike.firstIndex(where: { $0.id == n.id }), i > 0 else { return kind }
        return "\(kind) \(i + 1)"
    }
    /// How far the measuring has come, 0 to 1. One direction takes about eleven seconds.
    var speedShare: Double {
        guard case .measuring(let run) = speed else { return 0 }
        let part = min(1, now.timeIntervalSince(run.since) / 11) / 2
        return run.way == .down ? part : 0.5 + part
    }
}

extension Gadget {
    /// It has an address that Bluetooth can call.
    var canJoin: Bool { [.headphones, .mouse, .keyboard, .trackpad].contains(kind) && id.split(whereSeparator: { ":-".contains($0) }).count == 6 }
}
extension KnownNetwork {
    /// A Wi-Fi nobody has given a name yet.
    var isNew: Bool { kind == .wifi && name == nil && device == nil }
}
extension LinkKind {
    init(_ k: KnownNetwork.Kind) { self = switch k { case .cable: .cable; case .wifi: .wifi; case .iPhone: .iPhone; case .hotspot: .hotspot } }
}

/// Apple's own signs for what is joined to the Mac.
@MainActor enum DeviceSigns {
    private static var known: [String: Bool] = [:]
    /// Some came only with a later macOS.
    static func has(_ name: String) -> Bool {
        if let old = known[name] { return old }
        let new = NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        known[name] = new
        return new
    }
    static let mac = "macbook"
    static func of(_ g: Gadget) -> String {
        switch g.kind {
        case .headphones: g.isApples || g.name.localizedCaseInsensitiveContains("airpods") ? airpods(g).whole : "headphones"
        case .mouse: g.isApples || g.name.localizedCaseInsensitiveContains("magic mouse") ? "magicmouse" : "computermouse"
        case .keyboard: "keyboard"
        case .trackpad: has("trackpad") ? "trackpad" : "rectangle"
        case .phone: "iphone"
        case .disk: "externaldrive"
        case .other: "dot.radiowaves.right"
        }
    }
    /// Pro 8206, Pro 2 8212 and 8228, Pro 3 8231, AirPods 3 8211, AirPods 4 8217 and 8219, Max 8202 and 8223. An unknown one goes by its name.
    static func airpods(_ g: Gadget) -> (whole: String, left: String, right: String, box: String) {
        let n = g.name.lowercased(), p = g.product ?? 0
        func family(_ whole: String, _ one: String, _ box: String) -> (String, String, String, String)? {
            let all = (whole, one + ".left", one + ".right", box)
            return [all.0, all.1, all.2, all.3].allSatisfy(has) ? all : nil
        }
        let pro = family("airpods.pro", "airpod.pro", "airpods.pro.chargingcase.wireless") ?? family("airpods.pro", "airpodpro", "airpodspro.chargingcase.wireless")
        let old = family("airpods", "airpod", "airpods.chargingcase") ?? ("headphones", "headphones", "headphones", "headphones")
        if [8202, 8223].contains(p) || n.contains("max") { let m = has("airpods.max") ? "airpods.max" : has("airpodsmax") ? "airpodsmax" : "headphones"; return (m, m, m, m) }
        if [8206, 8212, 8228, 8231].contains(p) || n.contains("pro") { return pro ?? old }
        if [8217, 8219].contains(p), let four = family("airpods.gen4", "airpod.gen4", "airpods.gen4.chargingcase.wireless") { return four }
        if [8211, 8217, 8219].contains(p) { return family("airpods.gen3", "airpod.gen3", "airpods.gen3.chargingcase.wireless") ?? old }
        return old
    }
}

extension BarText {
    // MARK: The panel

    static var gb: String { Language.current.sizeUnits[3] }
    static var mbs: String { tr("\(Language.current.sizeUnits[2])/s") }
    private static func number(_ v: Double, _ digits: Int) -> String { v.formatted(.number.precision(.fractionLength(digits)).locale(Format.locale)) }
    /// "11,5", and from a hundred on without the part after the comma.
    static func tenths(_ v: Double) -> String { number(max(0, v), v >= 99.95 ? 0 : 1) }
    /// "3,12" while it is small, so that one sees it grow.
    static func sum(_ gigabytes: Double) -> String { number(max(0, gigabytes), gigabytes >= 99.95 ? 0 : gigabytes >= 9.995 ? 1 : 2) }
    static func flow(_ megabytes: Double) -> String { number(max(0, megabytes), megabytes >= 9.95 ? 0 : 1) }
    /// Traffic of a day or a month.
    static func traffic(_ bytes: Int64) -> String { let g = Double(bytes) / 1e9; return "\(g >= 0.095 || bytes == 0 ? tenths(g) : number(g, 2)) \(gb)" }
    static func speeds(_ s: SpeedTest) -> String {
        func n(_ b: Double) -> String { bits(b).number }
        return (["↓ " + n(s.down)] + (s.up.map { ["↑ " + n($0)] } ?? [])).joined(separator: " ") + " " + tr("Mbit/s")
    }
    /// Arrows are nothing to listen to.
    static func ways(down: String, up: String) -> String { tr("Yuklab oliş \(down), yuboriş \(up)") }
    static func said(_ s: SpeedTest) -> String {
        func n(_ b: Double) -> String { "\(bits(b).number) \(tr("Mbit/s"))" }
        return s.up.map { ways(down: n(s.down), up: n($0)) } ?? tr("Yuklab oliş \(n(s.down))")
    }
    static func name(_ u: NetworkBook.User) -> String { u.isSystem ? tr("macOS özi") : u.tool.flatMap(Tool.init).map { $0 == .other ? u.name : name($0) } ?? u.name }
    static func name(_ k: LinkKind) -> String { switch k { case .none, .wifi: "Wi‑Fi"; case .iPhone: "iPhone"; case .hotspot: tr("Telefon"); case .cable: "LAN" } }

    /// Who is silent, why, and what can be done.
    static func cut(_ o: Outage, _ k: LinkKind) -> String {
        let isPhone = k == .iPhone || k == .hotspot
        return switch o {
        case .link: isPhone ? tr("Internet uzildi: \(name(k))") : k == .cable ? tr("Internet uzildi: kabel") : tr("Internet uzildi: Wi‑Fi")
        case .router: isPhone ? tr("Internet uzildi: \(name(k))") : tr("Internet uzildi: router")
        case .provider: isPhone ? tr("Internet uzildi: mobil aloqa") : tr("Internet uzildi: provayder")
        case .unknown: tr("Internet uzildi")
        }
    }
    static func fault(_ o: Outage, _ k: LinkKind, since: Date = .now) -> (why: String, tip: String) {
        let isPhone = k == .iPhone || k == .hotspot
        return switch o {
        case .link: k == .cable ? (tr("Kabel uzilgan"), tr("Kabelni tekşiring")) : isPhone ? (tr("\(name(k)) uzilgan"), tr("\(name(k))ʼni tekşiring")) : (tr("Wi‑Fi uzilgan"), "")
        case .router: isPhone ? (tr("\(name(k)) javob bermayapti"), tr("\(name(k))ʼni tekşiring")) : (tr("Router javob bermayapti"), tr("Routerni öçirib yoqing"))
        case .provider: (isPhone ? tr("Mobil aloqa yöq") : tr("Provayderda uziliş"), -since.timeIntervalSinceNow < 60 ? tr("Hozirgina uzildi") : tr("\(span(-since.timeIntervalSinceNow)) oldin uzildi"))
        case .unknown: (tr("Internet javob bermayapti"), "")
        }
    }

    /// "4 soat 20 daqiqa".
    static func long(_ seconds: TimeInterval) -> String {
        let m = Int(max(0, seconds) / 60)
        if m < 60 { return m < 1 ? tr("1 daqiqa") : tr("\(m) daqiqa") }
        if m >= 48 * 60 { return tr("\(m / 1440) kun") }
        return m % 60 == 0 ? tr("\(m / 60) soat") : tr("\(m / 60) soat \(m % 60) daqiqa")
    }
    static func since(_ d: Date) -> String { let s = -d.timeIntervalSinceNow; return s < 60 ? tr("Hozirgina ulandi") : tr("\(long(s))dan beri") }
    /// Time spent on a network.
    static func hours(_ seconds: Double) -> String {
        let h = Int((seconds / 3600).rounded())
        return h < 1 ? tr("\(max(seconds > 0 ? 1 : 0, Int(seconds / 60))) daqiqa") : tr("\(h.formatted(.number.locale(Format.locale))) soat")
    }

    static func line(_ p: PanelProject) -> String {
        var out: [String] = []
        if p.sessions > 0 { out.append(p.sessions == 1 ? "Claude" : tr("\(p.sessions) ta Claude")) }
        if p.servers.count == 1, let l = p.servers.first {
            let word = l.tool == .database ? tr("Baza") : tr("Server")
            out.append(!l.isUsed && l.started.timeIntervalSinceNow < -3600 ? tr("\(word), \(span(-l.started.timeIntervalSinceNow)) oçiq") : word)
        } else if p.servers.count > 1 { out.append(tr("\(p.servers.count) ta server")) }
        if out.isEmpty { out = p.others }
        return out.joined(separator: ", ")
    }
    /// What it costs to stop one server, in a few words.
    static func loss(_ l: Listener) -> String {
        if l.tool == .database { return tr("Unga ulangan saytlar işlamay qoladi") }
        if let site = l.site { return tr("\(site) oçilmay qoladi") }
        return l.keeper == .nobody ? tr("Kodga tegilmaydi") : tr("Keyin yana işga tuşişi mumkin")
    }
    static func monthName(_ month: Int) -> String {
        [tr("Yanvar"), tr("Fevral"), tr("Mart"), tr("Aprel"), tr("May"), tr("Iyun"), tr("Iyul"), tr("Avgust"), tr("Sentabr"), tr("Oktabr"), tr("Noyabr"), tr("Dekabr")][month - 1]
    }
    static var weekdays: [String] { [tr("Du"), tr("Se"), tr("Ço"), tr("Pa"), tr("Ju"), tr("Şa"), tr("Ya")] }
    private static func date(ofDay d: Int) -> Date { Calendar.current.date(byAdding: .day, value: d, to: Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 0))) ?? .now }
    static func weekday(_ day: Int) -> String {
        [tr("Yakşanba"), tr("Duşanba"), tr("Seşanba"), tr("Çorşanba"), tr("Payşanba"), tr("Juma"), tr("Şanba")][Calendar.current.component(.weekday, from: date(ofDay: day)) - 1]
    }
    static func month(ofDay d: Int) -> Int { NetCalendar.month(of: date(ofDay: d)) }
    static func month(_ m: Int) -> String { "\(monthName(m % 12 + 1)) \(m / 12)" }
    /// "14-dekabr".
    static func date(_ day: Int) -> String {
        let d = date(ofDay: day)
        if Language.current == .uz { let c = Calendar.current.dateComponents([.day, .month], from: d); return "\(c.day ?? 1)-\(monthName(c.month ?? 1).lowercased())" }
        return d.formatted(.dateTime.day().month(.wide).locale(Format.locale))
    }
    /// What is chosen in the calendar, or since when anything is known of it.
    static func chosen(_ c: NetCalendar, began: Int?) -> String? {
        if c.view == .months { return c.chosen.map { monthName($0 % 12 + 1) } }
        if let r = c.days {
            if r.count == 1 { return date(r.lowerBound) }
            if Language.current == .uz { return "\(r.lowerBound - NetCalendar.days(ofMonth: c.month).lowerBound + 1)–" + date(r.upperBound) }
            return date(r.lowerBound) + " – " + date(r.upperBound)
        }
        guard let began, c.span.contains(began), began > c.span.lowerBound else { return nil }
        // A day goes with other words than a stretch of time does.
        return switch Language.current { case .uz: date(began) + "dan beri"; case .ru: "с " + date(began); case .en: "since " + date(began) }
    }

    // MARK: Pages

    static func name(_ k: DiskParts.Kind) -> String {
        switch k { case .junk: tr("Ortiqça"); case .projects: tr("Loyihalar"); case .apps: tr("Ilovalar"); case .media: tr("Rasm va video"); case .rest: tr("Boşqalar") }
    }
    /// What was taken up. When it will be full stands on the page of the history, with its condition.
    static func filling(_ f: DiskHistory.Forecast) -> String? { f.pace.map { p in { $0.prefix(1).lowercased() + $0.dropFirst() }(HistoryText.fact(p)) } }
    static func since(cut d: Date) -> String { -d.timeIntervalSinceNow < 60 ? tr("Hozirgina uzildi") : tr("\(long(-d.timeIntervalSinceNow)) oldin uzildi") }
    /// Whether it is joined, and whether power comes in.
    static func state(_ g: Gadget) -> String {
        let power = !g.isFed ? nil : (g.charge ?? [g.left, g.right].compactMap(\.self).min() ?? 0) >= 100 ? tr("Töla, tokda") : g.isCharging ? tr("Zaryadlanmoqda") : tr("Tokka ulangan")
        return g.isConnected ? power ?? "" : [tr("Ulanmagan"), power.map { $0.prefix(1).lowercased() + $0.dropFirst() }].compactMap(\.self).joined(separator: ", ")
    }
    /// The same beside its charge, where there is less room: the longest that fits is shown. A weak charger is told at the top.
    static func left(_ b: BatteryState) -> [String] {
        if b.isPluggedIn, !b.isCharging { return b.isUnderfed ? [] : [lasting(b)] }
        return b.minutes.map { b.isCharging ? [tr("\(clock($0))da töladi"), clock($0)] : [clock($0)] } ?? []
    }
    /// How long the battery will do, or how it is filled.
    static func lasting(_ b: BatteryState) -> String {
        if b.isUnderfed, let out = b.watts { return b.adapterWatts.map { tr("\(watts(Double($0))) kelyapti, \(watts(Double($0) - out)) ketyapti") } ?? tr("Zaryadlagiç kuçsiz") }
        if b.isCharging {
            let power = b.watts.map { watts($0.rounded()) }, time = b.minutes.map { tr("\(clock($0))da töladi") }
            return [power, time].compactMap(\.self).joined(separator: ", ")
        }
        if b.isPluggedIn { return b.isFull || b.charge >= 100 ? tr("Töla, tokda") : tr("Tokka ulangan") }
        return b.minutes.map { tr("\(clock($0))ga yetadi") } ?? ""
    }
}

extension Matter {
    /// The part of the Mac it is about.
    var page: BarModel.Page? {
        switch self {
        case .busy: .processor
        case .froze(let f): Measure(f.moment).page
        case .idle: .memory
        case .low: .battery
        case .fine: nil
        case .ill(let d):
            switch d.cause {
            case .fine: nil
            case .memory: .memory
            case .disk, .filling: .disk
            case .heat, .processor, .housekeeping: .processor
            case .lowPower: .battery
            }
        }
    }
}
