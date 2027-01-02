import Foundation

/// What Cubeam knows itself about a question, before it is put into words. Every figure is one it measured,
/// and where it does not know, it says so instead of guessing.
public struct Finding: Sendable {
    public enum Kind: Sendable, Equatable {
        /// `restart`: awake for so many days, with much of the memory moved to the disk.
        case slow(Diagnosis, restart: Int?)
        case heat(Diagnosis, chip: Double?), battery(BatteryState?), internet
        case room(DiskSpace, DiskHistory.Forecast), grew(DiskAnswer)
        /// Beside what macOS and folders nobody can open hold together.
        case holders(system: Int64)
        /// `grown` in the last seven days.
        case much(Bar.Label, Int64, grown: Int64)
        /// There is that much free already, and enough for the Mac itself beside it.
        case enough(RoomGoal, free: Int64)
        /// `safe` may go without a thought, `look` only after the person has looked at it.
        case frees(goal: RoomGoal?, free: Int64, safe: Int64, look: Int64)
        case may(Judgement, name: String, size: Int64)
        /// Whose it is, by the same proof the list of apps goes by, and what of it may go.
        case whose(OriginAnswer, name: String, Share, size: Int64)
        /// Many programs keep their own folders in it.
        case shelf(name: String, size: Int64)
        /// Several programs have a folder of this name.
        case which(name: String, [String])
        /// nil when macOS does not let us look into it.
        case trash(Bin?)
        /// How many, and what they weigh together.
        case apps(Int, Int64), projects(Int, Int64), copies(Int, Int64), files(Int, Int64)
        case hello, thanks, abilities
        /// The disk has not been read yet, so there is nothing to tell from.
        case unread
        /// Nothing by that name.
        case notFound(String)
        /// Something was found by a part of the words only, so it may not be what they meant. That is said, and nothing is guessed.
        case unclear(String)
    }
    public enum Share: Sendable, Equatable {
        /// All of it. The reason is the list's own, where it is not the judge who proved it.
        case whole(Reason?)
        /// What is offered, and no more.
        case some
        /// As soon as its app is closed.
        case closed
        case none
    }
    public enum Judgement: Sendable, Equatable {
        /// Comes back by itself, or is stored elsewhere.
        case yes(Reason)
        /// Nothing breaks, but this is what they should know first.
        case careful(Reason)
        /// The same, in the words that stand on its row.
        case noted(Phrase)
        /// An app with everything it keeps. The day it was opened last, when macOS knows it.
        case app(Date?)
        /// In use, or not Cubeam's to touch. Why, in its own words.
        case no(Phrase)
        case system
        /// Something of their own. Nobody but them can say what it is worth.
        case yours(Date?)
        /// It may be the only copy there is.
        case backup
        /// They pointed at something without naming it.
        case nameless
    }
    /// One line beside the answer: who, and how much.
    public struct Bar: Sendable, Equatable {
        public enum Label: Sendable, Equatable { case owner(DiskOwner), program(Program), name(String) }
        public enum Amount: Sendable, Equatable {
            case size(Int64), grown(Int64), memory(Int64), cores(Double), watts(Double)
            public var weight: Double { switch self { case .size(let b), .grown(let b), .memory(let b): Double(b); case .cores(let v), .watts(let v): v } }
        }
        public let label: Label, amount: Amount
        public init(_ label: Label, _ amount: Amount) { self.label = label; self.amount = amount }
    }
    /// The one thing to press.
    public enum Act: Sendable, Equatable { case quit(Program), stop([Listener]), open(String)
        /// Let them show the folder they mean.
        case pick
    }

    public var kind: Kind
    public var bars: [Bar] = []
    public var act: Act?
    /// To be ticked and confirmed like everywhere else. What is not safe is never ticked beforehand.
    public var safe: [CleanItem] = [], look: [CleanItem] = []
    /// `look` as decisions: an app and all it left are one. `others` could go in their place.
    public var choices: [Choice] = [], others: [CleanItem] = []
    /// Who filled the disk most in the last week.
    public var eater: Bar?
    /// What would go as well if this app were closed.
    public var behind: (name: String, size: Int64)?
    /// What was measured for it, for the words.
    public private(set) var vitals: Vitals?
    init(_ kind: Kind) { self.kind = kind }

