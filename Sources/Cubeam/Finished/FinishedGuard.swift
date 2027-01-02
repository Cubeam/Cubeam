import AppKit
import CubeamCore
import Observation

/// Lives in the menu bar and notices when the work in a worktree is done, or when space runs short. It says a word and waits for an answer: without one nothing goes.
/// The looking and the erasing are done by the main program, for a moment at a time.
@MainActor @Observable
final class FinishedGuard {
    /// What the small window shows.
    enum Scene: Equatable {
        case room(RoomRule.Word, free: Int64, RoomOffer)
        /// Work that has been sent or merged. One is asked about by name, several in a list.
        case ask([FinishedWork])
        case onlyHere(FinishedWork)
        case busy(isBack: Bool)
        case done(FinishedOutcome)
        case back([String], withFiles: Bool)
        case trouble(isBack: Bool, String)
        /// About an app in the Trash. There is one window and one line of questions, so the two kinds never stand in each other's way; see `LeftGuard`.
        case left(LeftScene)

        var isQuestion: Bool { switch self { case .room, .ask, .onlyHere, .left(.ask): true; default: false } }
        var isBusy: Bool { switch self { case .busy, .left(.busy): true; default: false } }
        var isLeft: Bool { if case .left = self { true } else { false } }
    }

    private(set) var scene: Scene?
    /// Which one is being erased, and how many there are.
    private(set) var step: (now: Int, all: Int)?
    /// The window is there. A question nobody answered goes on without it, and the icon stays apart.
    private(set) var isShown = false
    var isApart: Bool { scene?.isQuestion == true }
    var isWaiting: Bool { isApart && !isShown }
    /// The low space offer as a list, and what is ticked in it.
    var isList = false
    var chosen: Set<String> = []
    var withCaches = true

    @ObservationIgnored var show: (() -> Void)?
    @ObservationIgnored var hide: (() -> Void)?
    /// The pointer is over the window: whoever reads is not hurried.
    @ObservationIgnored var isPointed: () -> Bool = { false }
    /// The large panel is open. The small window waits until it is closed.
    @ObservationIgnored var isCovered: () -> Bool = { false }
    @ObservationIgnored private var isHeldBack = false
    /// The icon has to be drawn anew.
    @ObservationIgnored var changed: (() -> Void)?

    @ObservationIgnored let store = FinishedStore()
    var limitBytes: Int64 { store.limitBytes }
    @ObservationIgnored private var rule: RoomRule
    @ObservationIgnored private var book: AskBook
    @ObservationIgnored private var works: [String: FinishedWork] = [:]
    @ObservationIgnored private var events: RepoEvents?
    @ObservationIgnored private var watched: [String] = []
    /// When each project is looked at next, and how often it was since git last wrote there.
    @ObservationIgnored private var next: [String: Date] = [:]
    @ObservationIgnored private var paces: [String: Int] = [:]
    /// Worktrees whose files have to be gone through, and on whose word they would go.
    @ObservationIgnored private var due: [String: (at: Date, way: FinishedWay, tries: Int)] = [:]
    /// Asked about while something else is in the window.
    @ObservationIgnored private var queue: [Scene] = []
    /// Asking was ticked just now. What was finished before that is no news, and waits until space is short.
    @ObservationIgnored private var asked = false
    @ObservationIgnored private var unsettled: Set<String> = []
    @ObservationIgnored private var isLooking = false
    @ObservationIgnored private var isJudging = false
    @ObservationIgnored private var isOffering = false
    /// There was nothing to offer. Not worth another look before this.
    @ObservationIgnored private var emptyUntil = Date.distantPast
    /// Projects git could not read at the last look. Nothing is forgotten about them.
    @ObservationIgnored private var unread: Set<String> = []
    @ObservationIgnored private var tidied = Date.distantPast
    @ObservationIgnored private var leaving: Task<Void, Never>?
    @ObservationIgnored private var ticking: Task<Void, Never>?

