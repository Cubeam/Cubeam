import CubeamCore
import Foundation

/// Every word the menu bar puts together from figures, in one place.
@MainActor enum BarText {
    nonisolated static let none = "–"
    static var no: String { tr("Yöq") }
    /// The same word is said of apps too, and English has another one for those.
    static var erase: String { Language.current == .en ? "Erase" : tr("Öçiriş") }
    /// How much of it is over, in the unit of the whole and never rounded up.
    static func part(_ done: Int64, of total: Int64) -> String {
        let unit = total >= 1_000_000_000 ? 1_000_000_000.0 : total >= 1_000_000 ? 1_000_000 : 1_000
        // As fine as the whole itself is written.
        let isFine = Format.parts(total).number.contains { !$0.isNumber }, share = Double(done) / unit
        return (isFine ? (share * 10).rounded(.down) / 10 : share.rounded(.down)).formatted(.number.precision(.fractionLength(isFine ? 1 : 0)).locale(Format.locale))
    }
    static func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    // MARK: Figures

    static func percent(_ share: Double) -> String { "\(Int((share * 100).rounded()))%" }
    static func degrees(_ t: Double) -> String { "\(Int(t.rounded()))°" }
    static func watts(_ w: Double) -> String { abs(w).formatted(.number.precision(.fractionLength(0...1)).locale(Format.locale)) + "\u{00A0}" + tr("W") }
    static func speedParts(_ bytes: Double) -> (number: String, unit: String) {
        let p = Format.parts(bytes < 1000 ? 0 : Int64(bytes))
        return bytes < 1000 ? ("0", tr("\(Language.current.sizeUnits[1])/s")) : (p.number, tr("\(p.unit)/s"))
    }
    static func speed(_ bytes: Double) -> String { let p = speedParts(bytes); return "\(p.number)\u{00A0}\(p.unit)" }
    static func bits(_ b: Double) -> (number: String, unit: String) {
        ((b / 1e6).formatted(.number.precision(.fractionLength(0...(b < 10e6 ? 1 : 0))).locale(Format.locale)), tr("Mbit/s"))
    }
    static func name(_ way: SpeedTest.Way) -> String { way == .down ? tr("Yuklab oliş") : tr("Jönatiş") }
    /// The sign of its piece of the cube, before its number.
    static func arrow(_ way: SpeedTest.Way) -> String { way == .down ? "↓\u{2009}" : "↑\u{2009}" }
    static func cores(_ cpu: Double) -> String { cpu.formatted(.number.precision(.fractionLength(cpu < 10 ? 1 : 0)).locale(Format.locale)) }

    /// "3 kun", "5 soat", "12 daqiqa".
    static func span(_ seconds: TimeInterval) -> String {
        let m = Int(max(0, seconds) / 60)
        if m < 1 { return tr("1 daqiqadan kam") }
        if m < 60 { return tr("\(m) daqiqa") }
        return m < 48 * 60 ? tr("\(m / 60) soat") : tr("\(m / 1440) kun")
    }
    static func clock(_ minutes: Int) -> String {
        minutes < 60 ? tr("\(minutes) daqiqa") : minutes % 60 == 0 ? tr("\(minutes / 60) soat") : tr("\(minutes / 60) soat \(minutes % 60) daqiqa")
    }
    static func inDays(_ d: Int) -> String {
        d < 1 ? tr("bugun töladi") : d < 14 ? tr("\(d) kunda töladi") : d < 60 ? tr("\(d / 7) haftada töladi") : tr("\(d / 30) oyda töladi")
    }

    // MARK: Names

