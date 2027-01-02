import CubeamCore
import Foundation

/// Cubeam's own answers, put into words. The first line is the answer itself, the second what it rests on.
@MainActor extension Finding {
    /// `isTraced`: the day it tells of was only put together from the dates of files.
    func plan(isTraced: Bool = false) -> Plan {
        var p = Plan(answer: "")
        p.isOwn = true
        write(&p, isTraced)
        p.bars = lines
        p.eater = eater.map { .init(name: name($0.label), figure: figure($0.amount), share: 1) }
        if let act { p.steps.append(step(act, p.steps.count)) }
        p.followups = next.map(\.text)
        return p
    }

    private func write(_ p: inout Plan, _ isTraced: Bool) {
        switch kind {
        case .slow(let d, let restart):
            p.answer = d.cause == .fine ? tr("Sekinlaşiş sababi aniqlanmadi") : BarText.title(d, vitals?.memory)
            p.detail = d.cause == .fine ? tr("Sababni aniqlaş uçun Mac sekinlaşgan paytda tekşiriş kerak.") : BarText.line(d, vitals)
            // The line names the heaviest one, and so do the bars.
            if case .memory = d.cause { p.detail = tr("Xotira yetarli emas. Maʼlumotning bir qismi diskka köçirilmoqda.") }
            if case .processor = d.cause, d.culprit != nil {
                if case .look(let b) = d.step { p.detail = tr("Şundan \(BarText.percent(b.cpu / cores)) «\(BarText.name(b))» içida. ") + tr("Yakunlanişini kutiş yoki uni töxtatiş kerak.") }
                else if act != nil { p.detail = tr("Eng köp yuklama berayotgan ilovani yopiş kerak.") }
                else { p.detail = tr("Yakunlanişini kutiş yoki uni töxtatiş kerak.") }
            }
            if let restart { p.detail += (p.detail.isEmpty ? "" : " ") + tr("Mac \(restart) kundan beri öçirilmagan. Qayta işga tuşirilganda band xotira böşaydi.") }
            p.barsTitle = weighsMemory ? tr("Eng köp xotira egallaganlar") : tr("Protsessorni eng köp band qilayotganlar")
        case .heat(let d, let chip):
            let t = chip.map(BarText.degrees)
            p.answer = d.cause == .heat ? tr("Mac qizib ketgan") : chip.map { $0 < 80 } ?? false ? tr("Harorat meʼyorda: çip \(t ?? "")") : tr("Harorat Mac tezligiga taʼsir qilmayapti")
            p.detail = [d.cause == .heat || (chip ?? 0) >= 80 ? t.map { tr("Çip harorati \($0).") } : nil, d.cause == .heat ? tr("Mac soviguniça uning tezligi pasaytiriladi.") : nil].compactMap(\.self).joined(separator: " ")
            p.barsTitle = tr("Protsessorni eng köp band qilayotganlar")
        case .battery(let b?):
            p.answer = "\(b.charge)%, \(BarText.battery(b).lowercasedFirst)"
            p.detail = b.isPluggedIn || bars.isEmpty ? "" : tr("Bu ilovalar yopilsa, zaryad uzoqroq yetadi.")
            p.barsTitle = tr("Eng köp quvvat sarflayotganlar")
        case .battery(nil):
            p.answer = tr("Bu Macʼda batareya yöq")
        case .internet:
            p.answer = tr("Internet tezligini ölçaş kerak")
            p.detail = tr("Menyu qatoridagi Cubeam panelida «Internet» bölimini tanlang. Tezlik past bölsa, sabab tarmoqda.")
        case .room(let d, let f):
            p.answer = tr("\(Format.size(d.free)) böş")
            p.detail = tr("Disk hajmi \(Format.size(d.total)).") + " " + HistoryText.story(f)
        case .grew(let a):
            p.answer = HistoryText.headline(a, isTraced: isTraced)
            p.barsTitle = bars.isEmpty ? "" : { if case .slowly(_, _, let d) = a { tr("Oxirgi \(d) kunda qöşilgani") } else { tr("Oxirgi \(7) kunda qöşilgani") } }()
        case .holders(let system):
            p.answer = bars.first.map { tr("Eng köpi: \(name($0.label)), \(figure($0.amount))") } ?? ""
            if system > 0 { p.detail = tr("macOS va himoyalangan papkalar hajmi \(Format.size(system)).") }
        case .much(let who, let size, let grown):
            p.answer = "\(name(who)): \(Format.size(size))"
            p.detail = grown >= 200_000_000 ? tr("Oxirgi 7 kunda \(Format.size(grown)) qöşildi.") : grown <= -200_000_000 ? tr("Oxirgi 7 kunda \(Format.size(-grown)) kamaydi.") : ""
        case .enough(let goal, let free):
            p.goal = goal
            p.answer = tr("Joy yetarli: \(Format.size(free)) böş")
            p.detail = tr("\(Format.size(goal.want)) işlatilgandan keyin \(Format.size(free - goal.want)) böş qoladi.")
        case .frees(let goal, let free, let safe, let look): room(&p, goal, free, safe, look)
        case .may(let j, let called, let size): judge(&p, j, called, size)
        case .whose(let a, let called, let share, _): tell(&p, a, called, share)
        case .shelf(_, let size):
            p.answer = tr("Papka bir neça ilovaga tegişli")
            p.detail = size > 0 ? tr("Faqat quyidagi qismini öçiriş mumkin.") : tr("Uni öçiriş mumkin emas.")
            if !safe.isEmpty { p.steps = [clean(0, Reason.caches.title.text, tr("Kerak bölganda qayta yaratiladi."), safe)] }
        case .which(let called, let paths):
            p.isUnsure = true
            p.answer = tr("«\(called)» nomli \(paths.count) ta papka aniqlandi")
            p.detail = tr("Keraklisini tanlang.")
        case .trash(let bin):
            guard bin?.isEmpty != true else { p.answer = tr("Savat böş"); break }
            p.answer = tr("Savatni böşatiş mumkin")
            p.detail = [bin.flatMap { $0.size > 0 ? tr("Savatdagi fayllar hajmi \(Format.size($0.size)).") : nil }, tr("Savatdan öçirilgan fayllarni qayta tiklab bölmaydi.")].compactMap(\.self).joined(separator: " ")
        case .apps(let n, let size):
            p.answer = n > 0 ? tr("\(n) ta ilova uzoq vaqt oçilmagan: \(Format.size(size))") : tr("Işlatilmaydigan ilovalar yöq")
            p.detail = n > 0 ? tr("Oxirgi oçilgan sana böyiça aniqlandi.") : ""
            p.barsTitle = n > 0 ? "" : tr("Eng katta ilovalar")
            if n > 0 { p.steps = [clean(0, tr("Uzoq vaqt oçilmagan"), tr("Maʼlumotlari bilan birga öçiriladi. Ilovani qayta örnatiş mumkin."), look)] }
        case .projects(let n, let size):
            p.answer = n > 0 ? tr("\(n) ta tugagan loyiha nusxasi: \(Format.size(size))") : tr("Tugagan loyiha nusxasi yöq")
            if n > 0 { p.steps = [clean(0, tr("Tugagan işlar"), Reason.finished.why.text, safe)] }
        case .copies(let sets, let extra):
            p.answer = sets > 0 ? tr("\(sets) ta fayl bir neça marta saqlangan: \(Format.size(extra))") : tr("Bir xil fayllar qidirilmagan")
            p.detail = sets > 0 ? tr("Har biridan bitta nusxa saqlanadi.") : tr("Qidiruv “Bir xil fayllar” bölimida boşlanadi.")
        case .files(let n, let size):
            p.answer = n > 0 ? tr("\(n) ta katta fayl: \(Format.size(size))") : tr("Katta fayllar aniqlanmadi")
        case .hello:
            p.answer = tr("Mac haqida savolingizni yozing")
        case .thanks:
            p.answer = tr("Marhamat")
        case .abilities:
            p.answer = tr("Mac haqida savolingizni yozing")
            p.detail = tr("Egallangan joy, sekinlaşiş sababi va keraksiz fayllar aniqlanadi.")
        case .unread:
            p.answer = tr("Javob uçun avval diskni tekşiriş kerak")
            p.isUnsure = true
        case .notFound(let name):
            p.answer = tr("“\(name)” topilmadi")
            p.detail = tr("Nomini tekşiring yoki “Disk orbitasi” sahifasidan izlang.")
            p.isUnsure = true
        case .unclear:
            p.answer = tr("Savol tuşunilmadi")
            p.detail = tr("Fayl, papka yoki ilova nomini aniq yozing.")
            p.isUnsure = true
        }
    }

