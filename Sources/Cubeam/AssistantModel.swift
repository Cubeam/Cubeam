import AppKit
import CubeamCore
import SwiftUI

/// Whatever Cubeam can tell from its own figures it answers at once, without a key and without a cent. What needs judgement
/// goes to the person's own AI, which can only point at rows it was shown; ticking, confirming and removing stay where they always were.
@MainActor @Observable
final class AssistantModel {
    enum Stage: Equatable { case connect, ask, gather, review, waiting, plan }

    private(set) var stage: Stage
    var question = ""
    /// What is being answered, or was.
    private(set) var asked = ""
    /// Goes up each time ⌘K asks for the keyboard.
    var focus = 0
    /// Why the last try failed, said under the field.
    private(set) var trouble: Phrase?
    private(set) var troubleIsKey = false

    @ObservationIgnored weak var app: AppModel?
    @ObservationIgnored private var task: Task<Void, Never>?
    private var section: SectionModel { app![.assistant] }

    init() {
        let known = AIProvider.offered.filter(Self.keys.has)
        connected = known
        resting = AIProvider.allCases.filter { !$0.isOffered && Self.keys.has($0) }
        let last = UserDefaults.standard.string(forKey: "ai.provider").flatMap(AIProvider.init)
        let p = last.flatMap { known.contains($0) ? $0 : nil } ?? known.first
        provider = p
        model = Self.remembered(p ?? .claude)
        spending = Spending(UserDefaults.standard.dictionary(forKey: "ai.spent") as? [String: Double] ?? [:])
        stage = .ask
        goesUnasked = p.map { UserDefaults.standard.bool(forKey: Self.unasked($0)) } ?? false
        refused = Set(UserDefaults.standard.stringArray(forKey: "ai.refused") ?? [])
    }

    // MARK: The key

    private(set) var connected: [AIProvider]
    /// Their key is here and is not used for now. It is said openly, and goes only when the person removes it.
    private(set) var resting: [AIProvider]
    private(set) var provider: AIProvider?
    private(set) var model: AIModel
    /// Only until it is checked and put into the Keychain.
    var pasted = "" { didSet { if pasted != oldValue { trouble = nil } } }
    /// Said by the person when the key itself does not tell.
    var owner: AIProvider?
    private(set) var isChecking = false

    var pastedKind: PastedKey { PastedKey(pasted) }
    var pastedOwner: AIProvider? { switch pastedKind { case .key(let p) where p.isOffered: p; case .unknown: owner; default: nil } }

    func connect() {
        guard let p = pastedOwner, !isChecking else { return }
        let key = PastedKey.clean(pasted)
        isChecking = true
        trouble = nil
        task = Task {
            let failure = await AIClient(p, key: key, base: Self.server).check()
            isChecking = false
            guard !Task.isCancelled else { return }
            if let failure { trouble = failure.text(p); return }
            guard Self.keys.save(key, for: p) else { trouble = "macOS kalitni Keychainʼga yozişga ruxsat bermadi."; return }
            pasted = ""
            owner = nil
            connected = AIProvider.offered.filter { connected.contains($0) || $0 == p }
            use(p)
            stage = .ask
            focus += 1
            // Somebody asked first and was sent here for a key. What goes out is still shown to them before it goes.
            if let waiting { self.waiting = nil; askAI(waiting) }
        }
    }

    /// Another provider must be asked about anew: what one may see is not agreed for the other.
    func use(_ p: AIProvider, _ m: AIModel? = nil) {
        if p != provider { approved = [] }
        provider = p
        goesUnasked = UserDefaults.standard.bool(forKey: Self.unasked(p))
        model = m ?? Self.remembered(p)
        trouble = nil
        UserDefaults.standard.set(p.rawValue, forKey: "ai.provider")
        if let m { UserDefaults.standard.set(m.id, forKey: "ai.model.\(p.rawValue)") }
    }
    private static func remembered(_ p: AIProvider) -> AIModel { p.model(UserDefaults.standard.string(forKey: "ai.model.\(p.rawValue)")) }

    /// The question that made them want a key.
    @ObservationIgnored private var waiting: String?
    func addKey() { stop(); trouble = nil; stage = .connect; section.phase = .intro }
    func leaveConnecting() {
        pasted = ""
        // The page is told that it went away only after it has faded, and by then a question may already be running.
        guard stage == .connect else { return }
        task?.cancel()
        isChecking = false
        trouble = nil
        waiting = nil
        // An answer that led here is still true.
        stage = plan == nil ? .ask : .plan
        section.phase = plan == nil ? .intro : .results
    }
    func forget(_ p: AIProvider) {
        // Nothing on the screen came from it.
        if resting.contains(p) {
            Self.keys.remove(p)
            resting.removeAll { $0 == p }
            return
        }
        stop()
        Self.keys.remove(p)
        connected.removeAll { $0 == p }
        if provider == p {
            provider = nil
            if let next = connected.first { use(next) }
        }
        startOver()
    }