    static func name(_ p: Program) -> String {
        if p.name == "claude" { return Tool.claude.title }
        switch p.name {
        case "limactl", "com.docker.backend", "com.apple.Virtualization.VirtualMachine": return "Docker"
        case "WindowServer": return tr("Ekran xizmati")
        case "kernel_task": return tr("macOS özi")
        case "launchd": return tr("macOS xizmatlari")
        default: break
        }
        switch Diagnosis.chore(p.name) {
        case .spotlight: return "Spotlight"
        case .backup: return "Time Machine"
        case .photos: return tr("Suratlar tahlili")
        case .update: return tr("macOS yangilanişi")
        case .cloud: return "iCloud"
        case nil: break
        }
        if let tool = p.tool, tool != .other, p.bundle.isEmpty { return name(tool) }
        return p.name
    }
    static func name(_ t: Tool) -> String { t == .database ? tr("Baza") : t.title }
    static func name(_ part: Bench.Part) -> String {
        let n = part.tool == .other ? tr("Boşqalar") : name(part.tool)
        return part.count > 1 ? "\(n) × \(part.count)" : n
    }
    static func name(_ b: Bench) -> String {
        switch b.folder {
        case Bench.simulators: tr("Simulyatorlar")
        case Bench.containers: "Docker"
        default: b.name
        }
    }
    static func name(_ l: Listener) -> String { l.tool == .other ? l.name : name(l.tool) }

    static func title(_ p: BarModel.Page) -> String {
        switch p {
        case .processor: tr("Protsessor")
        case .memory: tr("Xotira")
        case .network: tr("Internet")
        case .disk: tr("Disk")
        case .battery: tr("Qurilmalar")
        case .projects: tr("Loyihalar")
        case .settings: tr("Sozlamalar")
        case .junk: tr("Ortiqça")
        }
    }
    static func name(_ i: Idler) -> String { switch i { case .app(let p): name(p); case .server(let l): l.project ?? name(l) } }

    /// There is little room beside a piece, so a long name gives way to what the thing is.
    static func short(_ g: Gadget) -> String {
        let kind: String? = switch g.kind {
        case .headphones: tr("Quloqçin")
        case .mouse: tr("Siçqonça")
        case .keyboard: tr("Klaviatura")
        case .trackpad: tr("Trekpad")
        case .phone: tr("Telefon")
        case .disk: tr("Disk")
        case .other: nil
        }
        return g.name.count <= 12 && ![.mouse, .keyboard, .trackpad].contains(g.kind) ? g.name : kind ?? g.name
    }
    static func charge(_ g: Gadget) -> String {
        guard let c = g.charge else { return tr("Ulangan") }
        if let box = g.caseCharge { return "\(c)%\n" + tr("ğilofi \(box)%") }
        return g.isCharging ? "\(c)%\n" + tr("tokda") : "\(c)%"
    }
    static func symbol(_ o: DiskOwner) -> String {
        switch o {
        case .program: "app.dashed"
        case .worktrees: "arrow.triangle.branch"
        case .backups: "iphone"
        case .photos: "photo"
        case .mail: "envelope"
        case .messages: "message"
        case .trash: "trash"
        case .swap: "memorychip"
        case .place, .temporary, .shared, .system, .small, .unknown: "folder"
        }
    }
    static func symbol(_ p: BarModel.Page) -> String {
        switch p {
        case .processor: "cpu"
        case .memory: "memorychip"
        case .network: "wifi"
        case .disk: "internaldrive"
        case .battery: "battery.75percent"
        case .projects: "hammer"
        case .settings: "slider.horizontal.3"
        case .junk: "trash"
        }
    }
    /// A card in the settings of the panel.
    static func name(_ c: PanelPlan.Card) -> String {
        switch c {
        case .processor: tr("Protsessor")
        case .memory: tr("Xotira")
        case .disk: tr("Disk")
        case .charge: tr("Zaryad")
        case .heat: tr("Harorat")
        case .fan: tr("Ventilyator")
        case .trash: tr("Savat")
        case .net: tr("Internet")
        case .projects: tr("Loyihalar")
        }
    }
    static func symbol(_ c: PanelPlan.Card) -> String {
        switch c {
        case .processor: symbol(BarModel.Page.processor)
        case .memory: symbol(BarModel.Page.memory)
        case .disk: symbol(BarModel.Page.disk)
        case .charge: symbol(BarModel.Page.battery)
        case .heat: "thermometer.medium"
        case .fan: "fan"
        case .trash: "trash"
        case .net: symbol(BarModel.Page.network)
        case .projects: "server.rack"
        }
    }
    static func title(_ s: BarModel.Stretch) -> String { switch s { case .minutes: tr("5 daqiqa"); case .hour: tr("1 soat") } }
    /// "2 410", turns a minute.
    static func turns(_ n: Double) -> String { Int(n).formatted(.number.grouping(.automatic).locale(Format.locale)) }

