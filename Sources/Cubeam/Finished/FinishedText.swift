import CubeamCore
import Foundation

/// The words of every question and answer about finished worktrees, apart from how they look.
enum FinishedText {
    typealias Words = (title: String, line: String)

    static func room(_ word: RoomRule.Word, free: Int64, _ o: RoomOffer, chosen: Set<String>, withCaches: Bool, isList: Bool) -> (title: String, line: String, freed: Int64) {
        let freed = o.freed(chosen, withCaches: withCaches), after = Format.size(free + freed), n = chosen.count, hasCaches = withCaches && !o.caches.isEmpty
        if case .fast(let lost) = word, !isList {
            let room = Format.size(freed)
            let offer = n == 0 ? tr("Qayta yaratiladigan keş \(room).") : hasCaches ? tr("Tugagan \(n) ta worktree va keş \(room).") : tr("Tugagan \(n) ta worktree \(room).")
            return (tr("Joy tez kamayyapti"), tr("\(Format.size(free)) qoldi, oxirgi soatda \(Format.size(lost)) ketdi.") + "\n" + offer, freed)
        }
        let line = isList ? tr("Belgilangani öçsa, \(after) böladi")
            : n == 0 ? tr("Qayta yaratiladigan keş öçsa, \(after) böladi")
            : hasCaches ? tr("\(n) ta worktree va qayta yaratiladigan keş öçsa, \(after) böladi")
            : tr("Tugagan \(n) ta worktree öçirilsa, \(after) böladi")
        return (tr("\(Format.size(free)) joy qoldi"), line, freed)
    }

    static func ask(_ works: [FinishedWork]) -> Words {
        guard works.count == 1, let w = works.first else { return (tr("\(works.count) ta iş yakunlandi"), tr("PRʼlari yuborildi. Worktreeʼlarini öçiriş mumkin.")) }
        let isMerged = w.stage == .merged, room = w.size.map { (isMerged ? " " : "\n") + tr("\(Format.size($0)) böşaydi.") } ?? ""
        return (isMerged ? tr("\(w.name) merge böldi") : tr("\(w.name) işi yakunlandi"), (isMerged ? tr("Worktreeʼni öçiriş mumkin.") : tr("PR yuborildi. Worktreeʼni öçiriş mumkin.")) + room)
    }

    static func onlyHere(_ w: FinishedWork) -> Words {
        let first = w.onlyHere.first, n = w.onlyHere.count, size = Format.size(w.onlyHere.reduce(0) { $0 + $1.size }), name = ((first?.path ?? "") as NSString).lastPathComponent
        let what = n > 1 ? tr("\(w.name) içidagi \(name) va yana \(n - 1) tasi, \(size).") : tr("\(w.name) içidagi \(name), \(size).")
        return (n > 1 ? tr("\(n) ta narsa faqat şu yerda") : first?.isFolder == true ? tr("Bitta papka faqat şu yerda") : tr("Bitta fayl faqat şu yerda"), what + "\n" + tr("Gitʼda ham, boşqa joyda ham yöq."))
    }

    /// The figures are measured after the erasing. Space that macOS still holds is never called free.
    static func done(_ out: FinishedOutcome) -> Words {
        let n = out.gone.count
        var lines: [String] = []
        // Everything in them was shared with others, or they were next to empty.
        if n > 0, out.erased < 1_000_000 { return (tr("\(n) ta worktree öçdi"), tr("Branch va PRʼlar joyida.")) }
        if out.hasMadeRoom {
            let room = Format.size(out.gained)
            lines.append(n == 0 ? tr("Keş öçdi, \(room) böşadi.") : out.caches > 0 ? tr("\(n) ta worktree va keş öçdi, \(room) böşadi.") : tr("\(n) ta worktree öçdi, \(room) böşadi."))
            if n > 0 { lines.append(tr("Branch va PRʼlar joyida.")) }
        } else { lines.append(out.isHeld ? tr("Joyi hali böşamadi: Time Machine nusxasi uni bir kungaça uşlab turadi") : tr("macOS bu joyni hali böş deb hisoblamayapti")) }
        if !out.failed.isEmpty { lines.append(tr("\(out.failed.count) tasi joyida qoldi.")) }
        return (out.hasMadeRoom ? tr("Endi \(Format.size(out.after)) böş") : tr("\(Format.size(out.erased)) öçdi"), lines.joined(separator: "\n"))
    }

    /// Files are spoken of only when some were kept: one that was erased as being nowhere else does not come back.
    static func back(_ names: [String], withFiles: Bool) -> Words {
        (names.count == 1 ? tr("\(names[0]) qaytdi") : tr("\(names.count) ta worktree qaytdi"), withFiles ? tr("Öz joyida turibdi, saqlangan fayllari ham") : tr("Öz joyida turibdi"))
    }

    // MARK: One worktree

    /// "PR #128 · merge bölgan"
    static func state(_ w: FinishedWork) -> String {
        let word = w.stage == .merged ? tr("merge bölgan") : tr("yuborilgan")
        return w.pull.map { "PR #\($0.number) · \(word)" } ?? word
    }
    static func why(_ w: FinishedWork) -> String {
        switch w.stay {
        case .working: tr("Agent hozir işlayapti")
        case .locked: tr("Git uni qulflagan")
        case .launched(let name): tr("macOS tomonidan işlatiladi: \(name)")
        case .unsaved(let n): tr("\(n) ta fayl saqlanmagan")
        case .onlyCommits(let n): tr("\(n) ta commit faqat şu yerda")
        case .unfinishedMerge: tr("Merge yarim yölda")
        case .nested: tr("Içida boşqa loyiha bor")
        case .unreadable: tr("Öqib bölmadi")
        case .noPull: tr("PR hali yuborilmagan")
        case nil: w.onlyHere.isEmpty ? tr("Hozirgina işlatilgan") : tr("\(w.onlyHere.count) ta fayl faqat şu yerda")
        }
    }
    /// "npm, Xcode, Gradle"
    static func names(_ caches: [CleanItem]) -> String {
        var out: [String] = []
        for c in caches {
            let n = c.group == "Xcode" ? "Xcode" : c.name
            if !out.contains(n) { out.append(n) }
        }
        return out.count > 3 ? out.prefix(3).joined(separator: ", ") + "…" : out.joined(separator: ", ")
    }
}
