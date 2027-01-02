import CubeamCore
import SwiftUI

/// The words about apps in the Trash, apart from how they look.
enum LeftText {
    typealias Words = (title: String, line: String)

    /// One at a time is asked with all it left. Of several each is one row, so only what is ticked by itself can be asked about there.
    static func together(_ all: [LeftOffer]) -> [LeftOffer] {
        guard all.count > 1 else { return all }
        let some = all.filter { ($0.files?.size ?? 0) >= LeftDesk.least }
        return some.isEmpty ? Array(all.suffix(1)) : some
    }

    static func ask(_ all: [LeftOffer]) -> Words {
        guard all.count == 1, let o = all.first else { return (tr("\(all.count) ta ilova öçirildi"), tr("Ulardan \(Format.size(all.reduce(0) { $0 + ($1.files?.size ?? 0) })) fayl qoldi")) }
        // Russian has no form that fits every name, so there it says where the app is.
        return (Language.current == .uz ? "\(o.app.name) öçirildi" : tr("\(o.app.name) Savatda"), tr("Undan \(Format.size(o.size)) fayl qoldi"))
    }
    static func done(_ out: LeftOutcome) -> Words {
        (tr("\(Format.size(out.size)) köçirildi"), tr("Savat böşatilganda joy oçiladi") + (out.stayed > 0 ? "\n" + tr("\(out.stayed) tasi joyida qoldi.").trimmingCharacters(in: ["."]) : ""))
    }
    static func undone(_ back: LeftReturn) -> Words { (tr("\(Format.size(back.size)) joyiga qaytdi"), back.isPartial ? tr("Fayllarning bir qismi Savatda qoldi") : "") }
    static func returned(_ back: LeftReturn) -> Words {
        let title = back.apps.count == 1 ? tr("\(back.apps[0].name) qaytarildi") : tr("\(back.apps.count) ta ilova qaytarildi")
        return (title, back.isPartial ? tr("Fayllarning bir qismi Savatda qoldi") : tr("Fayllari ham joyiga qaytdi"))
    }
    static func staying(_ s: Staying) -> String { s.why == .work ? tr("Loyiha va hujjatlar") : s.why == .shared ? tr("Umumiy fayllar") : s.why.title.text }
}

/// Which app it was, what it left, and the answers.
struct LeftView: View {
    nonisolated static let icon = 34
    let scene: LeftScene
    @Environment(FinishedGuard.self) private var window
    @Environment(LeftGuard.self) private var left

    var body: some View {
        switch scene {
        case .ask(let all): ask(all)
        case .busy(let isBack): SmallPage(isBack ? tr("Qaytarilmoqda…") : tr("Savatga köçirilmoqda…")) { ProgressView().controlSize(.small).frame(height: 18).padding(.top, 4) }
        case .done(let out):
            let w = LeftText.done(out)
            page(w, out.apps) { SmallDeeds { SmallDeed(tr("Qaytariş"), isQuiet: true) { left.undo() } } }
        case .undone(let back): page(LeftText.undone(back), back.apps) {}
        case .returned(let back): page(LeftText.returned(back), back.apps) {}
        case .trouble(let isBack, let why): SmallPage(isBack ? tr("Qaytmadi") : tr("Savatga köçirilmadi"), why, isBad: true)
        }
    }

    private func page(_ w: LeftText.Words, _ apps: [ThrownApp], @ViewBuilder rest: () -> some View) -> some View {
        SmallPage(w.title, w.line, picture: apps.count == 1 ? picture(apps[0]) : nil, rest: rest)
    }
    private func picture(_ app: ThrownApp) -> AnyView {
        let size = CGFloat(Self.icon)
        return if let i = left.pictures[app.mark] { AnyView(Image(decorative: i, scale: 2).resizable().frame(width: size, height: size)) } else { AnyView(AppPicture(path: app.from, size: size)) }
    }

    private func ask(_ all: [LeftOffer]) -> some View {
        let chosen = window.chosen, parts = all.flatMap { [$0.files, $0.inner, $0.yours].compactMap(\.self) }, size = parts.filter { chosen.contains($0.item) }.reduce(0) { $0 + $1.size }
        let isPlain = all.count == 1 && all[0].inner == nil && all[0].yours == nil && all[0].staying.isEmpty
        return page(LeftText.ask(all), all.map(\.app)) {
            if !isPlain { OfferRows(count: all.count == 1 ? parts.count + all[0].staying.count : all.count) { rows(all) } }
            SmallDeeds {
                SmallDeed(isPlain ? tr("Savatga köçiriş") : tr("Savatga köçiriş · \(Format.size(size))")) { left.yes() }.disabled(size == 0)
                SmallDeed(tr("Qoldiriş"), isQuiet: true) { left.keep() }
            }
            WordLink(tr("Boşqa taklif qilinmasin")) { left.never() }.frame(maxWidth: .infinity).padding(.top, 10)
        }
    }
    @ViewBuilder private func rows(_ all: [LeftOffer]) -> some View {
        if all.count == 1, let o = all.first {
            if let f = o.files { row(f, tr("Vaqtinça fayl va sozlamalar"), tr("\(f.places) ta joyda")) }
            if let i = o.inner { row(i, tr("Içki maʼlumoti"), tr("Kiriş, yozişmalar, tarix")) }
            if let y = o.yours { row(y, tr("Loyiha va hujjatlar"), tr("Sizniki bölişi mumkin")) }
            ForEach(o.staying, id: \.why) { s in OfferRow(isLocked: true, name: LeftText.staying(s), detail: tr("Joyida qoladi"), size: s.size) }
        } else {
            ForEach(all) { o in if let f = o.files { row(f, o.app.name, tr("\(f.places) ta joyda")) } }
        }
    }
    private func row(_ p: LeftOffer.Part, _ name: String, _ detail: String) -> some View {
        OfferRow(isOn: window.chosen.contains(p.item), name: name, detail: detail, size: p.size) { if window.chosen.remove(p.item) == nil { window.chosen.insert(p.item) } }
    }
}