    private func room(_ p: inout Plan, _ goal: RoomGoal?, _ free: Int64, _ safe: Int64, _ look: Int64) {
        let all = safe + look
        if let goal {
            p.goal = goal
            p.isForGood = true
            p.sum = .words
            // What needs no thought is ticked from the start.
            p.answer = p.head(free, ticked: safe, of: all)
        } else {
            p.answer = all > 0 ? tr("\(Format.size(safe > 0 ? safe : look)) böşaşi mumkin") : tr("Keraksiz fayllar aniqlanmadi")
            p.detail = safe > 0 && look > 0 ? tr("Yana \(Format.size(look)) fayl orasidan tanlaş mumkin.") : ""
        }
        if let behind { p.detail += (p.detail.isEmpty ? "" : " ") + tr("\(behind.name) yopilsa, yana \(Format.size(behind.size)) böşaydi.") }
        if !self.safe.isEmpty { p.steps.append(clean(0, tr("Bexatar fayllar"), tr("Qayta yaratiladi yoki serverda saqlangan."), self.safe)) }
        // A few decisions stand each for itself, with what speaks for it. More than that is a list.
        if goal != nil, (1...4).contains(choices.count) {
            for c in choices { p.steps.append(clean(p.steps.count, c.items[0].fullName, Self.why(c), c.items)) }
        } else if !self.look.isEmpty {
            p.steps.append(clean(p.steps.count, tr("Tanlanadigan fayllar"), tr("Uzoq vaqt oçilmagan. Öçiriladiganlarini tanlang."), self.look))
        }
        if !others.isEmpty { p.steps.append(Self.instead(p.steps.count, others)) }
    }
    static func instead(_ id: Int, _ items: [CleanItem]) -> Plan.Step { .init(id: id, kind: .clean(items), title: tr("Boşqa variantlar"), isExtra: true) }
    /// What speaks for letting it go, or what to think of before.
    private static func why(_ c: Choice) -> String {
        if c.items[0].isTakeout { return tr("Googleʼdan yuklab olingan nusxa. Asli Google hisobida bölişi mumkin.") }
        if c.reason == .halfYear || c.reason == .month { return tr("Maʼlumotlari bilan birga öçiriladi. Ilovani qayta örnatiş mumkin.") }
        return c.reason.map { $0.why.text + "." } ?? tr("Katta hajmli, uzoq vaqt oçilmagan.")
    }