    init() { (rule, book, asked) = (store.rule, store.book, store.asks) }

    // MARK: Watching

    /// Called with every look at the disk, once in twenty seconds, and when a setting has changed.
    func tick(free: Int64?, now: Date = .now) {
        guard store.isOn else {
            // What was cut in two is put right also when nothing is watched any more.
            if tidied == .distantPast { tidied = now; Task { let _: Bool? = await FinishedWords.ask(.tidy, true) } }
            return stop()
        }
        follow(now)
        if now.timeIntervalSince(tidied) > 86_400 {
            if tidied != .distantPast, !works.isEmpty, unread.isEmpty { book.forget(exceptFor: Set(works.keys)); store.book = book }
            tidied = now
            Task {
                let _: Bool? = await FinishedWords.ask(.tidy, true)
                // The list of projects. Without the right to look around, it stays as the main app last found it.
                if store.searched.map({ now.timeIntervalSince($0) > 86_400 }) ?? true { let _: Bool? = await FinishedWords.ask(.find, true, limit: 900) }
            }
        }
        look(now)
        judge(now)
        if let free { room(free, now) }
    }
    /// Settings were changed in the main app.
    func reload() {
        guard store.isOn else { return stop() }
        if store.asks, !asked { unsettled = Set(store.repositories) }
        (book, asked, emptyUntil) = (store.book, store.asks, .distantPast)
        // A question goes together with the switch that let it be asked.
        queue.removeAll { !isWanted($0) }
        if let scene, !isWanted(scene) { close(scene: nil) }
        next = [:]
        tick(free: DiskSpace.current(at: .homeDirectory)?.free)
    }

    private func isWanted(_ s: Scene) -> Bool { switch s { case .room: store.tellsRoom; case .ask: store.asks; default: true } }

    private func stop() {
        guard events != nil || scene.map({ !$0.isLeft }) == true || queue.contains(where: { !$0.isLeft }) else { return }
        events = nil; watched = []; works = [:]; next = [:]; due = [:]; queue.removeAll { !$0.isLeft }
        if let scene, !scene.isLeft, !scene.isBusy { close(scene: nil) }
    }

    private func follow(_ now: Date) {
        let all = store.repositories
        guard all != watched else { return }
        watched = all
        for r in all where next[r] == nil { next[r] = now }
        next = next.filter { all.contains($0.key) }
        works = works.filter { all.contains($0.value.repository) }
        events = RepoEvents(all) { [weak self] hit in Task { @MainActor in self?.heard(hit) } }
    }
    private func heard(_ hit: [String: RepoEvents.Kind]) {
        for (r, kind) in hit {
            // A commit alone changes nothing on GitHub, and an agent makes many of them.
            if kind == .server { paces[r] = 0; next[r] = .now } else { next[r] = min(next[r] ?? .distantFuture, .now + 20) }
        }
        look(.now)
        schedule()
    }

    /// A pull request leaves no trace on this Mac, so after a push GitHub is asked a few times, further apart each time.
    private static let paces: [Double] = [8, 15, 30, 60, 120, 300]
    private func pace(_ repository: String, _ now: Date) -> Date {
        let mine = works.values.filter { $0.repository == repository }, i = paces[repository]
        var wait = 3600.0
        // Merges are asked about only where somebody waits for one.
        if mine.contains(where: { $0.stage == .sent || $0.pull?.state == .draft }), store.asks || store.goesWhenMerged { wait = 300 }
        if let i, i < Self.paces.count, mine.contains(where: { $0.stage != .merged }) { wait = min(wait, Self.paces[i]); paces[repository] = i + 1 } else { paces[repository] = nil }
        return now.addingTimeInterval(wait >= 300 && ProcessInfo.processInfo.isLowPowerModeEnabled ? wait * 3 : wait)
    }