    /// The first things to ask, on the empty page. Cubeam can answer every one by itself.
    public static let examples: [Phrase] = ["Mac nega sekin?", "Joy qayerga ketdi?", "Videoga 50 GB joy kerak", "Qaysi ilovalar menga kerak emas?"]
    /// What people want to know after this answer. Cubeam answers these too.
    public var next: [Phrase] {
        switch kind {
        case .slow, .heat: ["Joy qayerga ketdi?", "Batareyani nima yeyapti?"]
        case .battery: ["Mac nega sekin?", "Mac nega qiziyapti?"]
        case .internet: ["Mac nega sekin?"]
        case .room(let d, _) where d.free < RoomGoal.reserve(of: d.total): ["Joy oçib ber", "Joy qayerga ketdi?"]
        case .room, .grew: ["Eng köp joyni nima egallagan?", "Nimani tozalasa böladi?"]
        case .holders, .much, .files: ["Joy qayerga ketdi?", "Nimani tozalasa böladi?"]
        case .enough: ["Eng köp joyni nima egallagan?"]
        case .frees: ["Eng köp joyni nima egallagan?", "Qaysi ilovalar menga kerak emas?"]
        case .which(_, let paths): paths.prefix(3).map { "«\($0)» nimaniki?" }
        case .may(.system, _, _), .may(.nameless, _, _), .may(.no, _, _), .may(.backup, _, _), .may(.yours, _, _), .notFound, .unclear, .trash, .whose, .shelf: ["Nimani tozalasa böladi?"]
        case .may, .copies: ["Nimani tozalasa böladi?", "Joy qayerga ketdi?"]
        case .apps, .projects: ["Nimani tozalasa böladi?", "Eng katta fayllar qaysi?"]
        case .hello, .abilities, .unread: Array(Self.examples.prefix(3))
        case .thanks: []
        }
    }

    /// Everything measured so far. What is missing is said to be missing.
    public struct Source: Sendable {
        public var disk: DiskSpace?
        public var diary = DiskDiary()
        public var forecast = DiskHistory.Forecast.learning(days: 5)
        public var items: [CleanItem] = [], apps: [InstalledApp] = []
        public var copies: (sets: Int, extra: Int64)?
        public var vitals: Vitals?
        /// Whose every folder is. Read only when the question needs it.
        public var origins: OriginBook?
        /// Inner names of the apps that are open. The lists may be older than that.
        public var running: Set<String> = []
        /// The Trash of this moment: the diary may be a day behind. Looked into only when the question is about it.
        public var bin: Bin? { didSet { knowsBin = true } }
        private(set) var knowsBin = false
        /// The lists that were read for this question, and the programs that were looked into one by one.
        public var read: Set<MacFacts.Topic> = [], asked: Set<String> = []
        func knows(_ id: String) -> Bool { read.contains(.apps) || asked.contains(id) }
        public var isThere: @Sendable (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
        public var home: URL
        public init(home: URL) { self.home = home }
    }

    // MARK: Looking