    private func judge(_ p: inout Plan, _ j: Judgement, _ called: String, _ size: Int64) {
        let much = Format.size(size)
        switch j {
        case .yes(let r):
            p.answer = tr("Öçiriş mumkin. \(much) böşaydi")
            p.detail = r.why.text + "."
        case .careful(let r):
            p.answer = tr("Öçirişdan oldin körib çiqiş kerak: \(much)")
            p.detail = r.why.text + "."
        case .noted(let note):
            p.answer = tr("Öçirişdan oldin körib çiqiş kerak: \(much)")
            p.detail = note.text + "."
        case .app(let opened):
            p.answer = tr("Işlatilmasa, öçiriş mumkin: \(much)")
            p.detail = Format.ago(opened).map { tr("Oxirgi marta \($0) oçilgan.") } ?? tr("Oxirgi oçilgan sana aniqlanmadi.")
            p.detail += " " + tr("Ilova maʼlumotlari ham öçiriladi.")
        case .no(let why):
            p.answer = tr("Hozir öçirib bölmaydi")
            p.detail = why.text.isEmpty ? tr("Işlatilmoqda yoki macOS tomonidan himoyalangan.") : why.text + "."
        case .system:
            p.answer = tr("Öçiriş mumkin emas")
            p.detail = tr("«\(called)» macOS uçun zarur. Öçirilsa, Mac yoki ilovalar işlamay qolişi mumkin.")
        case .yours(let used):
            p.isUnsure = true
            p.answer = tr("Şaxsiy fayllar aniqlandi")
            p.detail = [size > 0 ? tr("«\(called)» \(much) joy egallagan.") : nil, Format.ago(used).map { tr("Oxirgi marta \($0) oçilgan.") }, tr("Öçiriş uçun tasdiq kerak.")].compactMap(\.self).joined(separator: " ")
        case .backup:
            p.isUnsure = true
            p.answer = tr("Bu zaxira nusxa: \(much)")
            p.detail = tr("Yagona nusxa bölişi mumkin, şuning uçun öçiriş taklif qilinmaydi.")
        case .nameless:
            p.isUnsure = true
            p.answer = tr("Papka aniqlanmadi")
            p.detail = tr("Nomini yozing yoki papkani tanlang.")
        }
        // Its own name stands on the row, so the step does not say it again.
        let all = safe + look, title = all.count == 1 || all.contains { if case .application = $0.kind { true } else { false } } ? called : all.first.map { Reason.of($0)?.title.text ?? $0.group.text } ?? called
        if !safe.isEmpty { p.steps = [clean(0, title, "", safe)] }
        if !look.isEmpty { p.steps = [clean(0, title, "", look)] }
    }

