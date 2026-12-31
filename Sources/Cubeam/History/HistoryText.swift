import CubeamCore
import Foundation

/// Everything the history says, in one place. The menu bar and the notice use the same words.
enum HistoryText {
    // MARK: Days

    private static func date(_ day: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: day - DiskHistory.day(), to: .now) ?? .now
    }
    private static func weekday(_ day: Int) -> Int { Calendar.current.component(.weekday, from: date(day)) }
    static func short(_ day: Int) -> String { date(day).formatted(.dateTime.day().month(.wide).locale(Format.locale)) }

    /// "Seşanba kuni", as a sentence begins.
    static func onDay(_ day: Int, today: Int = DiskHistory.day()) -> String {
        switch today - day {
        case 0: return tr("Bugun")
        case 1: return tr("Keça")
        case 2...6:
            return switch weekday(day) {
            case 1: tr("Yakşanba kuni")
            case 2: tr("Duşanba kuni")
            case 3: tr("Seşanba kuni")
            case 4: tr("Çorşanba kuni")
            case 5: tr("Payşanba kuni")
            case 6: tr("Juma kuni")
            default: tr("Şanba kuni")
            }
        default: return tr("\(short(day)) kuni")
        }
    }
    /// "seşanba, 22-dekabr"
    static func name(_ day: Int, today: Int = DiskHistory.day()) -> String {
        if day == today { return tr("bugun, \(short(day))") }
        let w = switch weekday(day) {
        case 1: tr("yakşanba")
        case 2: tr("duşanba")
        case 3: tr("seşanba")
        case 4: tr("çorşanba")
        case 5: tr("payşanba")
        case 6: tr("juma")
        default: tr("şanba")
        }
        return "\(w), \(short(day))"
    }

    // MARK: Owners

    static func name(_ o: DiskOwner) -> String {
        switch o {
        case .program(let name): name
        case .place(let path): folder(path)
        case .worktrees: tr("Loyiha nusxalari")
        case .backups: tr("iPhone nusxalari")
        case .photos: tr("Fotolar")
        case .mail: tr("Mail")
        case .messages: tr("Messages")
        case .trash: tr("Savat")
        case .temporary: tr("Vaqtinça fayllar")
        case .swap: tr("Xotiraga siğmagani")
        case .shared: tr("Umumiy nusxalar")
        case .system: tr("macOS va boşqalar")
        case .small: tr("Kiçik fayllar")
        case .unknown: tr("Aniqlanmagan")
        }
    }
    private static func folder(_ path: String) -> String {
        path == "~" ? tr("Uy papkasi") : path.split(separator: "/").last.map(String.init) ?? path
    }
    /// What an owner without a name of its own is, for those who meet it the first time.
    static func about(_ o: DiskOwner) -> String? {
        switch o {
        case .worktrees: tr("AI agentlar oçgan nusxalar")
        case .swap: tr("Xotiradan diskka köçirilgan qism")
        case .shared: tr("Bir neça nusxa uçun umumiy joy")
        case .system: tr("Yangilanişlar, xizmat fayllari va himoyalangan papkalar")
        case .small: tr("Har biri 20 MB dan kiçik özgarişlar")
        case .unknown: tr("Faqat böş joyda körindi, egasi aniqlanmadi")
        default: nil
        }
    }

    // MARK: The answer

    /// A day that was only traced says what was written then and is still here, not how much the disk grew.
    static func headline(_ a: DiskAnswer, isTraced: Bool) -> String {
        switch a {
        case .day(let day, .program(let name), let bytes):
            let when = onDay(day), much = Format.size(bytes)
            return isTraced ? tr("\(when) \(name) \(much) yozgan") : tr("\(when) \(name) \(much) joy egalladi")
        case .day(let day, let owner, let bytes):
            return tr("\(onDay(day)) \(Format.size(bytes)) qöşildi: \(name(owner))")
        case .slowly(let owner, let bytes, let days):
            return tr("Oxirgi \(days) kunda \(Format.size(bytes)) qöşildi: \(name(owner))")
        case .together(let bytes, let day?, _): return tr("\(onDay(day)) \(Format.size(bytes)) qöşildi, turli joylarga")
        case .together(let bytes, nil, let days): return tr("Oxirgi \(days) kunda \(Format.size(bytes)) qöşildi, turli joylarga")
        case .quiet: return tr("Oxirgi kunlarda disk sezilarli tölmadi")
        }
    }

    /// What has happened comes first, everywhere. When the disk is full is a guess: it is rounded, stands under its condition, and is left out while the days are too few.
    static func story(_ f: DiskHistory.Forecast) -> String {
        switch f {
        case .learning(let d): tr("Disk qaçon tölişi haqidagi maʼlumotni yiğiş uçun yana kamida \(max(1, d)) kunlik kuzatuv talab qilinadi.")
        case .steady: tr("Şu surʼatda disk kamida bir yil tölmaydi.")
        case .grows(let pace, _): fact(pace) + "."
        case .fills(let days, let pace): fact(pace) + ". " + guess(days) + "."
        }
    }
    static func fact(_ p: DiskHistory.Pace) -> String {
        p.isWhole ? tr("Oxirgi \(p.days) kunda \(Format.size(p.bytes)) joy egallandi") : tr("Kuniga örtaça \(Format.size(p.perDay)) joy egallanmoqda")
    }
    static func guess(_ days: Int) -> String {
        switch days {
        case ..<1: tr("Şu surʼatda disk bugun töladi")
        case ..<5: tr("Şu surʼatda disk taxminan \(days) kunda töladi")
        case ..<11: tr("Şu surʼatda disk taxminan bir haftada töladi")
        case ..<60: tr("Şu surʼatda disk taxminan \((days + 3) / 7) haftada töladi")
        default: tr("Şu surʼatda disk taxminan \((days + 15) / 30) oyda töladi")
        }
    }
    static var beam: String { tr("Şu surʼatda disk töladi") }

    /// A day for the ear, without a sum of nothing.
    static func spoken(_ c: Ribbon.Column) -> String {
        name(c.day) + ": " + [c.added > 0 || c.removed == 0 ? added(c.added) : nil, c.removed > 0 ? removed(c.removed) : nil].compactMap(\.self).joined(separator: ", ")
    }
    static func added(_ bytes: Int64) -> String { "+" + Format.size(bytes) }
    static func removed(_ bytes: Int64) -> String { "−" + Format.size(bytes) }

    static var lastMonth: String { tr("Oxirgi \(Ribbon.days) kun") }
    static var all: String { tr("Hamma kunlar") }
    static var nothing: String { tr("Bu kuni katta özgariş aniqlanmadi") }
    static func most(on day: Int) -> String { tr("eng köpi \(short(day)) kuni") }
    static func traced(until day: Int) -> String {
        tr("\(short(day))gaça bölgan maʼlumot fayllar sanasi böyiça tiklangan. Öçirilgan fayllar hisobga olinmagan")
    }
    static func restored(until day: Int) -> String { tr("\(short(day))gaça tiklangan") }
}

extension String {
    /// A day's name opens a heading with a capital letter and stays small inside a sentence.
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