    public static func of(_ wish: Wish, _ s: Source, now: Date = .now) -> Finding {
        var f = look(for: wish, s, now)
        if wish.isAboutNow { f.vitals = s.vitals }
        return f
    }
    private static func look(for wish: Wish, _ s: Source, _ now: Date) -> Finding {
        switch wish {
        case .hello: return Finding(.hello)
        case .thanks: return Finding(.thanks)
        case .abilities: return Finding(.abilities)
        case .internet: return Finding(.internet)
        case .slow: return s.vitals.map { slow($0, now) } ?? Finding(.unread)
        case .heat: return s.vitals.map(heat) ?? Finding(.unread)
        case .battery: return s.vitals.map(battery) ?? Finding(.unread)
        case .room:
            guard let d = s.disk else { return Finding(.unread) }
            var f = Finding(.room(d, s.forecast))
            f.act = .open(MacFacts.Topic.map.rawValue)
            // Little room is only half of the news. The other half is who is taking it.
            if d.free < RoomGoal.reserve(of: d.total) { f.eater = eater(s, now, atLeast: 5_000_000_000) }
            if s.forecast.pace != nil { f.act = .open("history") }
            return f
        case .grew: return grew(s, now)
        case .holders: return holders(s)
        case .much(let name): return much(name, s, now)
        case .need(let goal): return need(goal, s, now)
        case .may(let name):
            var f = may(name, s, now)
            if case .may(.yours, let called, let size) = f.kind, size > 0, Backups.holds(name) { (f.kind, f.look) = (.may(.backup, name: called, size: size), []); return f }
            // The lists do not know it, but the judge may.
            return f.isOpen ? whose(name, s, now) ?? f : f
        case .whose(let name): return whose(name, s, now) ?? may(name, s, now)
        case .apps: return idle(s, now)
        case .projects:
            let done = s.items.filter { Reason.of($0) == .finished && !Backups.holds($0) }
            var f = Finding(.projects(done.count, sum(done)))
            f.safe = done
            f.bars = top(done)
            if done.isEmpty { f.act = .open(MacFacts.Topic.agents.rawValue) }
            return f
        case .copies:
            var f = Finding(.copies(s.copies?.sets ?? 0, s.copies?.extra ?? 0))
            f.act = .open(MacFacts.Topic.copies.rawValue)
            return f
        case .files:
            let all = s.items.filter { $0.kind == .largeFile && $0.verdict != .blocked }
            var f = Finding(.files(all.count, sum(all)))
            f.bars = top(all, 5)
            f.act = .open(MacFacts.Topic.large.rawValue)
            return f
        }
    }

    public static func sum(_ items: [CleanItem]) -> Int64 {
        let ids = Set(items.map(\.id))
        // What lies in another one of them goes with it.
        return items.reduce(0) { $1.parentID.map(ids.contains) == true ? $0 : $0 + $1.size }
    }
    static func top(_ items: [CleanItem], _ n: Int = 4) -> [Bar] {
        items.sorted { $0.size > $1.size }.prefix(n).map { Bar(.name($0.fullName), .size($0.size)) }
    }

    // MARK: How the Mac is doing

    private static func slow(_ v: Vitals, _ now: Date) -> Finding {
        let d = v.diagnosis, days = v.booted.map { Int(now.timeIntervalSince($0) / 86_400) } ?? 0
        var f = Finding(.slow(d, restart: days >= 14 && v.memory.swap > v.memory.total / 4 ? days : nil))
        let isBusy = switch d.cause { case .processor, .heat, .housekeeping: true; default: false }
        f.bars = busiest(v, by: isBusy ? \.cpu : \.heldMemory, isBusy ? { .cores($0.cpu) } : { .memory($0.memory) })
        switch d.step {
        case .close(let p): if p.canBeAskedToQuit { f.act = .quit(p) }
        case .stop(let l): f.act = .stop(l)
        case .clean: f.act = .open(MacFacts.Topic.junk.rawValue)
        case .history: f.act = .open("history")
        case .none, .wait, .look: break
        }
        return f
    }
    private static func heat(_ v: Vitals) -> Finding {
        var f = Finding(.heat(v.diagnosis, chip: v.sensors.chip))
        f.bars = busiest(v, by: \.cpu) { .cores($0.cpu) }
        if case .close(let p) = Diagnosis.calm(v.signs), p.canBeAskedToQuit, p.cpu >= 0.5 { f.act = .quit(p) }
        return f
    }
    private static func battery(_ v: Vitals) -> Finding {
        var f = Finding(.battery(v.battery))
        f.bars = busiest(v, by: \.power) { .watts($0.power) }
        if f.bars.isEmpty { f.bars = busiest(v, by: \.cpu) { .cores($0.cpu) } }
        if let p = v.programs.filter(\.canBeAskedToQuit).max(by: { $0.power < $1.power }), p.power >= 1 { f.act = .quit(p) }
        return f
    }
    private static func busiest(_ v: Vitals, by weight: (Program) -> Double, _ amount: (Program) -> Bar.Amount) -> [Bar] {
        v.programs.filter { weight($0) >= 0.1 }.sorted { weight($0) > weight($1) }.prefix(4).map { Bar(.program($0), amount($0)) }
    }

    // MARK: The disk