    /// Whose it is and whether it may go, in one breath; under it, what proved it.
    private func tell(_ p: inout Plan, _ a: OriginAnswer, _ called: String, _ share: Share) {
        var proof: [String] = []
        // One that settles it is enough. A name that is only alike wants a second.
        for r in a.proof where proof.count < (a.proof[0].settles ? 1 : 2) && !proof.contains(r.words.text) { proof.append(r.words.text) }
        var why: [String] = proof.isEmpty ? [] : [proof.joined(separator: ", ").lowercasedAfterFirst + "."]
        switch (a.whose, share) {
        case (.app(let n), .whole): p.answer = tr("\(n) dasturiga tegişli, öçiriş mumkin"); why.append(tr("Kerak bölganda qayta yaratiladi."))
        case (.app(let n), .some): p.answer = tr("\(n) dasturiga tegişli, bir qismini öçiriş mumkin"); why.append(tr("Kerak bölganda qayta yaratiladi."))
        case (.app(let n), .closed): p.answer = tr("\(n) dasturiga tegişli, dastur oçiq"); why.append(tr("Avval ilovani yopiş kerak."))
        case (.app(let n), .none): p.answer = tr("\(n) dasturiga tegişli, öçiriş mumkin emas"); why.append(tr("Ilova işlaşi uçun zarur."))
        case (.gone(let n), .whole): p.answer = tr("\(n) dasturidan qolgan, öçiriş mumkin"); why.append(tr("Ilova bu Macʼda örnatilmagan."))
        case (.gone(let n), .some): p.answer = tr("\(n) dasturidan qolgan, bir qismini öçiriş mumkin"); why.append(tr("Ilova bu Macʼda örnatilmagan."))
        case (.gone(let n), _): p.answer = tr("\(n) dasturidan qolgan, öçiriş mumkin emas"); why.append(tr("Içida şaxsiy fayllar bölişi mumkin."))
        case (.shared(let all), _): p.answer = tr("Bir neça ilovaga tegişli, öçiriş mumkin emas"); why = [all.prefix(4).joined(separator: ", ") + "."]
        case (.macOS, _): p.answer = tr("macOS uçun zarur, öçiriş mumkin emas"); why = [tr("Öçirilsa, Mac yoki ilovalar işlamay qolişi mumkin.")]
        case (.person, .none): p.answer = tr("Şaxsiy fayllar aniqlandi"); why = [tr("Öçiriş uçun tasdiq kerak.")]
        case (.person, _): p.answer = tr("Şaxsiy fayllar aniqlandi"); why = [tr("Faqat quyidagi qismini öçiriş mumkin.")]
        case (.tool(let n), .whole(let r)): p.answer = tr("«\(n)» dasturiga tegişli, öçiriş mumkin"); why = [r.map { $0.why.text + "." } ?? ""]
        case (.tool(let n), .some): p.answer = tr("«\(n)» dasturiga tegişli"); why = [tr("Faqat quyidagi qismini öçiriş mumkin.")]
        case (.tool(let n), _): p.answer = tr("«\(n)» dasturiga tegişli"); why = [tr("Terminal dasturi. Öçiriş mumkinligi tasdiqlanmadi.")]; p.isUnsure = true
        case (.unknown, .whole(let r)): p.answer = tr("Egasi aniqlanmadi, öçiriş mumkin"); why = [r.map { $0.why.text + "." } ?? ""]
        case (.unknown, .some): p.answer = tr("Egasi aniqlanmadi"); why = [tr("Faqat quyidagi qismini öçiriş mumkin.")]
        case (.unknown(let maybe), _):
            p.isUnsure = true
            p.answer = tr("Papka qaysi dasturga tegişli ekani aniqlanmadi")
            why = maybe.map { [tr("\($0) dasturiga tegişli bölişi mumkin, lekin bu tasdiqlanmadi.")] } ?? []
        }
        p.detail = why.filter { !$0.isEmpty }.joined(separator: " ")
        // What goes says its size on the row, under the name of the folder.
        let all = safe + look
        if !all.isEmpty { p.steps = [clean(0, called, "", all)] }
    }