    static func short(_ b: BarModel.Beside) -> String {
        switch b {
        case .space: tr("Böş joy")
        case .load: tr("Protsessor")
        case .heat: tr("Harorat")
        case .none: tr("Faqat belgi")
        }
    }
    static func title(_ a: BarModel.Awake) -> String {
        switch a {
        case .no: tr("Yöq")
        case .hour: tr("1 soat")
        case .four: tr("4 soat")
        case .always: tr("Doim")
        }
    }
    static func title(_ b: BarModel.Beside) -> String {
        switch b {
        case .space: tr("Diskdagi böş joy")
        case .load: tr("Protsessor yuklamasi")
        case .heat: tr("Çip harorati")
        case .none: tr("Heç narsa, faqat belgi")
        }
    }

    // MARK: The one sentence

    /// `m` as the card shows it, so that both use the same word.
    static func title(_ d: Diagnosis?, _ m: MemoryState?) -> String {
        switch d?.cause {
        case nil: tr("Tekşirilmoqda")
        case .fine: tr("Hammasi joyida")
        case .memory: m?.strain == .critical ? tr("Xotira yetişmayapti") : tr("Xotira kam qoldi")
        case .heat: tr("Mac qizib ketgan")
        case .disk: tr("Diskda joy qolmadi")
        case .processor: tr("Protsessor töla band")
        case .housekeeping: tr("macOS fonda işlamoqda")
        case .lowPower: tr("Quvvat tejalmoqda")
        case .filling(let days, _): Watch.title(filling: days)
        }
    }
    /// One short line under the sentence.
    static func line(_ d: Diagnosis, _ v: Vitals?, grower: DiskSum? = nil) -> String {
        let cores = Double(max(1, v?.load.cores.count ?? 1))
        switch d.cause {
        case .fine: return ""
        case .lowPower: return tr("Mac tezligi pasaytirilgan")
        case .memory:
            switch d.step {
            case .stop(let l): return tr("\(l.count) ta unutilgan server xotirani egallamoqda")
            case .look(let b): return tr("Eng köpi: \(name(b)), \(Format.memory(b.memory))")
            default: return d.culprit.map { tr("Eng köpi: \(name($0)), \(Format.memory($0.memory))") } ?? ""
            }
        case .heat, .processor:
            if case .look(let b) = d.step { return tr("Eng köpi: \(name(b)), \(percent(b.cpu / cores))") }
            return d.culprit.map { tr("Eng köpi: \(name($0)), \(percent($0.cpu / cores))") } ?? tr("Boşqa jarayonlar navbatda")
        case .disk: return tr("\(Format.size(v?.disk?.free ?? 0)) böş qoldi")
        case .housekeeping(let c):
            let who = switch c { case .spotlight: "Spotlight"; case .backup: "Time Machine"; case .photos: tr("Suratlar tahlili"); case .update: tr("macOS yangilanişi"); case .cloud: "iCloud" }
            return tr("\(who), avtomatik yakunlanadi")
        case .filling(_, let perDay): return grower.map { tr("Eng köpi: \(HistoryText.name($0.owner)), haftada \(Format.size($0.net))") } ?? tr("Kuniga örtaça \(Format.size(perDay)) joy egallanmoqda")
        }
    }
    /// "41 kunda töladi".
    static func fills(_ f: DiskHistory.Forecast) -> String {
        switch f {
        case .learning(let d): tr("Disk qaçon tölişi haqidagi maʼlumotni yiğiş uçun yana kamida \(max(1, d)) kunlik kuzatuv talab qilinadi")
        case .steady: tr("Bir yil içida tölmaydi")
        case .fills(let days, _): { $0.prefix(1).uppercased() + $0.dropFirst() }(inDays(days))
        }
    }
    /// The question, or what will happen, and what it would cost, apart.
    static func split(_ text: String) -> (String, String) {
        if let end = text.range(of: "? ") { return (String(text[..<end.lowerBound]) + "?", String(text[end.upperBound...])) }
        guard let end = text.range(of: ". ") else { return (text, "") }
        return (String(text[..<end.lowerBound]), String(text[end.upperBound...]))
    }
    static var measureSpeed: String { Language.current == .uz ? tr("Tezlikni ölçaş") : tr("Ölçaş") }