    private static func grew(_ s: Source, _ now: Date) -> Finding {
        guard !s.diary.isEmpty else { var f = Finding(.unread); f.act = .open("history"); return f }
        let today = DiskHistory.day(now), answer = s.diary.answer(today: today)
        var f = Finding(.grew(answer))
        // A traced day is told by itself: it cannot be added to the measured ones.
        let pages = switch answer {
        case .slowly(_, _, let days), .together(_, _, let days): s.diary.measured(last: days, today: today)
        case .day(let day, _, _) where s.diary.pages(last: 1, today: day).first?.isTraced == true: s.diary.pages(last: 1, today: day)
        default: s.diary.measured(last: 7, today: today)
        }
        f.bars = DiskDiary.sums(pages).filter { $0.net >= 200_000_000 && ![.small, .unknown].contains($0.owner) }.sorted { $0.net > $1.net }.prefix(4).map { Bar(.owner($0.owner), .grown($0.net)) }
        f.act = .open("history")
        return f
    }
    private static func holders(_ s: Source) -> Finding {
        guard !s.diary.isEmpty else { var f = Finding(.unread); f.act = .open(MacFacts.Topic.map.rawValue); return f }
        // What nobody can do anything about is told apart, and never as the first.
        var f = Finding(.holders(system: s.diary.owners.reduce(0) { $1.owner == .system ? $0 + $1.size : $0 }))
        f.bars = s.diary.owners.filter { ![.small, .shared, .system].contains($0.owner) && $0.size > 0 }.prefix(5).map { Bar(.owner($0.owner), .size($0.size)) }
        f.act = .open(MacFacts.Topic.map.rawValue)
        return f
    }
    private static func much(_ name: String, _ s: Source, _ now: Date) -> Finding {
        let bin = isTrash(name) ? s.bin : nil
        if isTrash(name), bin?.isEmpty != false { return Finding(.trash(bin)) }
        if let (owner, size) = bin.map({ (.trash, $0.size) }) ?? owner(name, s.diary) {
            let grown = DiskDiary.sums(s.diary.measured(last: 7, today: DiskHistory.day(now))).first { $0.owner == owner }?.net ?? 0
            var f = Finding(.much(.owner(owner), size, grown: grown))
            f.act = .open(MacFacts.Topic.map.rawValue)
            return f
        }
        let index = SearchIndex(items: s.items, apps: s.apps, home: s.home), query = index.query(name), all = index.search(query).filter(\.isNamed), hits = all.filter { bears($0, query, s.home) }
        guard let first = hits.first else { return Finding(all.isEmpty ? .notFound(name) : .unclear(name)) }
        if let app = first.app {
            var f = Finding(.much(.name(app.app.name), app.total, grown: 0))
            f.act = .open(MacFacts.Topic.apps.rawValue)
            return f
        }
        var f = Finding(.much(.name(hits.count == 1 ? first.item.fullName : name), sum(hits.map(\.item)), grown: 0))
        if hits.count > 1 { f.bars = top(hits.map(\.item)) }
        return f
    }

    /// Whose name was said: "telegramni" is Telegram, "xrom" is Google Chrome, "rasmlarim" are the photos.
    static func owner(_ name: String, _ diary: DiskDiary) -> (DiskOwner, Int64)? {
        let forms = SmartQuery.spellings(SmartQuery.fold(name)).filter { $0.count >= 3 }
        guard !forms.isEmpty else { return nil }
        func title(_ o: DiskOwner) -> [String] {
            switch o {
            case .program(let n): [n]
            case .place(let path): path == "~" ? [] : [(path as NSString).lastPathComponent]
            case .photos: ["foto", "rasm", "surat", "photo", "fotografi"]
            case .mail: ["mail", "pochta"]
            case .messages: ["messages", "imessage"]
            case .trash: Array(trash)
            case .backups: ["iphone", "bekap", "backup"]
            case .worktrees: ["worktree"]
            case .system: ["macos", "tizim", "sistema"]
            case .temporary, .swap, .shared, .small, .unknown: []
            }
        }
        var best: (owner: DiskOwner, size: Int64, rank: Int)?
        for (owner, size) in diary.owners where size > 0 {
            for t in title(owner).map({ SmartQuery.fold($0) }) {
                // The word itself, then its beginning, then a later word of the name. What an ending was cut off from is no beginning when little is left: "keyin" is not Keynote.
                let sure = forms.filter { SmartQuery.isSure($0, of: forms[0]) }
                guard let rank = forms.contains(t) ? 2 : sure.contains(where: { t.hasPrefix($0) }) ? 1 : sure.contains(where: { t.contains(" " + $0) }) ? 0 : nil else { continue }
                if best.map({ rank > $0.rank }) ?? true { best = (owner, size, rank) }
            }
        }
        return best.map { ($0.owner, $0.size) }
    }