    // MARK: Money

    private(set) var spending: Spending
    /// What the answer on the screen has cost, by the tokens its provider counted. nil when Cubeam knew it itself.
    private(set) var paid: Double?
    var estimate: Double { model.estimate(letters: ask.letters) }

    /// They have seen what goes and said it may go from now on. Only they can turn it on, and it is one switch to turn off.
    var goesUnasked = false {
        didSet {
            guard goesUnasked != oldValue, let provider else { return }
            UserDefaults.standard.set(goesUnasked, forKey: Self.unasked(provider))
            keepRefused()
        }
    }
    private static func unasked(_ p: AIProvider) -> String { "ai.unasked.\(p.rawValue)" }
    /// What was taken out once stays out, also in the next conversation. The names never leave this Mac.
    private func keepRefused() { UserDefaults.standard.set(goesUnasked ? refused.sorted() : [], forKey: "ai.refused") }

    private func spend(_ dollars: Double) {
        spending.add(dollars)
        UserDefaults.standard.set(spending.months, forKey: "ai.spent")
    }

    // MARK: What will be sent

    private(set) var facts = MacFacts()
    private(set) var scope = (space: true, load: false)
    private(set) var turns: [Asked] = []
    /// Agreed to in this conversation, and taken out in it.
    private var approved: Set<String> = []
    private var refused: Set<String> = []

    var topics: [(topic: MacFacts.Topic, rows: [MacFacts.Row])] {
        let all = Dictionary(grouping: facts.rows, by: \.topic)
        return MacFacts.Topic.allCases.compactMap { t in all[t].map { (t, $0) } }
    }
    func goes(_ row: MacFacts.Row) -> Bool { !refused.contains(row.consent) }
    var going: [MacFacts.Row] { facts.rows.filter(goes) }
    /// Rows nobody has agreed to yet, when others were agreed to before.
    var fresh: Int { approved.isEmpty ? 0 : facts.rows.count { !approved.contains($0.consent) && !refused.contains($0.consent) } }

    func toggle(_ rows: [MacFacts.Row]) {
        let names = rows.map(\.consent)
        if rows.contains(where: goes) { refused.formUnion(names) } else { refused.subtract(names) }
        keepRefused()
    }

    var ask: AIAsk { AIAsk(model: model.id, rules: Plan.rules, message: AIAsk.message(question: asked, earlier: turns, rows: going, language: app?.language ?? .current)) }

    /// From the field to the list of what will be sent, or straight on when all of it was agreed to before.
    func start(_ sentence: String? = nil) {
        let q = (sentence ?? question).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, stage == .ask || stage == .plan else { return }
        asked = q
        question = q
        trouble = nil
        let wish = Wish.of(q)?.after(self.wish, q)
        // What they are about to do is for a head that knows the world, and so is what a thing is: Cubeam can only weigh it.
        let isDeep = Wish.isDeep(q, wish, disk: app?.disk, followsAI: plan?.isOwn == false)
        if let wish, provider == nil || !isDeep { answer(wish) } else if provider != nil { askAI(q) } else { paid = nil; show(.unknown()) }
    }
    /// Also for what Cubeam has answered already, when the person wants to hear more.
    func askAI(_ sentence: String? = nil) {
        let q = sentence ?? asked
        guard !q.isEmpty else { return }
        asked = q
        question = q
        guard provider != nil else { waiting = q; addKey(); return }
        trouble = nil
        scope = MacFacts.scope(of: q)
        gather()
    }

    /// What there should be in the end, known from the first moment and by nothing but arithmetic.
    var aim: RoomGoal? { Wish.of(asked)?.goal(on: app?.disk) }

