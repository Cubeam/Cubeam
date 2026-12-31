import Foundation

/// An answer with what can be done about it. Cubeam's own, or the AI's after every pointer in it was checked:
/// then the texts are the AI's; things, sizes and what may be done with them are always Cubeam's.
public struct Plan: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// Things to move to the Trash, through the same list, question and checks as everywhere else.
        case clean([CleanItem])
        /// Another section of Cubeam, where the person goes on by hand.
        case open(String)
        /// The person points at the folder they mean.
        case pick
        case quit([Program])
        case stop([Listener])
        /// Words only.
        case advice
    }
    public struct Step: Sendable, Equatable, Identifiable {
        public let id: Int
        public let kind: Kind
        public let title: String, why: String
        /// Not needed for the goal, only there to choose from. It stays shut.
        public let isExtra: Bool
        public init(id: Int, kind: Kind, title: String, why: String = "", isExtra: Bool = false) { self.id = id; self.kind = kind; self.title = title; self.why = why; self.isExtra = isExtra }
        public var items: [CleanItem] { if case .clean(let i) = kind { i } else { [] } }
    }

    /// One line beside the answer: a name, its figure, and how long it is beside the longest.
    public struct Bar: Sendable, Equatable {
        public let name: String, figure: String, share: Double
        public init(name: String, figure: String, share: Double) { self.name = name; self.figure = figure; self.share = share }
    }

    public var answer: String
    /// What the answer rests on, in one or two sentences.
    public var detail = ""
    public var bars: [Bar] = []
    /// What the lines count, where the answer does not say it.
    public var barsTitle = ""
    /// Who filled the disk most in the last week, and by how much.
    public var eater: Bar?
    /// Cubeam knew it by itself: nothing was sent and nothing was paid.
    public var isOwn = false
    /// It says that it does not know.
    public var isUnsure = false
    /// What should be free in the end, when it is room they are after.
    public var goal: RoomGoal?
    /// Which of its words are sums, and so follow every tick.
    public enum Sum: Sendable { case none, answer, words }
    public var sum = Sum.none
    /// Room is what they want, and nothing in the Trash gives any. So one yes covers the whole way.
    public var isForGood = false
    public var steps: [Step]
    public var followups: [String]
    /// Pointers that led nowhere. Such a thing was never offered, so it was left out.
    public var ignored: Int
    public init(answer: String, goal: RoomGoal? = nil, steps: [Step] = [], followups: [String] = [], ignored: Int = 0) {
        self.answer = answer; self.goal = goal; self.steps = steps; self.followups = followups; self.ignored = ignored
    }

    /// Sections a step may lead to, by the words the AI is given.
    static let places = ["agents", "developer", "junk", "large", "copies", "apps", "map", "history"]

    // MARK: Reading the answer

    /// nil when it is not the shape that was asked for.
    /// Its goal is taken as a wish, and only when there is a disk to hold it against. What the ticks add up to is counted here, never there.
    public static func read(_ text: String, offer: [MacFacts.Row], disk: DiskSpace? = nil) -> Plan? {
        guard let j = JSON(text), let answer = j["answer"]?.string, case .array(let raw)? = j["steps"] else { return nil }
        let targets = Dictionary(offer.map { ($0.id, $0.target) }, uniquingKeysWith: { a, _ in a })
        let head = headline(j)
        var plan = Plan(answer: head.isEmpty ? tidy(answer, 900) : head)
        if !head.isEmpty { plan.detail = tidy(answer, 900) }
        if let disk, let gb = j["goal_gb"]?.number { plan.goal = RoomGoal.of(gigabytes: gb, disk) }
        plan.isForGood = plan.goal != nil
        plan.followups = Array((j["next"]?.array ?? []).compactMap(\.string).map { tidy($0, 48) }.filter { !$0.isEmpty }.prefix(3))

        var taken: Set<String> = []
        // A worktree goes whole or only its caches do, whichever was named first.
        var whole: Set<String> = [], partly: Set<String> = [], named: Set<String> = []
        for s in raw.prefix(5) {
            let title = tidy(s["title"]?.string ?? "", 90), why = tidy(s["why"]?.string ?? "", 260)
            let ids = (s["ids"]?.array ?? []).compactMap(\.string).filter { taken.insert($0).inserted || places.contains($0) }
            var kind: Kind?, found = 0
            switch s["kind"]?.string {
            case "clean":
                var items: [CleanItem] = []
                for id in ids {
                    guard case .items(let all)? = targets[id] else { continue }
                    found += 1
                    for i in all where i.verdict != .blocked && !Backups.holds(i) && i.inside == nil {
                        if let parent = i.parentID { if whole.contains(parent) { continue }; partly.insert(parent) } else {
                            if partly.contains(i.id) { continue }
                            whole.insert(i.id)
                        }
                        // One folder can stand in two rows, as a cache and as what an app left. It is counted once, where it was named first.
                        let paths = i.places.isEmpty ? [i.id] : i.places
                        if !named.isSuperset(of: paths) { items.append(i) }
                        named.formUnion(paths)
                    }
                }
                if !items.isEmpty { kind = .clean(items) }
            case "quit":
                let all = ids.compactMap { id -> Program? in if case .program(let p)? = targets[id], p.canBeAskedToQuit { p } else { nil } }
                found = all.count
                if !all.isEmpty { kind = .quit(all) }
            case "stop":
                let all = ids.compactMap { id -> Listener? in if case .server(let l)? = targets[id] { l } else { nil } }
                found = all.count
                if !all.isEmpty { kind = .stop(all) }
            case "open":
                if let place = ids.first(where: places.contains) { kind = .open(place); found = ids.count }
            case "advice":
                found = ids.count
                if !title.isEmpty { kind = .advice }
            default: break
            }
            plan.ignored += ids.count - found
            // A step that was to do something and has nothing left to do it with would only confuse.
            guard let kind, !title.isEmpty else { continue }
            plan.steps.append(Step(id: plan.steps.count, kind: kind, title: title, why: why))
        }
        return plan
    }

    /// The part that can be shown while the rest is still being written.
    public struct Draft: Sendable, Equatable {
        public var headline = "", answer = "", titles: [String] = []
        public init() {}
    }
    public static func draft(_ text: String) -> Draft {
        var d = Draft()
        guard let j = JSON.partial(text) else { return d }
        d.headline = headline(j)
        d.answer = tidy(j["answer"]?.string ?? "", 900)
        d.titles = (j["steps"]?.array ?? []).prefix(8).compactMap { $0["title"]?.string }.map { tidy($0, 90) }.filter { !$0.isEmpty }
        return d
    }

    /// The AI thinks, Cubeam counts. Its goal may be higher than `aim`, what they need by the figures, but never lower,
    /// and where its choice does not add up to it, what is missing is put beside it. `turnedDown`: proposed before in this conversation.
    /// `takesGoal`: they said something from which an amount can follow. Without that the AI's figure is made up, and only Cubeam's own counts.
    public func weighed(_ aim: RoomGoal?, _ s: Finding.Source, without turnedDown: Set<String> = [], takesGoal: Bool = true, now: Date = .now) -> Plan {
        var plan = self
        plan.goal = takesGoal ? aim?.atLeast(goal) ?? goal : aim
        plan.isForGood = plan.goal != nil
        guard let goal = plan.goal else { return plan }
        let more = Finding.more(for: goal, beside: steps.flatMap(\.items), without: turnedDown, s, now: now)
        if !more.isEmpty { plan.steps.append(.init(id: (steps.map(\.id).max() ?? -1) + 1, kind: .clean(more), title: tr("Qöşimça fayllar"), why: tr("Öçiriladiganlarini tanlang."))) }
        guard let free = s.disk?.free else { return plan }
        let all = Finding.sum(plan.steps.flatMap(\.items))
        // Whoever named an amount that will not fit hears that first, whatever the AI put there.
        let isShort = aim != nil && !goal.isMet(free, adding: all) && free + all < goal.want
        if detail.isEmpty { plan.detail = answer }
        if detail.isEmpty || isShort { plan.sum = .answer }
        plan.answer = plan.head(free, ticked: Finding.sum(plan.steps.flatMap(\.items).filter(\.preselected)), of: all)
        return plan
    }
    /// The large words as things stand: `ticked` of the `offered` go.
    public func head(_ free: Int64, ticked: Int64, of offered: Int64) -> String { sum == .none ? answer : goal?.headline(free, ticked: ticked, of: offered) ?? answer }
    /// What the answer rests on, as things stand.
    public func ground(_ free: Int64, ticked: Int64, of offered: Int64) -> String {
        [sum == .words ? goal?.detail(free, ticked: ticked, of: offered) : nil, detail].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The large words. Where room is wanted an amount in them would be the AI's own sum, and sums are made here: such a headline is left out.
    private static func headline(_ j: JSON) -> String {
        let s = tidy(j["headline"]?.string ?? "", 90)
        return (j["goal_gb"]?.number ?? 0) > 0 && s.contains(/[0-9]\s?(GB|MB|TB|ГБ|МБ|ТБ|Гб|gigabyte|гигабайт)/.ignoresCase()) ? "" : s
    }

    /// Plain words: no marks of formatting, no hidden letters, and the old spelling of ö and ğ brought to the new one.
    static func tidy(_ s: String, _ limit: Int) -> String {
        var t = s.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
        if Language.current == .uz {
            for mark in ["ʻ", "‘", "'", "`", "’", "ʼ"] {
                for (old, new) in [("o", "ö"), ("O", "Ö"), ("g", "ğ"), ("G", "Ğ")] { t = t.replacingOccurrences(of: old + mark, with: new) }
            }
            // "Google'da", "Mac-da"
            let mark = "\u{02BC}"
            t = t.replacing(/(\p{L})['’‘ʻ](?=\p{L})/) { String($0.1) + mark }.replacing(/\b(Mac|Google|iCloud|Xcode|Docker)-(?=(da|dan|ga|ni|ning|dagi)\b)/) { String($0.1) + mark }
            t = UzbekSpelling.mend(t)
        }
        return MacFacts.tidy(t, limit: limit)
    }
}