    // MARK: Pieces

    private func clean(_ id: Int, _ title: String, _ why: String, _ items: [CleanItem]) -> Plan.Step { .init(id: id, kind: .clean(items), title: title, why: why) }
    private func step(_ a: Act, _ id: Int) -> Plan.Step {
        switch a {
        case .quit(let p): return .init(id: id, kind: .quit([p]), title: tr("\(BarText.name(p))ʼni yopiş"))
        case .stop(let l): return .init(id: id, kind: .stop(l), title: tr("Serverni töxtatiş"))
        case .pick: return .init(id: id, kind: .pick, title: tr("Papkani körsatiş"))
        case .open(let place):
            let title = switch place {
            case "map": tr("Xaritada köriş")
            case "history": tr("Tarixni köriş")
            case "copies": tr("Nusxalarni köriş")
            case "apps": tr("Ilovalarni köriş")
            case "large": tr("Fayllarni köriş")
            case "agents": tr("Loyihalarni köriş")
            default: tr("Tozalaşga ötiş")
            }
            return .init(id: id, kind: .open(place), title: title)
        }
    }

    private var weighsMemory: Bool { if case .memory? = bars.first?.amount { true } else { false } }
    /// Where there are rows to tick, they say it already.
    private var lines: [Plan.Bar] {
        guard safe.isEmpty, look.isEmpty, bars.count > 1 || (kindShowsOne && !bars.isEmpty) else { return [] }
        let most = max(1e-9, bars.map(\.amount.weight).max() ?? 1)
        return bars.map { .init(name: name($0.label), figure: figure($0.amount), share: $0.amount.weight / most) }
    }
    private var kindShowsOne: Bool { switch kind { case .grew, .slow, .heat, .battery: true; default: false } }
    private func name(_ l: Bar.Label) -> String { switch l { case .owner(let o): HistoryText.name(o); case .program(let p): BarText.name(p); case .name(let n): n } }
    private var cores: Double { Double(max(1, vitals?.load.cores.count ?? 1)) }
    private func figure(_ a: Bar.Amount) -> String {
        switch a {
        case .size(let b): Format.size(b)
        case .grown(let b): HistoryText.added(b)
        case .memory(let b): Format.memory(b)
        // Of the whole processor, as in the panel: nobody knows what 410% means.
        case .cores(let c): BarText.percent(c / cores)
        case .watts(let w): BarText.watts(w)
        }
    }
}