    /// From Cubeam's own figures. Only the lists this very question needs are read.
    /// `isLast`: the AI has just failed, so it is not asked again.
    private func answer(_ wish: Wish, isLast: Bool = false) {
        guard let app else { return }
        task?.cancel()
        stage = .gather
        section.phase = .intro
        task = Task {
            let lists = Set(wish.lists(disk: app.disk).compactMap { Section(rawValue: $0.rawValue) })
            if !lists.isEmpty { await app.readRest(for: .assistant, only: lists) }
            guard !Task.isCancelled else { return }
            section.phase = .intro
            let vitals = wish.isAboutNow ? await lookAtMac() : nil
            guard !Task.isCancelled else { return }
            var s = source(app)
            s.vitals = vitals
            // Thousands of names may have to be gone through.
            func look(_ s: Finding.Source) async -> Finding { await Task.detached(priority: .userInitiated) { Finding.of(wish, s) }.value }
            var found = await look(s)
            while let missing = found.missing(for: wish, s), !Task.isCancelled {
                switch missing {
                case .owners: s.origins = await app.origins() ?? OriginBook()
                case .bin:
                    let w = app.workspace
                    s.bin = await Task.detached(priority: .userInitiated) { Bin.look(in: w) }.value
                case .app(let id):
                    s.apps += await app.look(at: id)
                    s.asked.insert(id)
                case .lists(let all):
                    await app.readRest(for: .assistant, only: Set(all.compactMap { Section(rawValue: $0.rawValue) }))
                    section.phase = .intro
                    takeLists(&s, app)
                    // Whatever could not be read is not waited for twice.
                    s.read.formUnion(all)
                }
                guard !Task.isCancelled else { return }
                found = await look(s)
            }
            guard !Task.isCancelled else { return }
            // Not on any list of Cubeam's, or not surely what was meant: the AI may still know. Whose a folder is it can only guess.
            if !isLast, found.isLost, provider != nil { if case .whose = wish {} else { askAI(); return } }
            paid = nil
            self.wish = wish
            show(found.plan(isTraced: app.history.isTraced))
        }
    }
    private func source(_ app: AppModel) -> Finding.Source {
        var s = Finding.Source(home: app.workspace.home)
        (s.disk, s.diary, s.forecast) = (app.disk, app.history.diary, app.history.forecast)
        takeLists(&s, app)
        let sets = app[.copies].groups.flatMap(\.sets)
        if !sets.isEmpty { s.copies = (sets.count, sets.reduce(0) { $0 + $1.size }) }
        s.running = AppModel.runningApps()
        return s
    }
    private func takeLists(_ s: inout Finding.Source, _ app: AppModel) {
        s.items = [Section.agents, .developer, .junk, .large].flatMap { app[$0].items }
        s.apps = app[.apps].apps
        s.read = app.topicsRead
    }
    /// Everything that was on a plan in this conversation. What the next one leaves out they did not want.
    @ObservationIgnored private var proposed: Set<String> = []
    /// What the answer on the screen is to. After an answer of the AI it is what is left of the goal, by the figures.
    @ObservationIgnored private var wish: Wish?
    /// After a clean-up for more room the same question has another answer: it fits now, or so much is still missing.
    func goOn() {
        guard let plan, plan.isForGood, let wish, stage == .plan else { return }
        answer(wish)
    }

    /// They show the folder instead of writing its name.
    func pick() {
        guard let app else { return }
        let panel = NSOpenPanel()
        (panel.canChooseDirectories, panel.canChooseFiles, panel.showsHiddenFiles) = (true, true, true)
        panel.directoryURL = app.workspace.library
        panel.prompt = tr("Şuni")
        let done: (NSApplication.ModalResponse) -> Void = { [weak self] r in if r == .OK, let url = panel.url { self?.ask(about: url) } }
        if let window = NSApp.keyWindow { panel.beginSheetModal(for: window, completionHandler: done) } else { panel.begin(completionHandler: done) }
    }
    func ask(about url: URL) {
        guard let app else { return }
        start(tr("«\(Finding.short(url.path, app.workspace.home))» nimaniki, öçirsam böladimi?"))
    }
    func widen(space: Bool = false, load: Bool = false) {
        scope = (scope.space || space, scope.load || load)
        gather()
    }

    private func gather() {
        guard let app else { return }
        task?.cancel()
        stage = .gather
        section.phase = .intro
        task = Task {
            if scope.space { await app.readRest(for: .assistant) }
            guard !Task.isCancelled else { return }
            section.phase = .intro
            let vitals = scope.load ? await lookAtMac() : nil
            guard !Task.isCancelled else { return }
            facts = collect(vitals)
            if goesUnasked || !approved.isEmpty && fresh == 0 { send() } else { stage = .review; section.phase = .results }
        }
    }