    private func look(_ now: Date) {
        let these = watched.filter { next[$0].map { $0 <= now } ?? true }
        guard !these.isEmpty, !isLooking else { return }
        isLooking = true
        Task {
            let look: FinishedDesk.Look? = await FinishedWords.ask(.look, these)
            isLooking = false
            let now = Date.now
            guard store.isOn else { return }
            guard let look else { for r in these { next[r] = now.addingTimeInterval(300) }; return }
            unread = unread.subtracting(these).union(look.unread)
            works = works.filter { !these.contains($0.value.repository) || look.unread.contains($0.value.repository) }
            for w in look.works { works[w.path] = w }
            for r in these { next[r] = pace(r, now) }
            due = due.filter { works[$0.key]?.stage != nil }
            let old = look.works.filter { unsettled.contains($0.repository) && $0.stage != nil && book.isDue($0) }
            if !old.isEmpty { for w in old { book.passed(w) }; store.book = book }
            unsettled.subtract(these)
            for w in look.works { consider(w, now) }
            refresh()
            judge(now)
            schedule()
        }
    }

    /// On whose word a finished worktree could go by the ticked boxes and by what was answered before. nil when it is nobody's business.
    private func way(_ w: FinishedWork) -> FinishedWay? {
        // Whoever was told "no" or was brought back is left alone.
        guard let stage = w.stage, w.pull != nil, !book.isKept(w) else { return nil }
        if stage == .merged, store.goesWhenMerged { return .merged }
        // "Always yes" is an answer to the question. Without the question it means nothing.
        if store.asks, store.always.contains(w.repository) { return book.isPutOff(w) ? nil : .always }
        return store.asks && (book.isDue(w) || book.isWaiting(w)) ? .asked : nil
    }
    private func consider(_ w: FinishedWork, _ now: Date) {
        guard let way = way(w) else { due[w.path] = nil; return }
        if due[w.path]?.way != way { due[w.path] = (now, way, 0) }
    }

    private func judge(_ now: Date) {
        // An answer or a setting may have changed it since.
        for path in due.keys { if let w = works[path] { consider(w, now) } else { due[path] = nil } }
        let asked = Set(waiting.map(\.path)), these = due.filter { $0.value.at <= now && !($0.value.way == .asked && asked.contains($0.key)) }.keys.compactMap { works[$0] }
        guard !these.isEmpty, !isJudging, scene?.isBusy != true else { return }
        isJudging = true
        Task {
            let judged: [FinishedWork] = await FinishedWords.ask(.judge, these, limit: 900) ?? []
            isJudging = false
            let now = Date.now
            var questions: [FinishedWork] = [], silent: [FinishedWay: [FinishedWork]] = [:]
            for w in these where !judged.contains(where: { $0.path == w.path }) { due[w.path]?.at = now.addingTimeInterval(600) }
            for w in judged {
                guard let d = due[w.path], way(w) == d.way else { continue }
                works[w.path]?.size = w.size
                if d.way == .asked ? FinishedWay.mayAsk(w, at: now) : d.way.allows(w, at: now) {
                    due[w.path] = nil
                    if d.way == .asked { questions.append(w) } else { silent[d.way, default: []].append(w) }
                    continue
                }
                // Soon again while an agent is about to finish; later when something in it has to change first.
                let tries = d.tries + 1, soon = min(300, 8 * pow(1.7, Double(tries)))
                let quiet = d.way == .asked ? 121 : d.way.quietTime
                // Quiet long enough and still not allowed: a file of its own, or a program inside. Going through all the files again is dear.
                let wait: Double = w.stay == .working && d.way == .asked ? soon : !w.isFinished ? 600 : w.quiet(at: now) < quiet ? max(5, quiet - w.quiet(at: now)) : w.onlyHere.isEmpty ? min(21_600, 300 * pow(2, Double(min(tries, 8)))) : 21_600
                due[w.path] = (now.addingTimeInterval(wait), d.way, tries)
            }
            if !questions.isEmpty { ask(questions) }
            for (way, w) in silent {
                let out: FinishedOutcome? = await FinishedWords.ask(.erase, FinishedOrder(w, way), limit: 1800)
                for g in out?.gone ?? [] { works[g.path] = nil }
                // Something came in between. In an hour it may be quiet again.
                for w in w where out?.gone.contains(where: { $0.path == w.path }) != true { due[w.path] = (now.addingTimeInterval(3600), way, 0) }
            }
            schedule()
        }
    }