    // MARK: Making room

    private static func need(_ want: Int64?, _ s: Source, _ now: Date) -> Finding {
        guard let disk = s.disk else { return Finding(.unread) }
        let free = disk.free, goal = RoomGoal.of(want, disk)
        if let goal, free >= goal.whole { return Finding(.enough(goal, free: free)) }
        // A program goes on writing into its cache, so while it is open that room does not come free.
        let caches = s.items.filter { $0.kind == .junk && s.isOpen($0) && $0.size > 0 }, open = Set(caches.map(\.id))
        let safe = s.items.filter { $0.verdict == .safe && $0.size > 0 && !open.contains($0.id) && !Backups.holds($0) }, ready = sum(safe)
        let all = Choice.of(s, now: now)
        // Without a figure to reach, the largest few.
        let taken = goal.map { Choice.fewest(all, for: $0.whole - free - ready) } ?? Array(all.prefix(6)), more = Choice.sum(taken)
        var f = Finding(.frees(goal: goal, free: free, safe: ready, look: more))
        (f.safe, f.look) = (safe, taken.flatMap(\.items))
        f.choices = taken
        let named = Set(f.look.map(\.id))
        if goal != nil, !taken.isEmpty { f.others = all.filter { !named.contains($0.items[0].id) }.prefix(20).flatMap(\.items) }
        if goal.map({ free + ready < $0.whole }) ?? true, let (name, size) = Dictionary(caches.map { ($0.name, $0.size) }, uniquingKeysWith: +).max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), size >= 200_000_000 { f.behind = (name, size) }
        if goal.map({ !$0.isMet(free, adding: ready + more) }) ?? (ready + more == 0) { f.act = .open(MacFacts.Topic.map.rawValue) }
        f.eater = eater(s, now, atLeast: max(5_000_000_000, (goal?.whole ?? 0) / 10))
        return f
    }
    /// What is still missing when somebody else's choice does not reach the goal. Sizes are added up here, never there.
    /// `turnedDown`: proposed before in this conversation and not wanted.
    public static func more(for goal: RoomGoal, beside taken: [CleanItem], without turnedDown: Set<String> = [], _ s: Source, now: Date = .now) -> [CleanItem] {
        guard let free = s.disk?.free, !goal.isMet(free, adding: sum(taken)) else { return [] }
        let named = turnedDown.union(taken.map(\.id))
        return Choice.fewest(Choice.of(s, now: now).filter { c in !c.items.contains { named.contains($0.id) } }, for: goal.whole - free - sum(taken)).flatMap(\.items)
    }
    /// Who took the most in the last week. While it goes on, whatever is opened today is full again soon.
    static func eater(_ s: Source, _ now: Date, atLeast least: Int64) -> Bar? {
        let own: Set<DiskOwner> = [.system, .shared, .small, .unknown, .swap, .trash]
        return DiskDiary.sums(s.diary.measured(last: 7, today: DiskHistory.day(now))).filter { $0.net >= least && !own.contains($0.owner) }.max { $0.net < $1.net }.map { Bar(.owner($0.owner), .grown($0.net)) }
    }
    private static func idle(_ s: Source, _ now: Date) -> Finding {
        let old = s.apps.filter { !$0.isGone && Reason.of($0, now: now) != nil && !Backups.holds($0) }.sorted { $0.total > $1.total }
        var f = Finding(.apps(old.count, old.reduce(0) { $0 + $1.total }))
        f.look = old.flatMap { [$0.app] + $0.leftovers.filter { !$0.mayBeYours } }
        f.bars = (old.isEmpty ? s.apps.sorted { $0.total > $1.total } : old).prefix(4).map { Bar(.name($0.app.name), .size($0.total)) }
        if old.isEmpty { f.act = .open(MacFacts.Topic.apps.rawValue) }
        return f
    }

