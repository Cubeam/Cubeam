import Foundation
import Testing
@testable import CubeamCore

struct WishTests {
    @Test(arguments: WishPhrases.rows)
    func hearsWhatPeopleMean(_ row: WishPhrases.Row) {
        #expect(Wish.of(row.sentence) == row.wish)
    }
    @Test func theRightOneAnswers() {
        let disk = DiskSpace(total: 995_000_000_000, free: 74_000_000_000)
        var before: Wish?, followsAI = false
        for t in WishPhrases.trial {
            let goesOn = t.sentence.hasPrefix("+"), q = goesOn ? String(t.sentence.dropFirst()) : t.sentence
            if !goesOn { (before, followsAI) = (nil, false) }
            let wish = Wish.of(q)?.after(before, q)
            #expect(wish == t.wish && Wish.isDeep(q, wish, disk: disk, followsAI: followsAI) == t.goesToAI, "\(q): \(String(describing: wish))")
            (before, followsAI) = (wish, t.goesToAI)
        }
    }
    @Test func growthIsToldOnlyWhereItMatters() {
        for q in ["Disk nega to'lyapti, nima qilsam bu qaytarilmaydi?", "Joy qayerga ketdi?", "why is my mac so full i only have a few apps", "disk yana to'lib qoldi", "qanday qilsam disk qaytib to'lmaydi", "почему диск опять заполнился", "Disk to'ldi"] { #expect(Wish.isAboutGrowth(q), "\(q)") }
        for q in ["100 GB film yuklab olmoqchiman", "Docker nima, o'chirsam biror narsa buziladimi?", "Mac'ni sotmoqchiman, nimadan boshlay?", "хочу поставить винду через параллелс, хватит места?", "unda Android Studio-chi", "mac yangilanmayapti joy yo'q deyapti", "batareya tez tugayapti", "how do I sell my mac"] { #expect(!Wish.isAboutGrowth(q), "\(q)") }
    }
}

/// What is answered, on the pretend Mac of the search and with a pretend diary.
struct FindingTests {
    private static let gb: Int64 = 1_000_000_000
    private static func source(free: Int64 = 40, forecast: DiskHistory.Forecast = .steady) -> Finding.Source {
        var s = Finding.Source(home: SearchPhrases.home)
        s.disk = DiskSpace(total: 245 * gb, free: free * gb)
        s.forecast = forecast
        s.items = SearchPhrases.items
        s.apps = SearchPhrases.apps.map { var a = $0; a.opened = a.app.lastUsed; return a }
        var diary = DiskDiary()
        func reading(_ days: Double, _ sizes: [(String, DiskOwner, Int64)]) -> DiskReading {
            let used = sizes.reduce(0) { $0 + $1.2 }
            return DiskReading(at: .now.addingTimeInterval(-days * 86_400), total: 245 * gb, free: (245 - used - 60) * gb, roots: Dictionary(uniqueKeysWithValues: sizes.map { ($0.0, .init(owner: $0.1, size: $0.2 * gb)) }))
        }
        diary.note(reading(3, [("~/Library/Telegram", .program("Telegram"), 3), ("~/Movies", .place("~/Movies"), 10), ("~/Projects", .place("~/Projects"), 5)]), arrivals: [])
        diary.note(reading(0, [("~/Library/Telegram", .program("Telegram"), 7), ("~/Movies", .place("~/Movies"), 40), ("~/Projects", .place("~/Projects"), 5)]), arrivals: [])
        s.diary = diary
        return s
    }
    private static func answer(_ q: String, free: Int64 = 40) throws -> Finding { Finding.of(try #require(Wish.of(q)), source(free: free)) }

    /// What Cubeam itself proposes to ask must never cost anything, in any language.
    @Test func proposedQuestionsAreAnsweredHere() throws {
        let kinds: [Finding.Kind] = [.internet, .hello, .unread, .thanks, .holders(system: 0), .battery(nil), .room(DiskSpace(total: 1, free: 1), .steady), .room(DiskSpace(total: 200 * Self.gb, free: 90 * Self.gb), .steady), .notFound(""), .shelf(name: "", size: 0), .which(name: "Cache", ["~/Library/Caches/Foo Bar"]), .apps(0, 0), .copies(0, 0), .trash(nil), .frees(goal: nil, free: 0, safe: 0, look: 0), .may(.system, name: "", size: 0), .may(.app(nil), name: "", size: 0), .slow(Vitals().diagnosis, restart: nil)]
        for q in Finding.examples + kinds.flatMap({ Finding($0).next }) { for l in Language.allCases {
            #expect(Wish.of(q.text(in: l)) != nil, "\(l): \(q.text(in: l))")
            #expect(l == .uz || q.text(in: l) != q.text(in: .uz), "\(q)")
        } }
    }
    /// The Trash is told of as it is now. What the diary read yesterday may have been emptied since.
    @Test func theTrashIsLookedIntoWhenAskedAbout() throws {
        var diary = DiskDiary()
        diary.note(DiskReading(at: .now, total: 245 * Self.gb, free: 40 * Self.gb, roots: ["~/.Trash": .init(owner: .trash, size: 12 * Self.gb)]), arrivals: [])
        for wish in [Wish.much("savat"), .may("korzina")] {
            var s = Self.source()
            s.diary = diary
            #expect(Finding.of(wish, s).missing(for: wish, s) == .bin)
            // Without Full Disk Access there is no figure, and nobody looks a second time.
            s.bin = nil
            #expect(Finding.of(wish, s).kind == .trash(nil) && Finding.of(wish, s).missing(for: wish, s) == nil)
            s.bin = Bin(isEmpty: true)
            #expect(Finding.of(wish, s).kind == .trash(Bin(isEmpty: true)) && Finding.of(wish, s).missing(for: wish, s) == nil)
        }
        var s = Self.source()
        s.bin = Bin(size: 3 * Self.gb, isEmpty: false)
        guard case .much(.owner(.trash), 3_000_000_000, _) = Finding.of(.much("savat"), s).kind else { Issue.record("\(Finding.of(.much("savat"), s).kind)"); return }
        #expect(Finding.of(.may("savat"), s).kind == .trash(s.bin))
    }
    @Test func theMacKeepsItsShare() {
        #expect([128, 245, 500, 995, 2000, 8000].map { RoomGoal.reserve(of: $0 * Self.gb) / Self.gb } == [15, 15, 15, 25, 50, 50])
        let g = RoomGoal(want: 50 * Self.gb, reserve: 25 * Self.gb)
        #expect(g.isMet(75 * Self.gb) && g.isMet(16 * Self.gb, adding: 58 * Self.gb) && !g.isMet(16 * Self.gb, adding: 50 * Self.gb))
        #expect(g.atLeast(nil) == g && g.atLeast(.init(want: 10, reserve: 10)) == g && g.atLeast(.init(want: 70 * Self.gb, reserve: 25 * Self.gb)).whole == 95 * Self.gb)
    }
    @Test func enoughRoomIsSaidAtOnce() throws {
        #expect(try Self.answer("Videoga 20 GB joy kerak").kind == .enough(.init(want: 20 * Self.gb, reserve: 15 * Self.gb), free: 40 * Self.gb))
        // 30 GB fit, but then the Mac itself would be left with ten.
        let f = try Self.answer("Videoga 30 GB joy kerak")
        guard case .frees(let goal?, 40_000_000_000, _, _) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(goal.whole == 45 * Self.gb && !f.safe.isEmpty)
        // Where it is enough no list has to be read.
        let disk = DiskSpace(total: 245 * Self.gb, free: 40 * Self.gb)
        #expect(Wish.need(20 * Self.gb).lists(disk: disk).isEmpty && !Wish.need(30 * Self.gb).lists(disk: disk).isEmpty && !Wish.need(20 * Self.gb).lists(disk: nil).isEmpty)
    }
    @Test func nothingMoreThanTheWishIsProposed() throws {
        // 4,35 GB may go without a thought: two finished copies and four caches.
        let little = try Self.answer("29 gb kerak")
        #expect(!little.safe.isEmpty && little.safe.allSatisfy { $0.verdict == .safe } && little.look.isEmpty && little.others.isEmpty && little.act == nil)
        let more = try Self.answer("32 gb kerak")
        #expect(!more.look.isEmpty && more.look.allSatisfy { $0.verdict != .safe } && more.look.count == more.choices.reduce(0) { $0 + $1.items.count })
        guard case .frees(let goal?, let free, let safe, let look) = more.kind else { Issue.record("\(more.kind)"); return }
        #expect(goal.isMet(free, adding: safe + look))
        // Every one of them is needed for it.
        for c in more.choices { #expect(!goal.isMet(free, adding: safe + look - c.size), "\(c.items.map(\.name))") }
        // What cannot be reached is not promised.
        let far = try Self.answer("200 gb kerak")
        #expect(far.act == .open("map"))
    }
    private static func file(_ name: String, _ size: Double, days: Double, in folder: String = "Documents") -> CleanItem {
        CleanItem(url: SearchPhrases.home.appending(path: "\(folder)/\(name)"), kind: .largeFile, name: name, group: days > 365 ? LargeFileScanner.old : LargeFileScanner.recent, note: "", size: Int64(size * 1e9), lastUsed: .now.addingTimeInterval(-days * 86_400), verdict: .review)
    }
    /// The way it was on a real Mac: one old archive settled what ninety rows did not.
    @Test func oneLargeThingBeforeManySmallOnes() {
        var s = Finding.Source(home: SearchPhrases.home)
        s.disk = DiskSpace(total: 995 * Self.gb, free: 16 * Self.gb)
        let small = (0..<80).map { Self.file("eski-\($0).mov", 0.6, days: 500, in: "Movies") }
        let big = Self.file("takeout-20261002T083045Z-1-001.zip", 53.4, days: 85), next = Self.file("takeout-20261002T083045Z-1-002.zip", 13, days: 85)
        s.items = small + [next, big, Self.file("disk.img", 60, days: 0), Self.file("loyiha-backup.zip", 70, days: 200), Self.file("baza.sqlite", 80, days: 200)]
        let f = Finding.of(.need(50 * Self.gb), s)
        guard case .frees(let goal?, _, _, _) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(goal == .init(want: 50 * Self.gb, reserve: 25 * Self.gb) && f.act == nil)
        #expect(f.look.count <= 3 && f.look.contains { $0.name == big.name } && big.isTakeout, "\(f.look.map(\.name))")
        // What is in use, what is kept on purpose and what nobody knows is not brought up at all.
        #expect(!(f.look + f.others).contains { ["disk.img", "loyiha-backup.zip", "baza.sqlite"].contains($0.name) })
        // The AI chose too little: what is missing is added, without what they have turned down.
        let more = Finding.more(for: goal, beside: [next], s), other = Finding.more(for: goal, beside: [next], without: [big.id], s)
        #expect(more.map(\.name) == [big.name] && !other.isEmpty && !other.contains { $0.id == big.id })
        #expect(Finding.more(for: goal, beside: [big, next], s).isEmpty)
    }
    /// The large words over an AI's plan say what it comes to, as the line under them does.
    @Test func theHeadlineTellsWhereThePlanGets() throws {
        var s = Self.source(free: 16)
        let goal = RoomGoal(want: 60 * Self.gb, reserve: 15 * Self.gb)
        func plan(_ head: String, _ gb: Int = 75) throws -> Plan { try #require(Plan.read(#"{"goal_gb":\#(gb),"headline":"\#(head)","answer":"Sababi şu.","steps":[]}"#, offer: [], disk: s.disk)) }
        (s.items, s.apps) = ([], [])
        let short = try plan("75 GB böş böladi").weighed(goal, s)
        #expect(short.answer == goal.headline(16 * Self.gb, ticked: 0, of: 0) && short.answer.contains("16") && short.answer.contains("60") && !short.answer.contains("75") && short.detail == "Sababi şu.")
        // They named an amount and it does not fit: a promise in fine words does not stand over that.
        #expect(try plan("Joy bemalol yetadi").weighed(goal, s).answer == short.answer)
        // Nobody named one: what the AI thinks is the answer.
        #expect(try plan("Diskni Xcode töldiryapti").weighed(nil, s).answer == "Diskni Xcode töldiryapti")
        // It fits, but the Mac runs short; and it all fits.
        #expect(goal.headline(16 * Self.gb, ticked: 50 * Self.gb, of: 50 * Self.gb).hasPrefix("60"))
        #expect(goal.headline(16 * Self.gb, ticked: 60 * Self.gb, of: 60 * Self.gb).hasPrefix("75"))
        // Only the Mac's own share was wanted, so nothing is said of zero.
        #expect(RoomGoal(want: 0, reserve: 15 * Self.gb).headline(9 * Self.gb, ticked: 0, of: 0).contains("15"))
        s.disk = DiskSpace(total: 245 * Self.gb, free: 80 * Self.gb)
        let met = try plan("97 GB böş böladi").weighed(goal, s)
        #expect(met.answer.hasPrefix("75") && met.steps.isEmpty)
    }
    /// The words over the list and the line under them count the same things: those that are ticked.
    @Test func theWordsFollowTheTicks() {
        let goal = RoomGoal(want: 60 * Self.gb, reserve: 15 * Self.gb), l = Language.current
        func words(_ ticked: Int64, of all: Int64) -> [String] { [goal.headline(16 * Self.gb, ticked: ticked * Self.gb, of: all * Self.gb), goal.detail(16 * Self.gb, ticked: ticked * Self.gb, of: all * Self.gb)] }
        let few = words(1, of: 3)
        #expect(few[0].contains(l.size(17 * Self.gb)) && !few[0].contains(l.size(19 * Self.gb)) && few[1].contains(l.size(2 * Self.gb)), "\(few)")
        // All of it ticked, and still not enough: there is nothing left to choose from here.
        #expect(words(3, of: 3)[0].contains(l.size(19 * Self.gb)) && !words(3, of: 3)[1].contains { $0.isNumber })
        // Enough for them once it is ticked, not before.
        #expect(!words(1, of: 50)[0].hasPrefix("60") && words(50, of: 50)[0].hasPrefix("60") && words(50, of: 50)[1].contains(l.size(6 * Self.gb)))
        // That it can be reached at all goes by the whole plan, or nobody would learn of it.
        #expect(words(1, of: 60)[0].hasPrefix("75"))
        var p = Plan(answer: "Javob")
        p.detail = "Izoh."
        #expect(p.head(1, ticked: 0, of: 0) == "Javob" && p.ground(1, ticked: 0, of: 0) == "Izoh.")
        (p.goal, p.sum) = (goal, .words)
        #expect(p.head(16 * Self.gb, ticked: Self.gb, of: 3 * Self.gb) == few[0] && p.ground(16 * Self.gb, ticked: Self.gb, of: 3 * Self.gb) == few[1] + " Izoh.")
    }
    @Test func whoIsFillingItIsSaidToo() throws {
        #expect(try Self.answer("32 gb kerak").eater == .init(.owner(.place("~/Movies")), .grown(30 * Self.gb)))
        #expect(try Self.answer("qancha joy qoldi").eater == nil && Self.answer("qancha joy qoldi", free: 9).eater != nil)
    }
    @Test func moreIsSaidBesideWhatWasAsked() {
        #expect(Wish.need(20 * Self.gb).after(.need(50 * Self.gb), "yana 20 GB kerak") == .need(70 * Self.gb))
        #expect(Wish.need(20 * Self.gb).after(.need(50 * Self.gb), "20 GB kerak") == .need(20 * Self.gb) && Wish.need(20 * Self.gb).after(nil, "yana 20 GB kerak") == .need(20 * Self.gb))
    }
    /// macOS names what it lacks, not what an update takes.
    @Test func anUpdateTakesMoreThanItSays() {
        for q in ["macOS yangilanmayapti, joy yetmayapti deyapti", "не хватает места для обновления", "not enough space to update", "yangilanish uchun yana 8 GB kerak"] { #expect(Wish.of(q) == .need(20 * Self.gb), "\(q)") }
    }
    /// What they are about to do is thought through by whoever knows the world. Plain figures and plain jobs stay here, free.
    @Test func whatIsBehindTheQuestion() {
        for q in ["50 GB kerak", "Yangi öyin örnatmoqçiman, 50 GB ekan", "нужно 50 гб для видео", "I need 100GB for a game", "Disk to'ldi", "joy yetmayapti", "место закончилось", "macOS yangilanmayapti, joy yetmayapti deyapti", "Disk nega tez tölyapti, nima qilay?", "mac qizib ketyapti, nima qilsam boladi", "мак тормозит, что делать", "why is my mac slow, what should I do"] { #expect(Wish.wantsThought(q), "\(q)") }
        for q in ["Mac nega sekin?", "Joy qayerga ketdi?", "qancha joy qoldi", "macni tozalab ber", "nimani o'chirsam bo'ladi", "что можно удалить", "clean my mac", "salom", "Telegram qancha joy olyapti?", "Qaysi ilovalar menga kerak emas?"] { #expect(!Wish.wantsThought(q), "\(q)") }
    }
    @Test func whoHoldsTheDisk() throws {
        let f = try Self.answer("Eng köp joyni nima egallagan?")
        #expect(f.bars.map(\.label) == [.owner(.place("~/Movies")), .owner(.program("Telegram")), .owner(.place("~/Projects"))] && f.kind == .holders(system: 60 * Self.gb))
    }
    @Test func theDiaryTellsWhereRoomWent() throws {
        let f = try Self.answer("Joy qayerga ketdi?")
        #expect(f.kind == .grew(.day(DiskHistory.day(), .place("~/Movies"), 30 * Self.gb)))
        #expect(f.bars.prefix(2) == [.init(.owner(.place("~/Movies")), .grown(30 * Self.gb)), .init(.owner(.program("Telegram")), .grown(4 * Self.gb))])
    }
    @Test(arguments: ["Telegram qancha joy olyapti?", "telegramni hajmi qancha", "сколько занимает телеграм", "how much space does Telegram take"])
    func oneThingIsWeighed(_ q: String) throws {
        #expect(try Self.answer(q).kind == .much(.owner(.program("Telegram")), 7 * Self.gb, grown: 4 * Self.gb))
    }

    @Test func safeThingsMayGo() throws {
        let f = try Self.answer("Spotify keşini öçirsam böladimi?")
        guard case .may(.yes(.caches), _, let size) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(size == 1_200_000_000 && f.safe.map(\.name) == ["com.spotify.client"] && f.look.isEmpty)
    }
    /// The cache of Xcode is called DerivedData.
    @Test func aKindOfThingIsFoundUnderAnotherName() throws {
        var s = Self.source()
        s.items.append(CleanItem(url: SearchPhrases.home.appending(path: "Library/Developer/Xcode/DerivedData/Dokon-abc"), kind: .developer, name: "Dokon", group: DeveloperScanner.xcode, note: "", size: 5 * Self.gb, lastUsed: .now, verdict: .safe, preselected: true))
        for q in ["Xcode keshini o'chirsam bo'ladimi?", "можно удалить кэш Xcode?"] {
            let f = Finding.of(try #require(Wish.of(q)), s)
            guard case .may(.yes(.builds), _, 5_000_000_000) = f.kind else { Issue.record("\(q): \(f.kind)"); continue }
            #expect(f.safe.map(\.name) == ["Dokon"])
        }
    }
    /// Something of Apple's that can be fetched again from Xcode is no cache of Xcode.
    @Test func aNoteThatMentionsANameIsNotThatThing() throws {
        var s = Self.source()
        s.items.append(CleanItem(url: URL(filePath: "/Library/Developer/CoreSimulator/Volumes/iOS_24B79"), kind: .simulator(id: "A1"), name: "iOS 27.1", group: "Simulyatorlar", note: "Kerak bölganda Xcodeʼdan qayta yuklanadi", size: 8 * Self.gb, lastUsed: .now, verdict: .review, preselected: false))
        let f = Finding.of(try #require(Wish.of("Xcode keshini o'chirsam bo'ladimi?")), s)
        #expect(f.look.isEmpty && f.safe.isEmpty, "\(f.kind)")
    }
    @Test func whatIsItIsForSomebodyWhoKnows() {
        for q in ["node_modules nima, o'chirsam loyiham buziladimi?", "Что такое DerivedData и можно ли без неё?", "What is node_modules?", "DerivedData nima?"] { #expect(Wish.wantsWords(q), "\(q)") }
        for q in ["Nimani tozalasa böladi?", "Xcode keşini öçirsam böladimi?", "Mac nega sekin?", "Can I delete Telegram?"] { #expect(!Wish.wantsWords(q), "\(q)") }
    }
    /// Their own files are theirs to judge, and nothing of it starts ticked.
    @Test(arguments: ["shartnomani o'chirsam bo'ladimi", "можно удалить договор?", "can I delete sayohat-2024.mov", "Diplom ishini o'chirsa bo'ladimi"])
    func aboutTheirOwnItIsNotSure(_ q: String) throws {
        let f = try Self.answer(q)
        guard case .may(.yours, _, _) = f.kind else { Issue.record("\(q): \(f.kind)"); return }
        #expect(f.safe.isEmpty)
    }
    @Test func appsAreJudgedByTheDayTheyWereOpened() throws {
        let f = try Self.answer("Eskizni o'chirsam bo'ladimi")
        guard case .may(.app(let opened?), "Eskiz", _) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(Int(-opened.timeIntervalSinceNow / 86_400) == 220 && f.look.map(\.name) == ["Eskiz"] && f.safe.isEmpty)
    }
    @Test func whatMustStayStays() throws {
        for q in ["Library papkasini o'chirsam bo'ladimi", "System papkasini o'chirsa bo'ladimi", "can I delete com.apple.finder", "можно удалить систему?"] {
            guard case .may(.system, _, _) = try Self.answer(q).kind else { Issue.record("\(q): \(try Self.answer(q).kind)"); continue }
        }
        #expect(try Self.answer("shuni o'chirsam bo'ladimi").kind == .may(.nameless, name: "", size: 0))
        #expect(try Self.answer("qwertyuiop ni o'chirsam bo'ladimi").kind == .notFound("qwertyuiop"))
    }
    /// A folder's name is no name of the things in it, and a misspelling is no proof.
    @Test func aGuessIsNeverAYes() throws {
        for q in ["Projects papkasini o'chirsam bo'ladimi", "spotyfi ni o'chirsam bo'ladimi", "Downloads papkasini o'chirsa bo'ladimi"] {
            if case .may(.yes, _, _) = try Self.answer(q).kind { Issue.record("\(q): \(try Self.answer(q).kind)") }
        }
        // A whole kind is another matter: only what Cubeam knows to be safe is in it.
        #expect(try Self.answer("keşni öçirsam böladimi").safe.count == 4)
    }
    /// A word that only a remark carries, a stem of three letters, half of what was said: none of them says what was meant.
    @Test func aPartOfTheWordsIsSaidToBeUnclear() throws {
        var s = Self.source()
        s.items.append(CleanItem(url: URL(filePath: "/Library/Developer/CoreSimulator/Volumes/iOS_24B79"), kind: .simulator(id: "A1"), name: "iOS 27.1", group: "Oçilmaydigan simulyatorlar", note: "Tizimi bu Macʼda örnatilmagan", size: 8 * Self.gb, lastUsed: .now, verdict: .review, preselected: false))
        s.diary.note(DiskReading(at: .now, total: 245 * Self.gb, free: 40 * Self.gb, roots: ["~/Library/Keynote": .init(owner: .program("Keynote"), size: 3 * Self.gb), "~/Library/Telegram": .init(owner: .program("Telegram"), size: 7 * Self.gb)]), arrivals: [])
        for name in ["tizimi oçiladi", "örnatilmagan", "Telegram falonchi"] {
            let f = Finding.of(.may(name), s)
            #expect(f.kind == .unclear(name) && f.isLost && (f.safe + f.look).isEmpty, "\(name): \(f.kind)")
        }
        #expect(Finding.of(.may("keyin"), s).kind == .notFound("keyin"))
        guard case .may(.yours, _, _) = Finding.of(.may("keynoteni"), s).kind else { Issue.record("Keynote"); return }
    }
    /// By its name or by the folder around it, in three languages, whatever the list says of it.
    @Test func backupsAreNeverProposed() throws {
        for p in ["/Users/x/SOS-Backup/a.zip", "/Users/x/Zaxira nusxa/2024/a.mov", "/Users/x/Documents/Резервные копии/a.zip", "/Users/x/Бэкап/a.zip", "/Volumes/Disk/Backups.backupdb/a.mov", "/Users/x/my_backup_2024.zip", "/Users/x/Documents/bak/a.zip", "/Users/x/Mac.sparsebundle", "/Users/x/Time Machine/a.zip"] { #expect(Backups.holds(p), "\(p)") }
        for p in ["/Users/backup/Movies/a.mov", "/Users/x/Bakery/a.mov", "/Users/x/Movies/Kabak.mov", "/Users/x/Projects/dokon"] { #expect(!Backups.holds(p), "\(p)") }
        var s = Self.source(free: 5)
        let film = Self.file("eski.zip", 60, days: 300, in: "SOS-Backup/2024"), safe = CleanItem(url: SearchPhrases.home.appending(path: "SOS-Backup/dokon/node_modules"), kind: .developer, name: "node_modules", group: DeveloperScanner.packages, note: "", size: 50 * Self.gb, lastUsed: .now, verdict: .safe, preselected: true)
        s.items += [film, safe]
        for q in ["50 GB kerak", "200 GB kerak", "SOS-Backup papkasini o'chirsam bo'ladimi", "nimani o'chirsam bo'ladi", "eski.zip ni o'chirsam bo'ladimi"] {
            let f = Finding.of(try #require(Wish.of(q)), s)
            #expect(!(f.safe + f.look + f.others).contains(where: Backups.holds), "\(q)")
        }
        guard case .may(.backup, _, _) = Finding.of(.may("eski.zip"), s).kind else { Issue.record("\(Finding.of(.may("eski.zip"), s).kind)"); return }
        #expect(!Finding.more(for: RoomGoal(want: 300 * Self.gb, reserve: 0), beside: [], s).contains(where: Backups.holds))
        // The AI sees that it is there, cannot point at it, and would not be followed if it could.
        var m = MacFacts.Source(home: SearchPhrases.home)
        m.large = [film]
        #expect(MacFacts(m).rows.isEmpty)
        m.question = "eski.zip kerakmi"
        let row = try #require(MacFacts(m).row("n1"))
        #expect(row.target == .nothing && row.text.contains("a backup") && !row.text.contains("eski"), "\(row.text)")
        let forced = MacFacts.Row(id: "f1", topic: .large, label: "Fayl", place: nil, size: film.size, used: nil, target: .items([film, safe]), says: [])
        #expect(try #require(Plan.read(#"{"answer":"A","steps":[{"kind":"clean","title":"T","why":"W","ids":["f1"]}]}"#, offer: [forced])).steps.isEmpty)
    }
    /// What an open app writes to does not come free by being deleted, so it is not counted, only named.
    @Test func theCacheOfAnOpenAppIsNotPromised() throws {
        var s = Self.source()
        let before = Finding.of(.need(32 * Self.gb), s)
        s.running = ["com.spotify.client"]
        let now = Finding.of(.need(32 * Self.gb), s)
        #expect(before.safe.contains { $0.name == "com.spotify.client" } && !(now.safe + now.look + now.others).contains { $0.name == "com.spotify.client" })
        #expect(now.behind?.name == "com.spotify.client" && now.behind?.size == 1_200_000_000 && before.behind == nil)
        // Nor is an app that was opened since the list was read.
        s.running = ["uz.sinov.eskiz"]
        #expect(!Finding.of(.need(200 * Self.gb), s).look.contains { $0.name == "Eskiz" } && Finding.of(.need(200 * Self.gb), Self.source()).look.contains { $0.name == "Eskiz" })
    }
    /// Without the judge's word a place is told of only by what the lists know.
    @Test func aPlaceNobodyKnows() throws {
        var s = Self.source()
        s.isThere = { !$0.contains("Yoqlik") }
        #expect(Finding.of(.whose("~/Yoqlik"), s).kind == .notFound("Yoqlik"))
        func whose(_ p: String) -> OriginAnswer.Whose? { if case .whose(let a, _, .none, 0) = Finding.of(.whose(p), s).kind { a.whose } else { nil } }
        #expect(whose("~/Documents/Diplom") == .person && whose("~/.zzz") == .unknown(nil) && whose("~/Library/Application Support/Zzz") == .unknown(nil))
        for p in ["/System/Library", "~/Library", "~/Library/Keychains", "/usr/bin/env", "~/Library/Caches/com.apple.Safari"] {
            #expect(whose(p) == .macOS, "\(p): \(Finding.of(.whose(p), s).kind)")
        }
        guard case .may(.app, "Figma", _) = Finding.of(.whose("/Applications/Figma.app"), s).kind else { Issue.record("Figma"); return }
        #expect(Finding.of(.whose(""), s).act == .pick)
    }
    /// Nobody waits for lists the answer does not rest on.
    @Test func onlyWhatTheAnswerRestsOnIsRead() {
        var s = Finding.Source(home: SearchPhrases.home)
        s.isThere = { _ in true }
        func missing(_ w: Wish) -> Finding.Missing? { Finding.of(w, s).missing(for: w, s) }
        #expect(Wish.whose("~/.zzz").lists(disk: nil).isEmpty && missing(.whose("~/.zzz")) == .owners && missing(.whose("")) == nil)
        s.origins = OriginBook()
        #expect(missing(.whose("~/Documents/Diplom")) == nil && missing(.whose("/System/Library")) == nil)
        #expect(missing(.whose("~/.zzz")) == .lists([.junk, .developer, .agents]) && missing(.whose("~/Library/Zzz/a")) == .lists([.junk, .developer]))
        #expect(missing(.whose("/Applications/Zzz.app")) == .lists([.apps]))
        s.read = [.junk, .developer, .agents, .large, .apps]
        for w in [Wish.whose("~/.zzz"), .whose("~/Library/Zzz/a"), .whose("/Applications/Zzz.app"), .whose("Zzz"), .may("Zzz")] { #expect(missing(w) == nil, "\(w)") }
    }
    @Test func idleAppsAreNamedAndNeverTicked() throws {
        let f = try Self.answer("Qaysi ilovalar menga kerak emas?")
        guard case .apps(let n, _) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(n == 4 && f.safe.isEmpty && Set(f.look.map(\.name)) == ["Eskiz", "zoom.us", "GarageBand", "Microsoft Word"])
    }
    @Test func slowNamesTheOneToClose() throws {
        var v = Vitals(), s = Self.source()
        let heavy = Program(id: .init(pid: 7, start: 1), name: "Brauzer", bundle: "/Applications/Brauzer.app", cpu: 0.4, memory: 9 * Self.gb), own = Program(id: .init(pid: 8, start: 1), name: "WindowServer", cpu: 0.2, memory: Self.gb, isSystem: true)
        v.programs = [heavy, own]
        v.memory = MemoryState(total: 16 * Self.gb, apps: 14 * Self.gb, swap: 9 * Self.gb, pressure: .critical)
        v.booted = .now.addingTimeInterval(-20.5 * 86_400)
        v.signs.programs = v.programs
        v.signs.memory = v.memory
        v.diagnosis = .of(v.signs)
        s.vitals = v
        let f = Finding.of(.slow, s)
        #expect(f.act == .quit(heavy) && f.bars.first == .init(.program(heavy), .memory(9 * Self.gb)))
        guard case .slow(let d, restart: 20) = f.kind, d.cause == .memory else { Issue.record("\(f.kind)"); return }
        // Nothing was measured, nothing is said.
        #expect(Finding.of(.slow, Self.source()).kind == .unread && Finding.of(.grew, .init(home: SearchPhrases.home)).kind == .unread)
    }
}