    private func collect(_ vitals: Vitals?) -> MacFacts {
        guard let app else { return MacFacts() }
        var s = MacFacts.Source(home: app.workspace.home)
        s.question = asked
        s.disk = app.disk
        if scope.space {
            s.diary = app.history.diary
            s.forecast = app.history.forecast
            s.agents = app[.agents].items
            s.developer = app[.developer].items
            s.junk = app[.junk].items
            s.large = app[.large].items
            s.apps = app[.apps].apps
            s.running = AppModel.runningApps()
            let sets = app[.copies].groups.flatMap(\.sets)
            if !sets.isEmpty { s.copies = (sets.count, sets.reduce(0) { $0 + $1.size }) }
            s.map = app.map.map
        }
        if let vitals {
            let names = Dictionary(vitals.programs.map { ($0.id, BarText.name($0)) }, uniquingKeysWith: { a, _ in a })
            s.load = MacFacts.Load(vitals) { names[$0.id] ?? $0.name }
        }
        return MacFacts(s)
    }

    @ObservationIgnored private lazy var monitor = Monitor()
    private func lookAtMac() async -> Vitals {
        #if DEBUG
        if let mood = ProcessInfo.processInfo.environment["CUBEAM_VITALS"] { return BarDebug.vitals(mood) }
        #endif
        monitor.begin()
        _ = await monitor.look()
        // How busy each program is shows only between two looks.
        try? await Task.sleep(for: .seconds(1.5))
        return await monitor.look()
    }

    // MARK: The answer

    private(set) var draft = Plan.Draft()
    private(set) var plan: Plan?
    private(set) var began = Date.now

    func send() {
        guard let provider, let key = Self.keys.key(provider) else {
            fail("Kalit Keychainʼda topilmadi. Uni qayta kiritiş kerak.", isKey: true)
            return
        }
        let offer = going, ask = ask, model = model
        approved.formUnion(offer.map(\.consent))
        draft = Plan.Draft()
        began = .now
        stage = .waiting
        section.phase = .intro
        task = Task {
            var text = "", used: (input: Int?, output: Int?) = (nil, nil), failure: AIFailure?
            var drawn = ContinuousClock.now
            for await event in AIClient(provider, key: key, base: Self.server).ask(ask) {
                switch event {
                case .text(let more):
                    text += more
                    // The eye does not need every letter apart.
                    if drawn.duration(to: .now) > .milliseconds(70) { drawn = .now; draft = Plan.draft(text) }
                case .restart: text = ""; draft = Plan.Draft()
                case .usage(let i, let o): used = (i ?? used.input, o ?? used.output)
                case .finished: break
                case .failed(let f): failure = f
                }
            }
            let stopped = Task.isCancelled
            // Refused before it began: nothing was billed. Stopped halfway: the provider bills what it had written.
            var cost: Double?
            if used.input != nil || !text.isEmpty || stopped {
                cost = model.cost(input: used.input ?? AIModel.tokens(letters: ask.letters), output: max(used.output ?? 0, AIModel.tokens(letters: text.count)))
                spend(cost ?? 0)
            }
            guard !stopped else { return }
            if let failure { fail(failure.text(provider), isKey: failure.isAboutKey); return }
            guard let read = Plan.read(text, offer: offer, disk: app?.disk) else { fail(AIFailure.garbled.text(provider), isKey: false); return }
            let plan = app.map { read.weighed(aim, source($0), without: proposed, takesGoal: Wish.takesGoal(asked, after: turns.map(\.question))) } ?? read
            paid = cost
            wish = plan.goal.map { .need($0.want) }
            show(plan)
            // Cubeam's own answers are not told: nobody agreed to send the names in them.
            turns.append(Asked(question: asked, answer: [plan.answer, plan.detail].filter { !$0.isEmpty }.joined(separator: ". "), steps: plan.steps.map(\.title)))
        }
    }

    /// The AI may know more. A greeting is no question for it.
    var askLabel: String { provider == nil ? tr("AI ulaş") : tr("AIʼdan söraş") }
    var canAskAI: Bool { switch Wish.of(asked) { case .hello, .thanks, .abilities, .internet: false; default: true } }

    /// There is something in the answer that can be ticked. It stays so when all of it has gone.
    var hasList: Bool { plan?.steps.contains { !$0.items.isEmpty } ?? false }

    private func show(_ plan: Plan) {
        guard let app else { return }
        self.plan = plan
        acts = [:]
        let items = plan.steps.flatMap(\.items), ids = Set(items.map(\.id))
        proposed.formUnion(ids)
        // Cubeam's own rule decides what starts ticked, never the AI.
        section.show(items, apps: app[.apps].apps.filter { ids.contains($0.app.id) })
        question = ""
        stage = .plan
        section.phase = .results
    }