    // MARK: May it go?

    static let trash: Set<String> = ["savat", "korzina", "korzinu", "trash", "musorka"]
    private static func isTrash(_ name: String) -> Bool { SmartQuery.forms(SmartQuery.fold(name)).contains(where: trash.contains) }
    /// Parts of macOS people come upon and wonder about.
    static func isSystem(_ name: String) -> Bool {
        let own: Set<String> = ["library", "kutubxona", "system", "sistema", "sistemu", "tizim", "macos", "usr", "bin", "sbin", "private", "var", "etc", "preboot", "kernel_task", "windowserver", "launchd", "mds_stores", "com.apple"]
        return SmartQuery.forms(SmartQuery.fold(name)).contains { own.contains($0) || $0.hasPrefix("com.apple.") || $0.hasPrefix("sistemn") && !$0.contains(" ") }
    }

    static func may(_ name: String, _ s: Source, _ now: Date) -> Finding {
        func said(_ j: Judgement, _ size: Int64 = 0, _ name: String = name) -> Finding { Finding(.may(j, name: name, size: size)) }
        guard !name.isEmpty else { var f = said(.nameless); f.act = .pick; return f }
        if isTrash(name) { return Finding(.trash(s.bin)) }
        if isSystem(name) { return said(.system) }
        let index = SearchIndex(items: s.items, apps: s.apps, home: s.home), query = index.query(name)
        let ignored = index.ignored(query), all = ignored.isEmpty ? index.search(query) : [], hits = all.filter { bears($0, query, s.home) }
        let words = query.parts.count { if case .text = $0.rule { true } else { false } }
        // A piece of a path means the thing that lies there. Read as words, "x_app/build" would be about apps.
        if name.contains("/") {
            let end = "/" + name.lowercased().split(separator: "/").filter { $0 != "~" }.joined(separator: "/"), there = s.items.filter { $0.url.path.lowercased().hasSuffix(end) }
            if let lead = there.max(by: { $0.size < $1.size }) { return weigh(there, lead, there.count == 1 ? lead.fullName : name) }
            if words == 0 { return Finding(.unclear(name)) }
        }
        // "Xcode keşi" has another name on the disk. What Xcode keeps for itself is meant, wherever it lies.
        if !hits.contains(where: \.isNamed), let kind = query.parts.first(where: { if case .topic = $0.rule { true } else { false } }), query.parts.contains(where: { if case .text = $0.rule { true } else { false } }) {
            let whose = query.parts.compactMap { if case .text(let w) = $0.rule { w } else { nil } }
            // Its place has to say so. A note that merely mentions Xcode is about something else.
            let own = index.search(index.query(query.text(without: kind))).filter { $0.app == nil && $0.item.verdict != .blocked && $0.item.kind.isMadeByTools }.map(\.item).filter { i in
                let place = SmartQuery.fold([i.name, i.group.text, i.url.path].joined(separator: " "))
                return whose.contains { SmartQuery.spellings($0).contains(where: place.contains) }
            }
            let anew = own.filter { $0.verdict == .safe }
            if let r = anew.first.flatMap({ Reason.of($0) }) {
                var f = said(.yes(r), sum(anew), anew.count == 1 ? anew[0].fullName : name)
                f.safe = anew
                return f
            }
            if let lead = own.max(by: { $0.size < $1.size }), !lead.note.text.isEmpty {
                let alike = own.filter { $0.note == lead.note }
                var f = said(.noted(lead.note), sum(alike), alike.count == 1 ? lead.fullName : name)
                f.look = alike
                return f
            }
            if hits.isEmpty, let who = whose.first, let (owner, size) = owner(who, s.diary) {
                var f = said(.yours(nil), size, { if case .program(let n) = owner { n } else { who } }())
                f.act = .open(MacFacts.Topic.map.rawValue)
                f.bars = [Bar(.owner(owner), .size(size))]
                return f
            }
        }
        // Only what bears the name. What merely lies in such a folder, or is spelled much the same, would be a guess.
        guard let first = hits.first(where: \.isNamed) else {
            if let (owner, size) = owner(name, s.diary) {
                var f = said(.yours(nil), size)
                f.bars = [Bar(.owner(owner), .size(size))]
                f.act = .open(MacFacts.Topic.map.rawValue)
                return f
            }
            guard !hits.isEmpty else { return Finding(all.isEmpty && (ignored.isEmpty || ignored.count == words) ? .notFound(name) : .unclear(name)) }
            var f = said(hits.map(\.item).max { $0.size < $1.size }?.inside.map { .noted($0.words) } ?? .yours(nil), sum(hits.map(\.item)))
            f.bars = top(hits.map(\.item))
            return f
        }
        if let app = first.app {
            var f = said(.app(app.opened), app.total, app.app.name)
            f.look = app.parts
            return f
        }
        let own = hits.filter { $0.isNamed && $0.app == nil }.map(\.item)
        return weigh(own, first.item, own.count == 1 ? first.item.fullName : name)
    }
    static func weigh(_ own: [CleanItem], _ first: CleanItem, _ called: String) -> Finding {
        func said(_ j: Judgement, _ size: Int64) -> Finding { Finding(.may(j, name: called, size: size)) }
        // One of them that must stay decides for all, unless the rest can be told apart.
        let open = own.filter { $0.verdict != .blocked }
        guard let lead = open.max(by: { $0.size < $1.size }) else { return said(.no(first.note), sum(own)) }
        let alike = open.filter { $0.verdict == lead.verdict && Reason.of($0) == Reason.of(lead) }
        var f: Finding
        switch (lead.verdict, Reason.of(lead)) {
        case (.safe, let r?): f = said(.yes(r), sum(alike)); f.safe = alike
        case (_, let r?): f = said(.careful(r), sum(alike)); f.look = alike
        // Told, and nothing to tick: only the page itself, where the row says the same, lets them.
        case (_, nil) where lead.inside != nil: f = said(lead.inside.map { .noted($0.words) } ?? .careful(.builds), sum(alike))
        // Cubeam knows what it is and says so, but not whether it is still wanted.
        case (_, nil) where lead.kind.isMadeByTools && !lead.note.text.isEmpty: f = said(.noted(lead.note), sum(alike)); f.look = alike.count <= 12 ? alike : [lead]
        default: f = said(.yours(alike.compactMap(\.lastUsed).max()), sum(alike)); f.look = alike.count <= 12 ? alike : []
        }
        f.look.removeAll { $0.inside != nil }
        if alike.count > 1 { f.bars = top(alike) }
        // A backup is weighed and named, but there is nothing to tick.
        if (f.safe + f.look).contains(where: Backups.holds) { (f.kind, f.safe, f.look) = (.may(.backup, name: called, size: sum(alike)), [], []) }
        return f
    }
    /// Every word they said stands in its name or in its place. The search also reads remarks, and "Tizimi örnatilmagan, oçilmaydi" is no name.
    private static func bears(_ hit: SearchIndex.Hit, _ query: SmartQuery, _ home: URL) -> Bool {
        let i = hit.item, path = i.url.path.hasPrefix(home.path) ? String(i.url.path.dropFirst(home.path.count)) : i.url.path
        let said = SmartQuery.fold([i.name, path, hit.app?.bundleID ?? ""].joined(separator: " ")), parts = said.split { !$0.isLetter && !$0.isNumber }
        return query.parts.allSatisfy { p in
            guard case .text(let w) = p.rule else { return true }
            let forms = SmartQuery.spellings(w)
            return w.count >= 4 && said.contains(w) || forms.contains { f in parts.contains { $0 == f } || SmartQuery.isSure(f, of: w) && parts.contains { $0.hasPrefix(f) } }
                || SmartQuery.synonyms(w).contains { s in parts.contains { $0.hasPrefix(s) } }
        }
    }
}

extension Finding.Source {
    func isOpen(_ i: CleanItem) -> Bool { i.note == JunkScanner.open || JunkScanner.isOpen(i.url, running) }
}

private extension CleanItem.Kind {
    /// Not a file the person made, and its row says what it is.
    var isMadeByTools: Bool { switch self { case .junk, .developer, .tool, .simulator, .agent, .pieces, .buildCache, .worktree: true; default: false } }
}

private extension Program {
    /// In gigabytes, so that it can be weighed like the others.
    var heldMemory: Double { Double(memory) / 1e9 }
}