extension Plan {
    /// Neither Cubeam nor anyone it can ask knows this.
    @MainActor static func unknown() -> Plan {
        var p = Plan(answer: tr("Bu savolga javob yöq"))
        p.detail = tr("Bunday savollar uçun AI kaliti kerak.")
        p.isOwn = true
        p.isUnsure = true
        p.followups = Finding.examples.prefix(2).map(\.text)
        return p
    }
}

private extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
    /// Two proofs in one sentence.
    var lowercasedAfterFirst: String { split(separator: ", ", maxSplits: 1).enumerated().map { $0 == 0 ? String($1) : String($1).lowercasedFirst }.joined(separator: ", ") }
}

extension OriginTrace.Reason {
    /// Nobody else would have it.
    var settles: Bool {
        switch self {
        case .innerName, .partName, .siblingName, .helperName, .longerName, .container, .declared, .samePackage, .signedPart, .teamInside, .runsFrom, .crashReport: true
        default: false
        }
    }
    /// What told it, for somebody who never heard of inner names and signatures.
    var words: Phrase {
        switch self {
        case .runsFrom, .lastRunBy: "Ilova şu yerdan işlagan"
        case .innerName, .partName, .siblingName, .helperName, .longerName: "Papka ilovaning içki nomi bilan atalgan"
        case .crashReport: "Bu uning xato hisoboti"
        case .container: "macOS bu papkani unga açgan"
        case .declared: "Ilova bu papkani öziniki deb körsatgan"
        case .launches: "Bu fayl uni işga tuşiradi"
        case .onlyServes: "Faqat unga xizmat qiladi"
        case .samePackage: "U bilan birga örnatilgan"
        case .signedPart: "Içida uning imzosi bor"
        case .teamInside: "Içida uni çiqargan kompaniyaning imzosi bor"
        case .namedInside: "Içida uning nomi yozilgan"
        case .saysAddress: "Içida uning manzili yozilgan"
        case .partsAgree: "Içidagi hamma narsa uniki"
        case .mark, .agent, .markAgainst: "Fayllarida macOS qöygan belgi şu ilovaniki"
        case .sameName, .nameAndVersion: "Nomi ilovaning nomi bilan bir xil"
        case .likeName: "Nomi ilovaning nomiga öxşaydi"
        case .makerName, .sameMaker: "Uni çiqargan kompaniyaning nomi bilan atalgan"
        case .speaksPlace, .speaksName: "Ilovaning özida şu papka yozilgan"
        case .listed: "Oçiq röyxatda bu papka şu ilovaniki deb yozilgan"
        case .openNow: "Ilova uni hozir işlatmoqda"
        case .workedTogether: "Ilova işlagan paytlarda özgargan"
        case .inItsFolder: "Ilovaning papkasi içida joylaşgan"
        case .cameAlong: "Ilova bilan birga paydo bölgan"
        }
    }
}