    private func fail(_ p: Phrase, isKey: Bool) {
        trouble = p
        troubleIsKey = isKey
        // Nobody is left without an answer: Cubeam has one of its own, only a plainer one.
        if Wish.wantsThought(asked), let wish = Wish.of(asked) { answer(wish, isLast: true); return }
        question = asked
        // A plan that is already on screen stays there.
        stage = plan == nil ? .ask : .plan
        section.phase = plan == nil ? .intro : .results
    }

    /// Hangs up, and goes back to where the question was written.
    func stop() {
        task?.cancel()
        guard [.gather, .review, .waiting].contains(stage) else { return }
        question = asked
        stage = plan == nil ? .ask : .plan
        section.phase = plan == nil ? .intro : .results
    }

    /// A new conversation. What may be sent is asked about again.
    func startOver() {
        task?.cancel()
        plan = nil
        turns = []
        approved = []
        if !goesUnasked { refused = [] }
        wish = nil
        proposed = []
        trouble = nil
        question = ""
        asked = ""
        section.show([])
        section.phase = .intro
        paid = nil
        stage = .ask
        focus += 1
    }

    // MARK: Steps that are not about files

    enum Act: Equatable { case busy, done, said(Phrase) }
    private(set) var acts: [Running.ID: Act] = [:]

    /// Asked the way ⌘Q asks it, so the app can still offer to save. Nothing harsher follows.
    func quit(_ p: Program) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CUBEAM_VITALS"] != nil { acts[p.id] = .done; return }
        #endif
        guard let running = NSRunningApplication(processIdentifier: p.id.pid), running.bundleURL?.path == p.bundle, running.terminate() else {
            Journal.ended(BarText.name(p), .noPermission)
            acts[p.id] = .said("macOS buni töxtatişga ruxsat bermadi")
            return
        }
        acts[p.id] = .busy
        Task {
            for _ in 0..<24 where !running.isTerminated { try? await Task.sleep(for: .milliseconds(250)) }
            Journal.ended(BarText.name(p), app: running.bundleIdentifier, running.isTerminated ? nil : .notClosed)
            acts[p.id] = running.isTerminated ? .done : .said("\(BarText.name(p)) yopilmadi. Oçiq oynalarni yopganingizga işonç hosil qiling")
        }
    }

    func end(_ l: Listener) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CUBEAM_VITALS"] != nil { acts[l.process] = .done; return }
        #endif
        acts[l.process] = .busy
        let id = l.process
        Task {
            let answer = await Task.detached { Stopper.ask(id) }.value
            func tell(_ why: SafetyError? = nil) { Journal.ended(l.name, kind: "server", why) }
            if answer == .refused { tell(.noPermission); acts[id] = .said("macOS buni töxtatişga ruxsat bermadi"); return }
            for _ in 0..<12 {
                if await Task.detached(operation: { Stopper.left([id]).isEmpty }).value { tell(); acts[id] = .done; return }
                try? await Task.sleep(for: .milliseconds(250))
            }
            tell(.notClosed)
            acts[id] = .said("Töxtatiş buyruği yuborildi, jarayon davom etmoqda")
        }
    }

    // MARK: Trying it out

    #if DEBUG
    /// A pretend server on this Mac. Then the Keychain is left alone too.
    static let server = ProcessInfo.processInfo.environment["CUBEAM_AI_URL"].flatMap(URL.init(string:)).flatMap { ["127.0.0.1", "localhost"].contains($0.host()) ? $0 : nil }
    private static let keys: any KeyStore = server != nil || ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] != nil ? Pocket() : Vault.live
    #else
    static let server: URL? = nil
    private static let keys: any KeyStore = Vault.live
    #endif
}

private protocol KeyStore: Sendable {
    func save(_ key: String, for p: AIProvider) -> Bool
    func has(_ p: AIProvider) -> Bool
    func key(_ p: AIProvider) -> String?
    func remove(_ p: AIProvider)
}
extension Vault: KeyStore {}

#if DEBUG
/// Forgets everything when the app closes.
private final class Pocket: KeyStore, @unchecked Sendable {
    private var all: [AIProvider: String] = [:]
    init() {
        if let p = ProcessInfo.processInfo.environment["CUBEAM_AI"].flatMap(AIProvider.init) { all[p] = "pretend-key-for-a-pretend-server" }
    }
    func save(_ key: String, for p: AIProvider) -> Bool { all[p] = key; return true }
    func has(_ p: AIProvider) -> Bool { all[p] != nil }
    func key(_ p: AIProvider) -> String? { all[p] }
    func remove(_ p: AIProvider) { all[p] = nil }
}
#endif