    // MARK: Parts and rows

    static func story(_ f: DiskHistory.Forecast) -> String {
        switch f {
        case .learning(let d): tr("Disk qaçon tölişi haqidagi maʼlumotni yiğiş uçun yana kamida \(max(1, d)) kunlik kuzatuv talab qilinadi.")
        case .steady: tr("Şu surʼatda disk kamida bir yil tölmaydi.")
        case .fills(let days, let perDay): tr("Kuniga örtaça \(Format.size(perDay)) joy egallanmoqda. Disk \(inDays(days)).")
        }
    }
    static func pressure(_ p: MemoryState.Pressure) -> String {
        switch p { case .calm: tr("Yetarli"); case .tight: tr("Kam qoldi"); case .critical: tr("Yetişmayapti") }
    }
    static func battery(_ b: BatteryState) -> String {
        if b.isCharging { return b.minutes.map { tr("\(clock($0))da töladi") } ?? tr("Zaryadlanmoqda") }
        if b.isPluggedIn { return b.isFull ? tr("Töla, tokda") : tr("Tokka ulangan") }
        return b.minutes.map { tr("Yana \(clock($0))") } ?? tr("Batareyada")
    }
    static func link(_ n: NetworkState) -> String {
        switch n.link {
        case .none: tr("Ulanmagan")
        case .wifi: ["Wi‑Fi", protectionShort(n)].compactMap(\.self).joined(separator: ", ")
        case .cable: tr("Kabel")
        case .other: tr("Ulangan")
        }
    }
    private static func protectionShort(_ n: NetworkState) -> String? {
        switch n.security { case .good: tr("himoyalangan"); case .old: tr("himoyasi eski"); case .open: tr("himoyasiz"); case .unknown: nil }
    }
    static func protection(_ n: NetworkState) -> String {
        switch n.security {
        case .good: tr("Bu Wi‑Fi himoyalangan (\(n.securityName ?? "WPA2")). Parolini bilmagan odam yuborgan narsangizni öqiy olmaydi.")
        case .old: tr("Bu Wi‑Fi himoyasi eskirgan (\(n.securityName ?? "WPA")). Router sozlamasidan WPA2 yoki WPA3 ni tanlang.")
        case .open: tr("Bu Wi‑Fi himoyasiz. Parol va tölovlarni VPN orqali yoki telefon internetida qiling.")
        case .unknown: tr("macOS bu Wi‑Fi himoyasi haqida maʼlumot bermadi.")
        }
    }
    static func detail(_ b: Bench) -> String? {
        var out: [String] = []
        if b.sessions > 0 { out.append(tr("\(b.sessions) ta Claude")) }
        if b.worktrees > 0 { out.append(tr("\(b.worktrees) ta nusxa")) }
        // The two heaviest tools say what is going on; a shell or a helper without a name does not.
        out += b.tools.filter { ![.claude, .shell, .other].contains($0.tool) && !(b.folder == Bench.containers && $0.tool == .docker) }.prefix(2).map { name($0.tool) }
        return out.isEmpty ? nil : out.joined(separator: ", ")
    }
    static func detail(_ l: Listener) -> String {
        let open = span(-l.started.timeIntervalSinceNow)
        // What was set up on purpose says so instead of looking abandoned.
        if let site = l.site { return tr("\(site) şu orqali işlaydi") }
        if l.keeper != .nobody { return tr("\(open)dan beri oçiq, Mac bilan yonadi") }
        return l.isUsed ? tr("\(open)dan beri oçiq") : tr("\(open)dan beri oçiq, ulanişlar yöq")
    }
    static func holding(_ until: Date) -> String { until == .distantFuture ? tr("Mac va ekran öçmaydi") : tr("Mac va ekran \(time(until)) gaça öçmaydi") }
    static func time(_ d: Date) -> String { d.formatted(.dateTime.hour(.twoDigits(amPM: .abbreviated)).minute(.twoDigits).locale(Format.locale)) }
    // MARK: Questions before something is stopped