    /// The disk is looked at every twenty seconds anyway. In between only when something is due sooner.
    private func schedule() {
        ticking?.cancel()
        guard let at = (Array(next.values) + due.values.map(\.at)).min(), at.timeIntervalSinceNow < 20 else { return }
        ticking = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1, at.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.tick(free: nil)
        }
    }

    // MARK: Asking

    /// Those a question is open about, shown or not.
    private var waiting: [FinishedWork] {
        ([scene].compactMap(\.self) + queue).flatMap { s -> [FinishedWork] in switch s { case .ask(let w): w; case .onlyHere(let w): [w]; default: [] } }
    }

    private func ask(_ new: [FinishedWork]) {
        // Asked before the menu bar was started anew: the icon says so, and no window opens for it a second time.
        let isNew = new.contains { !book.isWaiting($0) }
        for w in new { book.asked(w) }
        store.book = book
        if case .ask(let old) = scene {
            scene = .ask(old + new)
            chosen.formUnion(new.map(\.path))
            if isNew { appear() }
        } else if let i = queue.firstIndex(where: { if case .ask = $0 { true } else { false } }), case .ask(let old) = queue[i] { queue[i] = .ask(old + new) }
        else if scene != nil { queue.append(.ask(new)) } else { open(.ask(new), isShown: isNew) }
    }

    /// What is still true of an open question: a worktree may have gone or been merged meanwhile, or was answered about in another window.
    private func fresh(_ s: Scene) -> Scene? {
        guard case .ask(let all) = s else { return s }
        let left = all.compactMap { old -> FinishedWork? in
            guard book.isWaiting(old), let now = works[old.path], now.stage != nil, now.head == old.head else { return nil }
            var w = old
            (w.stage, w.pull) = (now.stage, now.pull)
            return w
        }
        return left.isEmpty ? nil : .ask(left)
    }
    private func refresh() {
        queue = queue.compactMap(fresh)
        guard let s = scene, case .ask = s else { return }
        if let new = fresh(s) { if new != s { scene = new } } else { close(scene: nil) }
    }

    private func room(_ free: Int64, _ now: Date) {
        let limit = store.limitBytes, had = rule.hasSpoken, word = rule.word(free: free, limit: limit, now: now)
        if had != rule.hasSpoken { store.rule = rule }
        guard store.tellsRoom else { return }
        // Somebody made room meanwhile.
        if case .room(_, _, _) = scene, !isShown, free > limit + 1_000_000_000 { close(scene: nil) }
        guard let word, !isOffering, !isShown, scene?.isBusy != true, now >= emptyUntil else { return }
        isOffering = true
        Task {
            defer { isOffering = false }
            // At the very start nothing has been looked at yet.
            for _ in 0..<60 where isLooking || works.isEmpty && !watched.isEmpty && next.values.contains(where: { $0 <= .now }) { try? await Task.sleep(for: .seconds(1)) }
            let offer: RoomOffer? = await FinishedWords.ask(.room, FinishedWords.Room(works: works.values.filter { !book.isBack($0) }, goal: RoomRule.goal(free: free, limit: limit)), limit: 900)
            guard let offer, offer.isWorthIt else { emptyUntil = .now.addingTimeInterval(1800); return }
            // That took a while. Whoever is reading or erasing something by now is not interrupted.
            guard !isShown, scene?.isBusy != true else { emptyUntil = .now.addingTimeInterval(60); return }
            rule.said(word, free: free)
            store.rule = rule
            if let s = scene { if case .ask = s { queue.insert(s, at: 0) } else if s.isLeft { queue.append(s) } }
            open(.room(word, free: free, offer), isShown: true)
        }
    }

    // MARK: Apps in the Trash

    /// One of those came in while something else was in the window.
    @ObservationIgnored private var unseen = false
    /// A word about an app in the Trash. Whoever is reading something else reads on, and this comes after it.
    func put(_ s: LeftScene) {
        switch (scene, s) {
        // What came of an answer takes the place of the question, and so does the question itself when there is more to ask about.
        case (nil, _), (.left, .busy), (.left, .done), (.left, .undone), (.left, .trouble), (.left(.ask), .ask), (.left(.done), .returned):
            if case .ask = s { dropQuestions() }
            open(.left(s), isShown: true)
        // A question nobody answered gives way and comes again later.
        case (let old?, _) where !isShown && old.isQuestion:
            if case .ask = s { dropQuestions() }
            queue.insert(old, at: 0)
            open(.left(s), isShown: true)
        default:
            if case .ask = s { dropQuestions() }
            queue.append(.left(s))
            unseen = true
        }
    }
    /// The new one speaks of the same apps too.
    private func dropQuestions() { queue.removeAll { if case .left(.ask) = $0 { true } else { false } } }
    /// The apps a question is open about, shown or not.
    var askedLeft: [LeftOffer] { ([scene].compactMap(\.self) + queue).flatMap { s -> [LeftOffer] in if case .left(.ask(let o)) = s { o } else { [] } } }
    /// Those of them that are not in the Trash any more, or that somebody has put in again.
    func forget(_ isOver: (LeftOffer) -> Bool) {
        queue = queue.compactMap { s in if case .left(.ask(let o)) = s { let rest = o.filter { !isOver($0) }; return rest.isEmpty ? nil : .left(.ask(rest)) } else { return s } }
        guard case .left(.ask(let o)) = scene else { return }
        let rest = o.filter { !isOver($0) }
        if rest.isEmpty { close(scene: nil) } else if rest.count < o.count { scene = .left(.ask(rest)); chosen.formIntersection(rest.flatMap { [$0.files, $0.inner, $0.yours].compactMap { $0?.item } }) }
    }
    /// The question was answered.
    func leave() { close(scene: nil) }

    // MARK: The window

    private func open(_ s: Scene, isShown: Bool) {
        isList = false
        switch s {
        case .room(_, _, let o): chosen = o.chosen; withCaches = !o.caches.isEmpty
        case .ask(let w): chosen = Set(w.map(\.path))
        // What comes back by itself is ticked, the memory of an app never.
        case .left(.ask(let o)): chosen = Set(o.compactMap { $0.files?.item })
        default: break
        }
        if s.isLeft { unseen = false }
        scene = s
        if isShown { appear() } else { changed?() }
    }
    private func appear() {
        if isCovered() { isHeldBack = true; changed?(); return }
        isHeldBack = false
        isShown = true
        show?()
        changed?()
        startLeaving()
    }
    /// Half a minute for a question, ten seconds for a result.
    private func startLeaving() {
        leaving?.cancel()
        guard isShown, let scene, !scene.isBusy else { return }
        var wait: Double = scene.isQuestion ? 30 : 10
        leaving = Task { [weak self] in
            repeat {
                try? await Task.sleep(for: .seconds(wait))
                wait = 5
            } while !Task.isCancelled && self?.isPointed() == true
            if !Task.isCancelled { self?.putAside() }
        }
    }
    /// Nobody answered. The question stays with the icon, a result is over.
    func putAside() {
        guard isShown, let scene else { return }
        guard scene.isQuestion else { return close(scene: nil) }
        // Nobody has seen the next one yet, and this one can wait behind it.
        if let i = queue.firstIndex(where: { unseen && $0.isLeft }) { unseen = false; let next = queue.remove(at: i); queue.append(scene); return open(next, isShown: true) }
        isShown = false; leaving?.cancel(); hide?(); changed?()
    }
    /// The icon was clicked while a question waits.
    func bringBack() { if isWaiting { appear() } }
    /// The large panel was closed.
    func comeForward() { if isHeldBack, scene != nil { appear() } }

    private func close(scene after: Scene?) {
        leaving?.cancel()
        isHeldBack = false
        queue = queue.compactMap(fresh)
        if let after = after ?? (queue.isEmpty ? nil : queue.removeFirst()) { open(after, isShown: true); return }
        scene = nil
        if isShown { isShown = false; hide?() }
        changed?()
    }

    // MARK: Answers

    func later() {
        switch scene {
        case .ask(let all):
            for w in all { book.refused(w) }
            store.book = book
        case .onlyHere(let w): book.neverAsk(w); store.book = book
        default: break
        }
        close(scene: nil)
    }

    func yes() { yes(always: false) }
    private func yes(always: Bool) {
        switch scene {
        case .room(_, _, let o):
            // Erasing begins with what was seen; each is judged once more by the main program.
            let going = o.works.filter { chosen.contains($0.path) }
            run(FinishedOrder(going, .listed, caches: withCaches ? o.caches : []))
        case .ask(let all):
            // All of them are answered now, those left unticked as well. One that does not go is not asked about over and over.
            // Where the answer is always yes, it goes by itself later.
            for w in all where !always || !chosen.contains(w.path) { book.refused(w) }
            store.book = book
            run(FinishedOrder(all.filter { chosen.contains($0.path) }, .asked))
        case .onlyHere(let w): run(FinishedOrder([w], .asked, evenOnlyHere: true))
        default: break
        }
    }
    /// Yes, and from now on without asking in this project.
    func always() {
        guard case .ask(let all) = scene, let first = all.first else { return }
        if !store.always.contains(first.repository) { store.always += [first.repository]; BarControl.tellChanged() }
        yes(always: true)
    }
    func undo() {
        guard case .done(let out) = scene else { return }
        leaving?.cancel()
        scene = .busy(isBack: true)
        // Before they stand there again, so that nobody can take them for finished work in between.
        for g in out.gone { book.cameBack(g) }
        store.book = book
        Task {
            let answer: FinishedDesk.Returned? = await FinishedWords.ask(.back, out.gone.map(\.id), limit: 1800)
            let back = out.gone.filter { answer?.back.contains($0.id) == true }
            BarControl.tellChanged()
            if let answer, answer.failed.isEmpty { open(.back(back.map(\.name), withFiles: back.contains { !$0.files.isEmpty }), isShown: true) }
            else { open(.trouble(isBack: true, answer?.failed.values.first ?? tr("Amal yakunlanmadi. Qayta urinib köring")), isShown: true) }
        }
    }

    private func run(_ order: FinishedOrder) {
        guard !order.works.isEmpty || !order.caches.isEmpty else { return later() }
        leaving?.cancel()
        scene = .busy(isBack: false)
        let all = order.works.count + order.caches.count
        step = (0, all)
        Task {
            let out = await FinishedWords.erase(order) { n in if self.step != nil { self.step = (n, all) } }
            step = nil
            guard let out else { return open(.trouble(isBack: false, tr("Amal yakunlanmadi. Qayta urinib köring")), isShown: true) }
            for g in out.gone { works[g.path] = nil }
            BarControl.tellChanged()
            // A question about one file for each worktree that has such.
            if order.way == .asked { queue.insert(contentsOf: out.onlyHere.map(Scene.onlyHere), at: 0) }
            if !out.gone.isEmpty || out.caches > 0 { return open(.done(out), isShown: true) }
            if !queue.isEmpty { return close(scene: nil) }
            open(.trouble(isBack: false, out.failed.values.first ?? tr("Işi hali tugamagan")), isShown: true)
        }
    }

    #if DEBUG
    /// For pictures: a scene without anything behind it.
    func pretend(_ s: Scene, isList: Bool = false, step: (now: Int, all: Int)? = nil) { open(s, isShown: true); leaving?.cancel(); self.isList = isList; self.step = step }
    #endif
}