    static func ask(_ p: Program) -> String { tr("\(name(p)) yopilsinmi? Saqlanmagan özgarişlar bölsa, ilova ogohlantiradi.") }
    static func ask(_ l: [Listener]) -> String {
        guard l.count == 1, let one = l.first else {
            return tr("\(l.count) ta unutilgan server töxtatilsinmi? \(Format.memory(l.reduce(0) { $0 + $1.memory })) xotira böşaydi, kodga tegilmaydi.")
        }
        let what = [name(one), one.project].compactMap(\.self).joined(separator: ", ")
        let loss = one.tool == .database ? tr("Baza töxtatilsinmi? Unga ulangan saytlar işlamay qoladi.")
            : one.site.map { tr("\(what) töxtatilsinmi? \($0) oçilmay qoladi, kodga tegilmaydi.") } ?? tr("\(what) töxtatilsinmi? Uning sayti oçilmay qoladi, kodga tegilmaydi.")
        return switch one.keeper {
        case .nobody: loss
        case .macOS: tr("\(loss) Mac qayta yonganda avtomatik işga tuşadi.")
        case .another: tr("\(loss) Boşqa dastur uni qayta işga tuşirişi mumkin.")
        }
    }
    static func ask(_ part: Bench.Part, _ b: Bench) -> String {
        switch part.tool {
        case .claude: tr("\(name(b)) loyihasida Claude töxtatilsinmi? Joriy iş yakunlanmaydi, suhbat saqlanadi.")
        case .database: tr("Baza töxtatilsinmi? Unga ulangan saytlar işlamay qoladi.")
        default: tr("\(name(b)) loyihasida \(name(part.tool)) töxtatilsinmi? Joriy iş yakunlanmaydi.")
        }
    }
    static func askSleep(_ v: Vitals?) -> String {
        let s = v?.benches.reduce(0) { $0 + $1.sessions } ?? 0
        return s > 0 ? tr("Mac uyqu rejimiga ötadi. Işlayotgan \(s) ta Claude vaqtinça töxtaydi.") : tr("Mac uyqu rejimiga ötadi")
    }
    // MARK: Charts under the pointer

    static func ago(_ d: Date) -> String { secondsAgo(Int(-d.timeIntervalSinceNow)) }
    /// The one who took most of it. Nil when nobody took anything worth naming.
    static func top(_ m: Moment?, _ measure: Measure) -> Program? {
        let least: Double = switch measure { case .processor, .power: 0.05; case .memory: 0; case .disk: 500_000; case .network: 10_000 }
        return m?.busiest(by: measure.weight).first { measure.weight($0) > least }
    }
    static func froze(_ length: Double) -> String { tr("Mac \(max(1, Int(length.rounded()))) soniya qotdi") }

    static func daysAgo(_ n: Int) -> String { n <= 0 ? tr("Bugun") : n == 1 ? tr("Keça") : tr("\(n) kun oldin") }
    static func secondsAgo(_ s: Int) -> String { s < 2 ? tr("Hozir") : s < 60 ? tr("\(s) soniya oldin") : tr("\(span(Double(s))) oldin") }
}
