import AppKit
import CubeamCore
import Observation
import SwiftUI
import Synchronization

/// What the menu bar knows and does. While the panel is closed the recorder goes on writing down every second, and once in twenty seconds the icon is brought up to date.
@MainActor @Observable
final class BarModel {
    /// What stands beside the panel. nil is nothing. `battery` is every device with a charge.
    enum Page: String, CaseIterable {
        case processor, memory, network, disk, battery, projects, settings
        /// What can go, and the clean-up. It belongs to the block of the disk.
        case junk
    }
    /// What stands next to the icon in the menu bar.
    enum Beside: String, CaseIterable { case space, load, heat, none }

    /// Something is about to be stopped, and waits for a yes.
    struct Question: Equatable {
        enum Work: Equatable { case end([Running.ID], name: String), force(Program), kill([Running.ID], name: String), sleep }
        var title: String, line = "", yes: String, work: Work
    }
    /// What has just been done, in the place of the sentence.
    struct Note {
        /// Still at it, done, or did not work.
        enum Sign { case busy, done, trouble }
        var title: String, line = "", sign = Sign.done, deeds: [BarDeed] = []
    }
    /// Something tried on a row of a page, told in the place of that row.
    struct Attempt: Equatable {
        /// Under way, refused, about to be done the hard way after a yes, or done.
        enum Stage { case waits, failed, asks, done }
        /// The hard way: its word, what is asked before it and what may be lost.
        struct Force: Equatable { var word: String, title: String, line: String, yes: String, work: Question.Work }
        var stage = Stage.waits
        var title: String, line = ""
        var force: Force?
        /// Who was asked to stop.
        var ids: [Running.ID] = []
    }
    /// How far back the line of time goes, in seconds.
    enum Stretch: Double, CaseIterable { case minutes = 300, hour = 3600 }
    enum Speed: Equatable { case unknown, measuring(SpeedTest.Run), known(SpeedTest), failed }
    enum Outside: Equatable { case unknown, asking, known(String), failed }

    private(set) var vitals: Vitals?
    private(set) var slow: Slow?
    private(set) var glance = Glance()
    /// Goes on every second while the panel is open, and the line of time with it.
    private(set) var now = Date.now
    /// The past second the person is looking at. nil is the present.
    private(set) var pin: Second?
    /// The one under the pointer.
    private(set) var peek: Second?
    /// Who was at work in the one of the two that is shown.
    private(set) var past: Moment?
    /// The last time the Mac did not answer, as far back as the short line goes.
    private(set) var freeze: Freeze?
    @ObservationIgnored private var seenFreeze = Date.distantPast
    var stretch = Stretch.minutes { didSet { if stretch != oldValue { peek = nil; if pin.map({ now.timeIntervalSince($0.at) > stretch.rawValue }) == true { hold(nil) }; lookBack(isNew: true) } } }
    private(set) var history: DiskHistory
    /// The free space of the last eight days, and the day under the pointer.
    var week: [DiskHistory.Day] { let from = DiskHistory.day() - 7; return history.days.filter { $0.day >= from } }
    var day: Int?
    /// Project copies nobody needs, as the daily look found them.
    var pile: Int64 {
        #if DEBUG
        if isPretending { return 6_100_000_000 }
        #endif
        return store.pile
    }
    /// Who added most to the disk in the last week, and what went if that is needed to understand it.
    private(set) var growers: [DiskSum] = []
    private(set) var trash: Bin?
    /// macOS lets nobody without Full Disk Access look into it, and then there is nothing to show.
    private(set) var seesTrash = true
    /// How much of it Cubeam itself moved there. Only that can be erased from here.
    private(set) var waiting: Int64 = 0
    /// What the main window last found that can go.
    var junk: JunkNote?
    private(set) var speed = Speed.unknown
    /// Bits a second in the direction being measured, twice a second.
    private(set) var speedNow = 0.0
    private(set) var outside = Outside.unknown
    @ObservationIgnored private var outsideOf = ""
    private(set) var isJoining = false
    /// Disks being let go right now, and those that may be pulled out.
    private(set) var leaving: Set<String> = []
    private(set) var ejected: [Gadget] = []
    /// How long the Mac may not go to sleep by itself, nor its screen go dark.
    enum Awake: Double, CaseIterable { case no = 0, hour = 1, four = 4, always = -1 }
    private(set) var awake = Awake.no
    private(set) var awakeUntil: Date?
    /// Set when the first full look of an opening has come in.
    private(set) var isWhole = false
    /// The one thing worth saying now.
    private(set) var headline = Matter.fine
    @ObservationIgnored private var nextKind: Int?
    /// Open apps nobody uses, and servers nobody is connected to.
    private(set) var idle: [Idler] = []

    private(set) var page: Page?
    /// The figures that move all the time.
    let live = PanelLive()
    var question: Question?
    private(set) var note: Note?
    /// By row: `row(_:)` for apps and projects, `disk-…`, `idle-servers`, `wifi`, `login`.
    private(set) var attempts: [String: Attempt] = [:]
    @ObservationIgnored private var ends: [String: Task<Void, Never>] = [:]
    /// The row that asks in its own place whether it may be closed.
    var asked: String?
    /// The word over a sign the pointer rests on.
    var hint: Hint?
    private(set) var copied: String?
    /// Who stood in which order when the page was opened, so that rows do not run about while they are read.
    private(set) var order: [Running.ID] = []
    /// The days and months of the internet page.
    var calendar = NetCalendar()
    /// What the networks have taken so far, once a second while the panel is open.
    private(set) var book = NetworkBook()
    /// Why the internet does not answer, and since when.
    private(set) var outage: Outage?
    private(set) var outageSince = Date.now
    /// The apps that were closed to free memory, and how much that gave.
    private(set) var relieved: (freed: Int64, apps: [Program])?
    private(set) var isRelieving = false
    /// Closed a moment ago, though the last look still knows them.
    private(set) var closing: Set<Running.ID> = []
    /// Who holds the most memory, as the block of the memory names it.
    private(set) var heavy: Running.ID?
    /// Somebody who has just taken much memory.
    private(set) var taker: (program: Program, bytes: Int64, at: Date)?

    /// The place the keyboard is at.
    var cursor: String?
    /// Goes up when Return or the space bar is pressed.
    private(set) var pressed = 0
    /// Every place the keyboard can reach, and where it is in the panel.
    @ObservationIgnored var places: [String: CGRect] = [:]

    var beside: Beside { didSet { keep { $0.beside = beside }; changed?() } }
    /// Cards the person has put on the panel or taken off it. The others follow the Mac.
    var cards: [PanelPlan.Card: Bool] { didSet { keep { $0.cards = cards } } }
    private(set) var startsAtLogin: Bool
    var asksAboutLogin: Bool

    /// The icon has to be drawn anew.
    @ObservationIgnored var changed: (() -> Void)?
    /// The disk was looked at, which it is all the time, also with the panel closed.
    @ObservationIgnored var looked: ((_ free: Int64?) -> Void)?
    @ObservationIgnored let store: BarStore
    /// The second half of the page of projects.
    let background: BackgroundModel
    @ObservationIgnored private let monitor = Monitor()
    @ObservationIgnored private let recorder = Recorder(networks: BarModel.networks)
    @ObservationIgnored private let stay = StayAwake()
    @ObservationIgnored private let front = LastFront()
    @ObservationIgnored private var watching: Task<Void, Never>?
    @ObservationIgnored private var beating: Task<Void, Never>?
    @ObservationIgnored private var pulsing: Task<Void, Never>?
    @ObservationIgnored private let pulse = PulseMeter()
    @ObservationIgnored private var resting: Task<Void, Never>?
    @ObservationIgnored private var fading: Task<Void, Never>?
    @ObservationIgnored private var measuring: Task<Void, Never>?
    @ObservationIgnored private var notedAt = Date.distantPast
    @ObservationIgnored private var slowAt = Date.distantPast
    @ObservationIgnored private var closedAt = Date.distantPast
    @ObservationIgnored private var beats = 0
    @ObservationIgnored private var looks = 0
    @ObservationIgnored private var isOpen = false
    @ObservationIgnored private(set) var openedAt = Date.now
    /// Asked to close, and still open when last looked at.
    @ObservationIgnored private var refused: Program?
    #if DEBUG
    @ObservationIgnored var isPretending = false
    @ObservationIgnored private var madeUp: (seconds: [Second], moment: (Second) -> Moment)?
    /// What was drawn at first. One state does not leave its devices to the next.
    @ObservationIgnored private var drawn: (gear: [Gadget], idle: [Idler], trash: Bin?) = ([], [], nil)
    #endif

    init(store: BarStore = BarStore()) {
        self.store = store
        background = BackgroundModel(store: store)
        beside = store.beside
        cards = store.cards
        history = store.history
        startsAtLogin = store.startsAtLogin
        asksAboutLogin = !store.askedAboutLogin
        junk = store.junk
        lookForDeveloper()
    }

    /// The settings window of the main app changed something.
    func readSettings() {
        LanguageChoice.apply()
        if beside != store.beside { beside = store.beside }
        startsAtLogin = store.startsAtLogin
        asksAboutLogin = !store.askedAboutLogin
        lookForDeveloper()
    }

    var disk: DiskSpace? { vitals?.disk ?? glance.disk }
    /// Close to the limit it does not change with every file written.
    private(set) var isDiskTight = false
    /// macOS itself slows the Mac down because of the heat.
    var isHot: Bool { vitals.map { [.serious, .critical].contains($0.thermal) } ?? false }
    var used: Double { disk.map { Double($0.used) / Double(max(1, $0.total)) } ?? 0 }
    var forecast: DiskHistory.Forecast { forecast(disk) }
    /// What is free now stands for today: the book of days may be a day behind.
    private func forecast(_ disk: DiskSpace?) -> DiskHistory.Forecast {
        var days = history
        if let disk { days.note(disk.free, on: DiskHistory.day()) }
        return days.forecast(total: disk?.total ?? 0)
    }
    var load: Double { (isWhole ? vitals?.load.total : nil) ?? glance.load }
    var forgotten: [Listener] { Diagnosis.forgotten(vitals?.listeners ?? []) }
    var gadgets: [Gadget] { slow?.gadgets ?? [] }
    /// Projects and servers mean something only to people who code; the main app decides it the same way.
    private(set) var isForDeveloper = true
    private func lookForDeveloper() {
        let chosen = store.showsDeveloper
        Task { [weak self] in
            // Forty files are asked for, and a busy disk answers when it likes.
            let now = if let chosen { chosen } else { await Task.detached(priority: .userInitiated) { DeveloperScanner.isUsed(in: .live) }.value }
            if let self, isForDeveloper != now { isForDeveloper = now }
        }
    }
    /// The icon comes apart when there is something to say.
    var hasTrouble: Bool {
        if isOpen, isWhole { return headline.isTrouble }
        var s = Diagnosis.Signs()
        s.disk = glance.disk
        s.forecast = forecast
        return Matter.of(s, freeze: unseen).isTrouble
    }
    /// A freeze of the last minutes nobody has looked at yet.
    var unseen: Freeze? { freeze.flatMap { $0.began > seenFreeze && -$0.began.timeIntervalSinceNow < Stretch.minutes.rawValue ? $0 : nil } }

    // MARK: Looking

    func rest() {
        // An update starts this anew, and the choice outlives it. The hour goes on from where it was.
        if remembersAwake, let (how, until) = store.awake { keepAwake(how, until: until) }
        recorder.start()
        front.start()
        // Nobody can feel a freeze while the screen is dark.
        let center = NSWorkspace.shared.notificationCenter
        for (name, isDark) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false)] {
            center.addObserver(forName: name, object: nil, queue: nil) { [recorder] _ in recorder.rest(isDark) }
        }
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: nil) { [recorder] _ in recorder.networks?.saveNow() }
        resting = Task { [weak self] in
            while !Task.isCancelled {
                await self?.lookBriefly()
                try? await Task.sleep(for: .seconds(20), tolerance: .seconds(5))
            }
        }
    }

    private static var networks: NetworkKeeper? {
        #if DEBUG
        // A copy that is only being tried out does not write into the person's own book.
        guard ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] != nil else { return nil }
        #endif
        return NetworkKeeper(NetworkKeeper.file(in: FinishedWords.workspace(), id: BarControl.mainID))
    }
    /// The menu bar is about to quit, for an update or for good.
    func leave() { recorder.networks?.saveNow() }

    private func lookBriefly() async {
        endAwake()
        glance = await monitor.glance(withChip: beside == .heat)
        if !isOpen { freeze = recorder.freezes(last: Stretch.minutes.rawValue).first }
        if let free = glance.disk?.free, -notedAt.timeIntervalSinceNow > 1800 {
            notedAt = .now
            history = store.history
            history.note(free, on: DiskHistory.day())
            store.history = history
            keepDiary()
        }
        changed?()
        looked?(glance.disk?.free)
        if isForDeveloper, !isOpen { await background.lookQuietly(vitals?.listeners ?? []) }
        await lookAtCharges()
    }
    /// Whether the word about it could be shown.
    @ObservationIgnored var runsOut: ((Gadget) -> Bool)?
    @ObservationIgnored private var chargedAt = Date.now
    /// Every ten minutes is enough for a mouse that has days left, and for headphones that have an hour.
    private func lookAtCharges() async {
        guard !isOpen, chargedAt.timeIntervalSinceNow < -600 else { return }
        chargedAt = .now
        let all = await Task.detached(priority: .utility) { Gadget.wireless() }.value ?? []
        var watch = ChargeWatch(told: store.toldLow)
        let g = watch.next(all)
        // Not seen by anybody: it is tried again at the next look.
        if let g, runsOut?(g) != true { return }
        if watch.told != Set(store.toldLow) { store.toldLow = watch.told.sorted() }
    }

    @ObservationIgnored private var isKeeping = false
    @ObservationIgnored private var keptAt = Date.distantPast
    /// Goes in a row that left something to read.
    @ObservationIgnored private var goes = 0
    /// Once a day the main app is asked to write down who took the space. It reads quietly, so nobody notices.
    /// What one go does not finish the next one takes up, after a rest. A disk that needs more goes than that gets long rests, or it would be read all day long.
    private func keepDiary() {
        guard !isKeeping, -keptAt.timeIntervalSinceNow > DiaryRule.rest(after: goes), store.isDiaryDue else { return }
        (isKeeping, keptAt) = (true, .now)
        Task {
            goes = await BarControl.keepDiary() ? goes + 1 : 0
            isKeeping = false
        }
    }

    func open() {
        LanguageChoice.apply()
        lookForDeveloper()
        isOpen = true
        openedAt = .now
        junk = store.junk
        cursor = nil; peek = nil; hint = nil; asked = nil
        endAwake()
        // A click beside the panel closes it, often by mistake. Whoever comes right back finds everything as it was.
        if -closedAt.timeIntervalSinceNow > 60 {
            forgetAttempts()
            if speed == .failed { speed = .unknown }
            if page == .projects { background.leave() }
            // What the last clean-up came to has been seen. One that has ended meanwhile, or goes on, is what somebody opens the panel for.
            let isNews = stage.isWork || stagedAt > closedAt
            if stage.outcome != nil, !isNews { stage = .idle }
            asksBin = false
            page = isNews ? .junk : nil; question = nil; note = nil; pin = nil; past = nil; stretch = .minutes; idle = []; relieved = nil; outage = nil; calendar = NetCalendar()
        }
        beats = 0
        nextKind = nil
        taker = nil
        live.begin(recorder.series(last: 330), moment: recorder.moment(of:))
        readBook()
        pulsing?.cancel()
        pulsing = Task { [weak self, pulse] in
            pulse.begin()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500), tolerance: .milliseconds(20))
                let p = await pulse.read()
                guard !Task.isCancelled else { return }
                self?.live.take(p)
            }
        }
        beating?.cancel()
        beating = Task { [weak self] in
            while !Task.isCancelled {
                self?.beat()
                try? await Task.sleep(for: .seconds(1), tolerance: .milliseconds(50))
            }
        }
        watching?.cancel()
        watching = Task { [weak self, monitor] in
            monitor.begin()
            // The first look only says where the counters stand.
            let first = await monitor.look()
            if self?.vitals == nil { self?.show(first, isWhole: false) }
            try? await Task.sleep(for: .milliseconds(700))
            while !Task.isCancelled {
                let v = await monitor.look(), open = self?.front.open ?? [], before = self?.idle ?? []
                let idle = await Task.detached(priority: .userInitiated) { Self.idle(v, open, before) }.value
                guard !Task.isCancelled else { return }
                self?.show(v, idle: idle, isWhole: true)
                try? await Task.sleep(for: .seconds(2))
            }
        }
        if -slowAt.timeIntervalSinceNow > 60 {
            slowAt = .now
            Task { [weak self, monitor] in self?.take(await monitor.slow()) }
            Task { [weak self] in
                let found = await Task.detached(priority: .utility) { let d = DiaryWork.keeper(in: .live).load(); return (FillWatch.week(d), d.owners) }.value
                self?.growers = found.0
                self?.count(found.1)
            }
        }
        lookIntoTrash()
        Task { await lookAtBackground() }
        if page == .network { lookOutside() }
    }

    nonisolated private static func idle(_ v: Vitals, _ open: [LastFront.App], _ before: [Idler]) -> [Idler] {
        let seen = Dictionary(open.lazy.filter { !$0.waits }.map { ($0.pid, $0.seen) }, uniquingKeysWith: { $1 }), all = Idle.find(v, .init(seen: seen), after: before)
        guard !all.isEmpty else { return [] }
        // Asking about sound and unsaved work costs a little, so only when somebody is left to ask about.
        let sounding = Idle.sounding()
        return all.filter { i in
            guard case .app(let p) = i else { return true }
            return !sounding.contains(p.id.pid) && !Idle.isUnsaved(p.id.pid)
        }
    }

    func close() {
        watching?.cancel()
        watching = nil
        beating?.cancel()
        beating = nil
        pulsing?.cancel()
        pulsing = nil
        isWhole = false
        isOpen = false
        if page == .projects { background.rest() }
        places = [:]
        closedAt = .now
    }

    // MARK: Looking back

    /// The last seconds, oldest first. Whoever reads them is drawn anew every second.
    func seconds(_ last: Double) -> [Second] {
        let now = now
        #if DEBUG
        if let madeUp { return madeUp.seconds.filter { now.timeIntervalSince($0.at) <= last } }
        #endif
        return recorder.series(last: last)
    }
    func moment(of s: Second) -> Moment? {
        #if DEBUG
        if let madeUp { return madeUp.moment(s) }
        #endif
        return recorder.moment(of: s)
    }

    private func beat() {
        #if DEBUG
        if let madeUp {
            defer { lookBack(isNew: true); speak(atOnce: true) }
            freeze = madeUp.seconds.last { $0.isFrozen }.map { Freeze(began: $0.at.addingTimeInterval(-$0.span), length: $0.span - 0.5, moment: madeUp.moment($0)) }
            return
        }
        #endif
        now = .now
        freeze = recorder.freezes(last: Stretch.minutes.rawValue).first
        let new = recorder.series(last: 6)
        live.climb(new, recorder.moment(of:))
        if let s = new.last { live.take(written: s.written) }
        readBook()
        // A quiet look now and then: does the internet still answer?
        // A little after the opening, when it is known what the Mac is joined to now.
        if beats % (outage == nil ? 10 : 3) == 2 { lookForOutage() }
        isMemoryShort = isWhole && recorder.series(last: 10).isSwapping(now: now)
        recent = new.last.flatMap(recorder.moment(of:))
        if beats % 30 == 3 { lookAtGrowth() }
        if beats % 2 == 0 { lookAtGear() }
        if beats % 20 == 19 { Task { [monitor] in take(await monitor.slow()) } }
        if beats % 20 == 4 { Task { await lookAtBackground() } }
        lookBack()
        speak()
        beats += 1
        // It has wandered off the line.
        if let pin, now.timeIntervalSince(pin.at) > stretch.rawValue { hold(nil) }
        // Who was at work in the last seconds may be known only a little later.
        if let s = pin ?? peek, -s.at.timeIntervalSinceNow < 15 { past = recorder.moment(of: s) }
    }

    /// Stops at a second that has passed, or goes back to the present.
    func hold(_ s: Second?) {
        question = nil; asked = nil
        if s != nil { drop() }
        pin = s
        peek = nil
        past = s.flatMap(moment)
        // Whoever looks at the past has seen what happened there.
        if s != nil, let f = unseen {
            seenFreeze = max(seenFreeze, f.began)
            settle(atOnce: true)
            speak(atOnce: true)
        }
    }
    /// The pointer is over that second. One that is held stays.
    func point(_ s: Second?) {
        guard peek != s else { return }
        peek = s
        if pin == nil { past = s.flatMap(moment) }
    }

    /// The app as it is now, if it is still open and may be closed from here.
    func running(_ p: Program) -> Program? {
        // Claude Code has no window to close: its sessions are asked to end, as they are on the page of the projects.
        if p.tool == .claude { return claudes.isEmpty ? nil : vitals?.programs.first { $0.id == p.id } }
        guard p.canClose else { return nil }
        #if DEBUG
        if isPretending { return vitals?.programs.first { $0.id == p.id } }
        #endif
        guard let app = NSRunningApplication(processIdentifier: p.id.pid), !app.isTerminated, app.bundleURL?.path == p.bundle else { return nil }
        return vitals?.programs.first { $0.id == p.id } ?? p
    }

    func show(_ v: Vitals, idle found: [Idler] = [], isWhole: Bool) {
        // Room was made while the panel was open.
        // What the panel does itself is told in the cell of the disk.
        if self.isWhole, let old = vitals?.disk?.free, let new = v.disk?.free, new - old >= 2_000_000_000, question == nil, note == nil, stage == .idle {
            say(tr("\(Format.size(new - old)) joy böşatildi"), tr("Disk"))
        }
        // The monitor sees only this moment; how fast the disk fills is known here.
        var v = v
        v.signs.forecast = forecast(v.disk)
        v.diagnosis = .of(v.signs)
        v.sensors.settle(after: vitals?.sensors)
        notice(v)
        vitals = v
        self.isWhole = isWhole
        looks += 1
        if let d = v.disk { isDiskTight = d.isTight || isDiskTight && d.free < DiskSpace.least(of: d.total) / 10 * 11 }
        guard isWhole else { return }
        live.take(v.programs)
        live.take(fans: v.sensors.fans)
        weigh()
        sort(again: false)
        if idle != found { idle = found }
        if let n = v.network.link == .wifi ? LinkKind.wifi : v.network.link == .cable ? .cable : nil { lastLink = book.now.map { LinkKind($0.network.kind) } ?? n }
        settle()
        speak()
        // Asked about unsaved work, the person has answered there and the app is gone after all.
        for (row, a) in attempts where a.stage != .waits { if case .force(let p) = a.force?.work, !isStillOpen(p) { put(row, nil) } else { drop(row, ifEnded: a) } }
        if let p = refused, !isStillOpen(p) {
            refused = nil
            if case .force = question?.work { question = nil; cursor = nil }
            say(tr("\(BarText.name(p)) yopildi"), deeds: [reopen([p])], for: 14)
        }
        endAwake()
        if page == .network { lookOutside() }
        changed?()
    }

    /// One busy second does not change the sentence: another kind of trouble has to be there twice.
    private func settle(atOnce: Bool = false) {
        guard let v = vitals else { return }
        let next = Matter.of(v.signs, freeze: unseen, idle: idle, gadgets: gadgets)
        if atOnce || next.kind == headline.kind || nextKind == next.kind || nextKind == nil {
            if headline != next { headline = next }
            nextKind = next.kind
        } else { nextKind = next.kind }
    }

    #if DEBUG
    func pose(_ v: Vitals, slow: Slow, history: DiskHistory, trash: Int64, junk: JunkNote?, idle: [Idler], seconds: [Second], moment: @escaping (Second) -> Moment, growers: [DiskSum],
              book: NetworkBook = NetworkBook(), owners: [(owner: DiskOwner, size: Int64)] = [], grown: [Running.ID: Int64] = [:]) {
        isPretending = true
        drawn = (slow.gadgets, idle, Bin(size: trash, isEmpty: trash == 0))
        background.pose(Background())
        isOpen = true
        self.history = history; self.growers = growers
        self.slow = slow; self.trash = Bin(size: trash, isEmpty: trash == 0); self.junk = junk; waiting = trash / 2
        madeUp = (seconds, moment)
        now = .now
        self.book = book; self.grown = grown
        live.forgetSums()
        live.take(spent: book.now?.use.bytes ?? 0, today: book.now.map { book.use(of: $0.network.id, in: NetworkBook.days(of: .day)).bytes } ?? 0)
        live.take(written: 12.4e6)
        live.begin(seconds.suffix(330), moment: moment)
        beat()
        show(v, idle: idle, isWhole: true)
        pulsing = Task { [weak self] in
            while !Task.isCancelled, let self, let v = self.vitals {
                var p = Pulse()
                p.load = v.load.total; p.cores = v.load.cores; p.memory = v.memory; p.down = v.network.down; p.up = v.network.up
                self.now = .now
                self.live.take(p)
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
        count(owners)
        speak(atOnce: true)
    }
    /// The room a drawn clean-up makes.
    func drawRoom(_ more: Int64) { vitals?.disk?.free += more }
    /// Everything back as it was drawn, so that one state leaves nothing to the next.
    private func calm() {
        guard var v = vitals else { return }
        forgetAttempts(); binned = 0; asksBin = false; speed = .unknown; isJoining = false; isDiskTight = false; awake = .no; awakeUntil = nil; startsAtLogin = true; for i in v.programs.indices where v.programs[i].name == "Xcode" { v.programs[i].cpu = 0.03 * Measure.cores }; v.disk?.free = 78_000_000_000; v.network.address = "192.168.1.24"; v.network.router = "192.168.1.1"; v.sensors.fans = [0, 0]; v.sensors.chip = 52; v.thermal = .nominal
        outage = nil; stage = .idle; v.battery = BatteryState(charge: 84, isPluggedIn: false, isCharging: false, minutes: 310, cycles: 312, watts: -11)
        openedAt = .now
        slow?.gadgets = drawn.gear; cutNow = []; idle = drawn.idle; isForDeveloper = true; cards = [:]; trash = drawn.trash; seesTrash = true
        for i in slow?.gadgets.indices ?? 0..<0 where slow?.gadgets[i].kind == .mouse { slow?.gadgets[i].charge = 42 }
        vitals = v
    }
    /// One of the states the drawing has beside the calm one. Several go together: "alone+plug".
    func act(_ word: String) { for (i, w) in word.split(separator: "+").enumerated() { act(String(w), isFirst: i == 0) } }
    private func act(_ word: String, isFirst: Bool) {
        if isFirst { calm() }
        guard var v = vitals else { return }
        let gb: Int64 = 1_000_000_000, safari = v.programs.first { $0.name == "Safari" }, shop = projects.first
        func refuse(_ p: Program, _ stage: Attempt.Stage) { attempts[Self.row(p)] = Attempt(stage: stage, title: tr("\(BarText.name(p)) yopilmadi"), line: tr("Oçiq oynalarini tekşiriş kerak"), force: Self.force(p)) }
        switch word {
        case "fans", "onefan": v.sensors.fans = word == "fans" ? [2412, 2568] : [2412]
        case "hot":
            v.sensors.fans = [4810, 5190]; v.sensors.chip = 96; v.thermal = .serious
            if let i = v.programs.firstIndex(where: { $0.name == "Xcode" }) { v.programs[i].cpu = 0.62 * Measure.cores; live.take(v.programs) }
        case "tight": v.disk?.free = 12 * gb / 10; isDiskTight = true
        case "closing": if let safari { attempts[Self.row(safari)] = Attempt(title: tr("Yopilmoqda")) }
        case "stuck": if let safari { refuse(safari, .failed) }
        case "force": if let safari { refuse(safari, .asks) }
        case "dead": if let safari { attempts[Self.row(safari)] = Attempt(stage: .failed, title: tr("\(BarText.name(safari)) yopilmadi"), line: tr("Macʼni qayta işga tuşiriş kerak")) }
        case "goeson", "ending":
            if let shop { attempts[Self.row(shop)] = word == "ending" ? Attempt(title: tr("Töxtatilmoqda")) : Attempt(stage: .failed, title: tr("\(shop.name) hali töxtamadi"), line: tr("Jarayon davom etmoqda"), force: .init(word: tr("Majburan töxtatiş"), title: tr("Majburan töxtatilsinmi?"), line: tr("Tugallanmagan iş yöqoladi"), yes: tr("Töxtatiş"), work: .kill([], name: shop.name))) }
        case "inuse": attempts["disk-3"] = Attempt(stage: .failed, title: tr("Band: \("Figma")"), line: tr("Undagi fayl oçiq: \("Figma")"))
        case "ejected": attempts["disk-3"] = Attempt(stage: .done, title: tr("Uziş mumkin"))
        case "nospeed": speed = .failed
        case "joining": outage = .link; outageSince = .now.addingTimeInterval(-70); isJoining = true; v.network.address = nil; v.network.router = nil
        case "nowifi": v.network.address = nil; v.network.router = nil; outage = .link; outageSince = .now.addingTimeInterval(-70); attempts["wifi"] = Attempt(stage: .failed, title: tr("Wi‑Fi qayta ulanmadi"), line: tr("Menyu qatoridagi Wi‑Fi belgisidan tarmoqni tanlaş kerak"))
        case "asleep": awake = .four; awakeUntil = Calendar.current.date(bySettingHour: 18, minute: 20, second: 0, of: .now)
        case "nologin": startsAtLogin = false; attempts["login"] = Attempt(stage: .failed, title: tr("macOS ruxsat bermadi"), line: tr("Tizim sozlamalarida Kiriş obyektlari bölimidan yoqiş kerak"))
        case "look", "looked", "nothing", "scan", "run", "emptying", "bin", "sure", "partly", "freed", "moved", "returned", "partial", "unticked": drawJunk(word); v.disk?.free = drawnFree
        case "wifi": outage = .link; outageSince = .now.addingTimeInterval(-70)
        case "router": outage = .router; outageSince = .now.addingTimeInterval(-70)
        case "provider": outage = .provider; outageSince = .now.addingTimeInterval(-70)
        case "weak": v.battery = BatteryState(charge: 84, isPluggedIn: true, isCharging: false, minutes: 310, cycles: 312, watts: -8); v.battery?.adapterWatts = 20
        case "plug": v.battery = BatteryState(charge: 84, isPluggedIn: true, isCharging: true, minutes: 48, cycles: 312, watts: 38); v.battery?.adapterWatts = 96
        // Everything on its cable, and the earphones in their case.
        case "fed":
            v.battery = BatteryState(charge: 84, isPluggedIn: true, isCharging: true, minutes: 48, cycles: 312, watts: 38); v.battery?.adapterWatts = 96
            for i in slow?.gadgets.indices ?? 0..<0 where slow?.gadgets[i].kind != .disk {
                slow?.gadgets[i].isConnected = true; slow?.gadgets[i].isCharging = true; slow?.gadgets[i].fed = [.whole, .left, .right, .box]
                if slow?.gadgets[i].charge == nil { slow?.gadgets[i].charge = 27 }
            }
        // Let go of by the Mac and lying in the case, which is on its cable.
        case "cased":
            v.battery = BatteryState(charge: 90, isPluggedIn: true, isCharging: false, cycles: 312)
            for i in slow?.gadgets.indices ?? 0..<0 where slow?.gadgets[i].kind == .headphones { slow?.gadgets[i].isConnected = false; slow?.gadgets[i].isCharging = true; slow?.gadgets[i].fed = [.whole, .left, .right, .box]; cutNow.insert(slow!.gadgets[i].id) }
        case "low": for i in slow?.gadgets.indices ?? 0..<0 where slow?.gadgets[i].kind == .mouse { slow?.gadgets[i].charge = 10 }
        // As when Xcode takes 20 GB at once.
        case "short":
            v.memory.apps += 19_800_000_000; v.memory.compressed += 1_500_000_000; v.memory.cached = 300_000_000; v.memory.swap = 6_100_000_000; v.memory.pressure = .tight
            isMemoryShort = true
            if let i = v.programs.firstIndex(where: { $0.name == "Xcode" }) { v.programs[i].memory = 22_760_000_000; live.take(v.programs) }
        case "awake": if let p = v.programs.first(where: { BarText.name($0) == Tool.claude.title }) { v.wakers = [Waker(pid: p.id.pid, name: p.name, since: .now, keepsScreen: false)] }
        case "vpn": v.network.hasTunnel = true
        // Which cards stand side by side: nothing joined, only a mouse, no battery, nobody idle, no projects.
        case "alone": slow?.gadgets = []
        case "mouse": slow?.gadgets.removeAll { $0.kind != .mouse }
        case "desk": v.battery = nil
        case "used": idle = []
        case "plain": isForDeveloper = false
        // Chosen in the settings: "with-trash", "no-memory".
        case _ where word.hasPrefix("with-"): if let c = PanelPlan.Card(rawValue: String(word.dropFirst(5))) { cards[c] = true }
        case _ where word.hasPrefix("no-"): if let c = PanelPlan.Card(rawValue: String(word.dropFirst(3))) { cards[c] = false }
        case "emptybin": trash = Bin(isEmpty: true)
        case "unseenbin": trash = nil; seesTrash = false
        case _ where word.hasPrefix("rear"): rear(word)
        case "quit": asked = v.programs.first { $0.name == "Safari" }.map { "quit-\($0.id.pid)" }
        default: break
        }
        vitals = v
        live.take(v.programs)
        live.take(fans: v.sensors.fans)
        weigh()
        sort(again: true)
        speak(atOnce: true)
    }
    /// Does to the made-up Mac what would be done to a real one.
    private func pretend(without ids: [Running.ID]) {
        guard var v = vitals else { return }
        v.memory.apps -= v.programs.filter { ids.contains($0.id) }.reduce(0) { $0 + $1.memory } + v.listeners.filter { ids.contains($0.process) }.reduce(0) { $0 + $1.memory }
            + idle.filter { ids.contains($0.id) }.reduce(0) { $0 + $1.memory }
        let busiest = v.programs.max { $0.cpu < $1.cpu }
        if let busiest, ids.contains(busiest.id), v.load.total > 0.6 { v.load = ProcessorLoad(user: 0.12, system: 0.04, cores: v.load.cores.map { $0 * 0.2 }) }
        v.programs.removeAll { ids.contains($0.id) }
        v.listeners.removeAll { ids.contains($0.process) }
        v.wakers.removeAll { w in ids.contains { $0.pid == w.pid } }
        v.signs.programs = v.programs; v.signs.listeners = v.listeners; v.signs.memory = v.memory; v.signs.load = v.load.total
        show(v, idle: idle.filter { !ids.contains($0.id) }, isWhole: true)
    }
    #endif

    // MARK: Going around

    /// Opens a page beside the panel. With `second` it opens at that moment.
    func go(_ page: Page?, at second: Second? = nil) {
        question = nil; asked = nil; asksBin = false; hint = nil
        for (row, a) in attempts where a.stage == .asks { put(row, nil) }
        drop()
        cursor = nil; peek = nil; pin = nil; past = nil; day = nil
        if page != self.page { if page == .projects { background.enter() } else if self.page == .projects { background.leave() } }
        self.page = page
        sort(again: true)
        defer { lookBack(isNew: true) }
        if let second {
            stretch = now.timeIntervalSince(second.at) > Stretch.minutes.rawValue ? .hour : .minutes
            hold(second)
        }
        if page == .network { lookOutside() }
        if page == .disk || page == .junk { lookIntoTrash() }
        if page == .settings { lookAtLogin() }
    }
    /// A block pressed again closes its page. After a freeze the page of the processor opens at that moment.
    func press(_ page: Page) {
        // While the panel is at work its block leads to the work.
        if page == .disk, stage.isWork { go(self.page == .junk ? nil : .junk) } else if page == .disk, self.page == .junk { go(nil) } else if page == .processor, let f = unseen { go(page, at: f.moment.second) } else { go(self.page == page ? nil : page) }
    }

    /// One step back: from a question to its row, from a held second to the present, from chosen days to all of them, then the page closes. False when there is nowhere left.
    func back() -> Bool {
        if question != nil { question = nil; cursor = nil } else if let row = attempts.first(where: { $0.value.stage == .asks })?.key { put(row, nil); cursor = nil } else if asked != nil { asked = nil; cursor = nil } else if asksBin { asksBin = false; cursor = nil } else if pin != nil { hold(nil) } else if page == .network, calendar.back() {} else if page == .projects, background.opened != nil { background.opened = nil } else if page != nil { go(nil) } else { return false }
        return true
    }

    private func weigh() {
        let next = Program.heaviest(vitals?.programs.filter { !closing.contains($0.id) } ?? [], before: heavy, margin: Int64(Measure.room / 32))
        if heavy != next { heavy = next }
    }

    /// Rows stand as they stood when the page was opened, until somebody new clearly belongs among them.
    private func sort(again: Bool) {
        guard page == .processor || page == .memory || page == .battery, let all = vitals?.programs.filter({ !$0.isSystem }) else { if !order.isEmpty { order = [] }; return }
        func weight(_ p: Program) -> Double { page == .memory ? Double(p.memory) : page == .battery ? p.power : p.cpu }
        let best = all.filter { weight($0) > 0 }.sorted { weight($0) > weight($1) }.prefix(5)
        let still = Dictionary(all.map { ($0.id, weight($0)) }, uniquingKeysWith: { a, _ in a }), shown = order.prefix(5).filter { still[$0] != nil }
        let least = shown.compactMap { still[$0] }.min() ?? 0, whole = page == .memory ? Measure.room / 32 : page == .battery ? 1 : Measure.cores / 20
        if again || shown.count < min(5, best.count) || best.contains(where: { !shown.contains($0.id) && weight($0) > least + whole }) { order = best.map(\.id) }
    }

    // MARK: Asking first

    func ask(stop l: [Listener]) {
        guard let first = l.first else { return }
        ask(BarText.ask(l), yes: tr("Töxtatiş"), .end(l.map(\.process), name: l.count == 1 ? BarText.name(.server(first)) : ""))
    }
    func askSleep() { ask(BarText.askSleep(vitals), yes: tr("Uyqu rejimi"), .sleep) }
    /// The question itself is the sentence, and what it would cost is the line under it.
    private func ask(_ text: String, yes: String, _ work: Question.Work) {
        let (title, line) = BarText.split(text)
        cursor = nil
        question = Question(title: title, line: line, yes: yes, work: work)
    }

    func answer(_ yes: Bool) {
        guard let q = question else { return }
        question = nil
        cursor = nil
        guard yes else { return }
        drop()
        Task {
            switch q.work {
            case .end(let ids, let name): await end(ids, name)
            case .force(let p): await force(p)
            case .kill(let ids, let name): await force(ids, name)
            case .sleep:
                #if DEBUG
                if isPretending { return }
                #endif
                await Task.detached { StayAwake.sleepNow() }.value
            }
        }
    }

    // MARK: Doing

    func say(_ title: String, _ line: String = "", _ sign: Note.Sign = .done, deeds: [BarDeed] = [], for seconds: Double = 9) {
        note = Note(title: title, line: line, sign: sign, deeds: deeds)
        fading?.cancel()
        // What is under way is followed by its end.
        fading = Task { try? await Task.sleep(for: .seconds(sign == .busy ? 40 : sign == .trouble ? 20 : seconds)); if !Task.isCancelled { drop() } }
    }
    func drop() {
        fading?.cancel()
        if note != nil { note = nil }
    }

    /// Waits until the Mac was looked at anew, twice: the first look may have begun before.
    private func lookAgain() async {
        #if DEBUG
        if isPretending { return }
        #endif
        let n = looks
        for _ in 0..<40 where looks < n + 2 { try? await Task.sleep(for: .milliseconds(200)) }
    }

    /// An app is asked the way ⌘Q asks it, so it can still offer to save. If that is refused, nothing harsher follows by itself.
    private func send(away p: Program) -> NSRunningApplication? {
        guard let app = NSRunningApplication(processIdentifier: p.id.pid), app.bundleURL?.path == p.bundle, app.terminate() else { return nil }
        return app
    }

    // MARK: Told in the row

    static func row(_ p: Program) -> String { "app-\(p.id.pid)" }
    /// Not by its name: two servers without a project may be called the same.
    static func row(_ p: PanelProject) -> String { "project-\(p.id)" }
    static func row(_ s: PanelServer) -> String { "server-\(s.id.pid)" }
    /// What was tried on it. When its last session ends, what is left of it goes on under another id, and is known by its processes.
    func attempt(on p: PanelProject, among rows: Set<String>) -> (row: String, what: Attempt)? {
        let own = Self.row(p)
        if let a = attempts[own] { return (own, a) }
        return attempts.first { row, a in row.hasPrefix("project-") && !rows.contains(row) && a.ids.contains(where: p.heads.contains) }.map { ($0.key, $0.value) }
    }

    /// What was done stands there for nine seconds, what failed for twenty.
    func put(_ row: String, _ a: Attempt?, for seconds: Double? = nil) {
        ends[row]?.cancel()
        ends[row] = nil
        if attempts[row] != a { attempts[row] = a }
        guard a != nil, let seconds else { return }
        ends[row] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.ends[row] = nil
            self?.attempts[row] = nil
        }
    }
    /// Whoever was to be stopped the hard way has ended without it.
    private func drop(_ row: String, ifEnded a: Attempt) {
        guard case .kill(let ids, _) = a.force?.work, !isPretended else { return }
        Task { if await Task.detached(operation: { Stopper.left(ids).isEmpty }).value, attempts[row] == a { put(row, nil) } }
    }
    private var isPretended: Bool {
        #if DEBUG
        isPretending
        #else
        false
        #endif
    }
    private func forgetAttempts() {
        for t in ends.values { t.cancel() }
        ends = [:]; attempts = [:]; ejected = []
    }
    /// That row stands on the screen now.
    private func isSeen(_ row: String) -> Bool {
        guard isOpen else { return false }
        if row == "wifi" { return outage == .link && linkKind == .wifi }
        if row == "login" { return page == .settings }
        if row == "idle-servers" { return page == .memory }
        if row.hasPrefix("disk-") { return page == .disk }
        if row.hasPrefix("project-") || row.hasPrefix("server-") { return page == .projects }
        if row.hasPrefix("launch-") || row.hasPrefix("open-") || row.hasPrefix("gone-") { return page == .projects && background.isShown }
        switch page {
        // Looking back, the page shows who was there at that time.
        case .processor: return pin == nil
        case .memory, .battery: return true
        case .network: return calendar.view == .now && vitals?.programs.contains { p in Self.row(p) == row && netUsers.contains { $0.user.name == p.name && $0.user.bundle == p.bundle } } == true
        default: return false
        }
    }
    /// It did not work: told in its row, or at the top when nobody sees that row.
    func fail(_ row: String?, _ title: String, _ line: String, force: Attempt.Force? = nil, _ ids: [Running.ID] = []) {
        // What did not close and what did not go is in the journal already, with its reason.
        if !isPretended, let what = row?.split(separator: "-").first, ["wifi", "login", "disk"].contains(what) { Journal.problem(.panel, code: "panel.\(what)", words: "\(title). \(line)") }
        if let row, isSeen(row) { return put(row, Attempt(stage: .failed, title: title, line: line, force: force, ids: ids), for: 20) }
        if let row { put(row, nil) }
        if case .force(let p) = force?.work { refused = p }
        say(title, line, .trouble, deeds: force.map { f in [BarDeed(f.word) { [weak self] in
            self?.cursor = nil
            self?.question = Question(title: f.title, line: f.line, yes: f.yes, work: f.work)
        }] } ?? [])
    }
    /// The hard way is asked about in the same row.
    func askToForce(_ row: String) {
        guard var a = attempts[row], a.force != nil else { return }
        a.stage = .asks
        cursor = nil
        put(row, a)
    }
    func answer(_ yes: Bool, in row: String) {
        guard let f = attempts[row]?.force else { return }
        cursor = nil
        put(row, nil)
        guard yes else { return }
        Task {
            switch f.work {
            case .force(let p): await force(p, row: row)
            case .kill(let ids, let name): await force(ids, name, row: row)
            case .end, .sleep: break
            }
        }
    }
    /// The row goes at once, and the last look, which still knows them, is waited for.
    private func gone(_ ids: [Running.ID], _ row: String?) async {
        closing.formUnion(ids)
        background.forget(ids)
        if let row { put(row, nil) }
        speak()
        await lookAgain()
        closing.subtract(ids)
    }

    /// The program of somebody who blocks sleep. All sessions of Claude Code are one program, and any of them may be the one.
    func program(of w: Waker) -> Program? {
        let all = vitals?.programs ?? []
        return all.first { $0.id.pid == w.pid } ?? (claudes.contains { $0.pid == w.pid } ? all.first { $0.tool == .claude } : nil)
    }
    /// One for each program.
    var wakers: [Waker] {
        var seen: Set<Running.ID> = []
        return (vitals?.wakers ?? []).filter { w in program(of: w).map { seen.insert($0.id).inserted } ?? true }
    }
    /// Whom to ask when Claude Code is to stop.
    private var claudes: [Running.ID] { (vitals?.benches ?? []).flatMap(\.tools).filter { $0.tool == .claude }.flatMap(\.heads) }

    func quit(_ p: Program) {
        let name = BarText.name(p), row = Self.row(p)
        guard attempts[row]?.stage != .waits else { return }
        if p.tool == .claude {
            let ids = claudes
            Task { await end(ids, name, row: row, of: p) }
            return
        }
        guard p.canClose else { return }
        hold(nil)
        put(row, Attempt(title: tr("Yopilmoqda")))
        Task {
            #if DEBUG
            if isPretending {
                try? await Task.sleep(for: .milliseconds(700))
                if Self.isStuck { stuck(p, row); return }
                pretend(without: [p.id])
                put(row, nil)
                return
            }
            #endif
            guard let app = send(away: p) else { Journal.ended(name, .noPermission); return fail(row, tr("\(name) yopilmadi"), tr("macOS ruxsat bermadi")) }
            for _ in 0..<20 where !app.isTerminated { try? await Task.sleep(for: .milliseconds(250)) }
            Journal.ended(name, app: app.bundleIdentifier, app.isTerminated ? nil : .notClosed)
            // The row that is gone says it all.
            app.isTerminated ? await gone([p.id], row) : stuck(p, row)
        }
    }
    #if DEBUG
    /// In a trial nobody lets go.
    private static let isStuck = ProcessInfo.processInfo.environment["CUBEAM_BAR_STUCK"] != nil
    #endif
    private func stuck(_ p: Program, _ row: String?) {
        fail(row, tr("\(BarText.name(p)) yopilmadi"), tr("Oçiq oynalarini tekşiriş kerak"), force: Self.force(p))
    }
    private static func force(_ p: Program) -> Attempt.Force {
        .init(word: tr("Majburan yopiş"), title: tr("Majburan yopilsinmi?"), line: tr("Saqlanmagan özgarişlar yöqoladi"), yes: tr("Yopiş"), work: .force(p))
    }
    private func isStillOpen(_ p: Program) -> Bool {
        #if DEBUG
        if isPretending { return vitals?.programs.contains { $0.id == p.id } ?? false }
        #endif
        guard let app = NSRunningApplication(processIdentifier: p.id.pid) else { return false }
        return !app.isTerminated && app.bundleURL?.path == p.bundle
    }

    /// Only after a second yes, which says what may be lost.
    private func force(_ p: Program, row: String? = nil) async {
        let name = BarText.name(p)
        refused = nil
        if let row { put(row, Attempt(title: tr("Yopilmoqda"))) }
        #if DEBUG
        if isPretending {
            try? await Task.sleep(for: .milliseconds(700))
            if Self.isStuck { return fail(row, tr("\(name) yopilmadi"), tr("Macʼni qayta işga tuşiriş kerak")) }
            pretend(without: [p.id])
            if let row { put(row, nil) }
            return say(tr("\(name) yopildi"), deeds: [reopen([p])], for: 14)
        }
        #endif
        if isStillOpen(p), let app = NSRunningApplication(processIdentifier: p.id.pid) {
            guard app.forceTerminate() else { Journal.ended(name, app: app.bundleIdentifier, byForce: true, .noPermission); return fail(row, tr("\(name) yopilmadi"), tr("macOS ruxsat bermadi")) }
            if row == nil { say(tr("\(name) yopilmoqda"), "", .busy) }
            for _ in 0..<20 where !app.isTerminated { try? await Task.sleep(for: .milliseconds(250)) }
            Journal.ended(name, app: app.bundleIdentifier, byForce: true, app.isTerminated ? nil : .notClosed)
            guard app.isTerminated else { return fail(row, tr("\(name) yopilmadi"), tr("Macʼni qayta işga tuşiriş kerak")) }
        }
        say(tr("\(name) yopildi"), deeds: [reopen([p])], for: 14)
        await gone([p.id], row)
    }
    private func force(_ ids: [Running.ID], _ name: String, row: String? = nil) async {
        if let row { put(row, Attempt(title: tr("Töxtatilmoqda"), ids: ids)) }
        #if DEBUG
        if isPretending {
            try? await Task.sleep(for: .milliseconds(700))
            if Self.isStuck { return fail(row, name.isEmpty ? tr("Töxtamadi") : tr("\(name) töxtamadi"), tr("macOS ruxsat bermadi"), ids) }
            pretend(without: ids)
            if let row { put(row, nil) }
            return
        }
        #endif
        await Task.detached { Stopper.force(ids) }.value
        try? await Task.sleep(for: .milliseconds(500))
        let isOver = await Task.detached { Stopper.left(ids).isEmpty }.value
        Journal.ended(name, kind: "server", byForce: true, isOver ? nil : .notClosed)
        guard isOver else { return fail(row, name.isEmpty ? tr("Töxtamadi") : tr("\(name) töxtamadi"), tr("macOS ruxsat bermadi"), ids) }
        if row == nil { say(tr("Töxtadi")) }
        await gone(ids, row)
    }

    private func reopen(_ all: [Program]) -> BarDeed {
        BarDeed(tr("Qayta oçiş"), isSoft: true) { [weak self] in
            self?.drop()
            #if DEBUG
            if self?.isPretending == true { return }
            #endif
            for p in all where !p.bundle.isEmpty {
                let how = NSWorkspace.OpenConfiguration()
                how.activates = false
                NSWorkspace.shared.openApplication(at: URL(filePath: p.bundle), configuration: how) { _, _ in }
            }
        }
    }

    // MARK: Memory

    /// Closes the idle apps, politely, and says how much memory there really is afterwards.
    func relieve() {
        // Servers that nobody uses are asked about on the page of memory, by themselves.
        let apps = idleApps, before = vitals?.memory.used ?? 0
        guard !apps.isEmpty, !isRelieving else { return }
        isRelieving = true
        Task {
            defer { isRelieving = false }
            var left: [Program] = []
            #if DEBUG
            if isPretending { try? await Task.sleep(for: .milliseconds(500)); left = Self.isStuck ? Array(apps.suffix(1)) : []; pretend(without: apps.dropLast(left.count).map(\.id)) } else { left = await sendAway(apps) }
            #else
            left = await sendAway(apps)
            #endif
            await lookAgain()
            settle(atOnce: true)
            let freed = before - (vitals?.memory.used ?? before), gone = apps.filter { a in !left.contains { $0.id == a.id } }
            if !gone.isEmpty { relieved = (max(0, freed), gone) }
            // Each has its row on the page of memory, which may be opened only now.
            let line = tr("Oçiq oynalarini tekşiriş kerak")
            for p in left { put(Self.row(p), Attempt(stage: .failed, title: tr("\(BarText.name(p)) yopilmadi"), line: line, force: Self.force(p)), for: 20) }
            if page == .memory || left.isEmpty { return }
            if left.count == 1 { refused = left[0] }
            say(tr("\(left.map(BarText.name).joined(separator: ", ")) yopilmadi"), line, .trouble)
        }
    }
    /// Those that would not go.
    private func sendAway(_ apps: [Program]) async -> [Program] {
        let asked = apps.map { ($0, send(away: $0)) }
        for _ in 0..<24 where !asked.allSatisfy({ $0.1?.isTerminated ?? true }) { try? await Task.sleep(for: .milliseconds(250)) }
        for (p, app) in asked { Journal.ended(BarText.name(p), app: app?.bundleIdentifier, app.map { $0.isTerminated ? nil : .notClosed } ?? .noPermission) }
        return asked.filter { $0.1.map { !$0.isTerminated } ?? true }.map(\.0)
    }

    /// `app` is a program that closes with them.
    func end(_ ids: [Running.ID], _ name: String, row: String? = nil, of app: Program? = nil, canForce: Bool = true) async {
        if let row { put(row, Attempt(title: app == nil ? tr("Töxtatilmoqda") : tr("Yopilmoqda"), ids: ids)) }
        // A database that is cut off may lose what it was writing, so that is not offered.
        let bases = Set((vitals?.listeners ?? []).filter { $0.tool == .database }.map(\.process) + (vitals?.benches ?? []).flatMap(\.tools).filter { $0.tool == .database }.flatMap(\.heads))
        func goesOn() {
            fail(row, name.isEmpty ? tr("Hali töxtamadi") : tr("\(name) hali töxtamadi"), tr("Jarayon davom etmoqda"), force: !canForce || ids.contains(where: bases.contains) ? nil
                 : .init(word: tr("Majburan töxtatiş"), title: tr("Majburan töxtatilsinmi?"), line: tr("Tugallanmagan iş yöqoladi"), yes: tr("Töxtatiş"), work: .kill(ids, name: name)), ids)
        }
        let all = ids + (app.map { [$0.id] } ?? [])
        #if DEBUG
        if isPretending {
            try? await Task.sleep(for: .milliseconds(700))
            if Self.isStuck { return goesOn() }
            pretend(without: all)
            if let row { put(row, nil) }
            return
        }
        #endif
        let answers = await Task.detached { Stopper.ask(ids) }.value
        guard answers.contains(where: { $0 == .asked || $0 == .rested }) else {
            if answers.allSatisfy({ $0 == .gone }) { await gone(all, row) } else { Journal.ended(name, kind: "server", .noPermission); fail(row, name.isEmpty ? tr("Töxtamadi") : tr("\(name) töxtamadi"), tr("macOS ruxsat bermadi"), ids) }
            return
        }
        for _ in 0..<12 {
            try? await Task.sleep(for: .milliseconds(250))
            guard await Task.detached(operation: { Stopper.left(ids).isEmpty }).value else { continue }
            Journal.ended(name, kind: "server")
            if answers.contains(.rested) { say(name.isEmpty ? tr("Töxtadi") : tr("\(name) töxtatildi"), tr("Mac qayta yonganda avtomatik işga tuşadi")) }
            return await gone(all, row)
        }
        Journal.ended(name, kind: "server", .notClosed)
        goesOn()
    }

    /// The apps that were closed to free memory come back.
    func bringBack() {
        guard let apps = relieved?.apps, !apps.isEmpty else { return }
        relieved = nil
        reopen(apps).run()
    }
    /// Everything of a project stops: its servers and whoever works in it.
    func stop(_ w: PanelProject) {
        Task { await end(w.heads, w.name, row: Self.row(w)) }
    }
    /// One server, while the rest of its project goes on.
    func stop(_ s: PanelServer) { Task { await end([s.id], BarText.name(s.listener), row: Self.row(s)) } }
    func stop(_ l: [Listener]) { Task { await end(l.map(\.process), "", row: "idle-servers") } }

    // MARK: What has just changed

    /// Somebody took two gigabytes or more since the last look.
    private func notice(_ v: Vitals) {
        guard isWhole, let old = vitals else { return }
        let before = Dictionary(old.programs.map { ($0.id, $0.memory) }, uniquingKeysWith: { a, _ in a })
        for p in v.programs where !p.isSystem {
            guard let was = before[p.id] else { continue }
            // What goes on growing is one and the same taking.
            if let t = taker, t.program.id == p.id, t.at.timeIntervalSinceNow > -20 { if p.memory > was + 200_000_000 { taker = (p, t.bytes + p.memory - was, .now) }; continue }
            if p.memory - was > 1_000_000_000 { taker = (p, p.memory - was, .now) }
        }
    }

    private func readBook() {
        guard let new = recorder.networks?.book else { return }
        let was = book.now?.network.id
        book = new
        guard let n = book.now else { return }
        if was != n.network.id { live.forgetSums() }
        live.take(spent: n.use.bytes, today: book.use(of: n.network.id, in: NetworkBook.days(of: .day)).bytes)
    }
    func rename(_ id: KnownNetwork.ID, to name: String?) {
        #if DEBUG
        if isPretending { book.rename(id, to: name); return }
        #endif
        recorder.networks?.rename(id, to: name)
        readBook()
    }

    /// The panel has another shape now.
    @ObservationIgnored var reshaped: (() -> Void)?

    // MARK: The sentence at the top

    /// What it says now. It stays for four seconds at least, unless something urgent comes.
    private(set) var said = PanelSay(title: tr("Mac tinç işlayapti"))
    @ObservationIgnored private var saidAt = Date.distantPast
    /// The Mac runs out of memory and carries it to the disk and back all the time.
    private(set) var isMemoryShort = false
    /// Who was at work in the last seconds.
    @ObservationIgnored private(set) var recent: Moment?
    /// The one who keeps the processor busy, and since when.
    private(set) var busy: (program: Program, since: Date)?
    /// Room is being made on the disk right here.
    var isCleaning: Bool { stage.isWork && !stage.isLooking }
    /// The reading and the clean-up of the panel, `QuickWords`.
    var stage = CleanStage.idle
    /// What the panel has moved to the Trash and is still there, and whether to erase it is being asked.
    var binned: Int64 = 0
    var asksBin = false
    @ObservationIgnored var worker: pid_t?
    /// The person has pressed "Töxtatiş".
    var isStopping = false
    #if DEBUG
    @ObservationIgnored var pretended: Task<Void, Never>?
    @ObservationIgnored var drawnFree: Int64 = 78_000_000_000
    #endif
    @ObservationIgnored private var stagedAt = Date.distantPast
    /// The figures around it are read anew.
    func cleaned() {
        stagedAt = .now
        #if DEBUG
        if isPretending { return }
        #endif
        junk = store.junk
        count()
        Task { [weak self, monitor] in self?.take(await monitor.slow()) }
        lookIntoTrash(isNew: true)
    }
    func keepTicks(_ note: JunkNote) {
        junk = note
        #if DEBUG
        if isPretending, !BarDebug.isAtWork { return }
        #endif
        store.junk = note
    }
    @ObservationIgnored private var trashAt = Date.distantPast
    /// It may have been emptied in Finder a moment ago.
    private func lookIntoTrash(isNew: Bool = false) {
        #if DEBUG
        if isPretending { return }
        #endif
        guard isNew || -trashAt.timeIntervalSinceNow > 5 else { return }
        trashAt = .now
        let staged = stagedAt
        Task { [weak self] in
            let bin = await BarControl.trashSize()
            guard let self else { return }
            trash = bin?.all; waiting = bin?.ours ?? 0
            if seesTrash != (bin != nil) { seesTrash = bin != nil }
            if let quick = bin?.quick, stagedAt == staged, !stage.isWork { binned = quick; if quick == 0 { asksBin = false } }
        }
    }
    private func lookAtLogin() {
        #if DEBUG
        if isPretending { return }
        #endif
        Task { [weak self] in await BarControl.lookAtLogin(); self?.readSettings() }
    }
    @ObservationIgnored private(set) var lastLink = LinkKind.wifi

    private func speak(atOnce: Bool = false) {
        if let p = busiest { if busy?.program.id != p.id { busy = (p, .now) } } else if busy != nil { busy = nil }
        let next = nextSay()
        // What it names is not there any more.
        let isGone = said.who.map { id in closing.contains(id) || isWhole && vitals?.programs.contains { $0.id == id } == false } ?? false
        guard next != said, atOnce || next.isUrgent || said.isUrgent || isGone || -saidAt.timeIntervalSinceNow > 4 else { return }
        if next.title != said.title { saidAt = .now }
        said = next
    }

    // MARK: Looking at the last hour

    /// The hour in columns, made anew only every few seconds.
    private(set) var hour: Strip?
    /// Freezes of the time that is shown.
    private(set) var frozen: [Second] = []
    /// The highest second of the time that is shown, and who made it.
    private(set) var top: (share: Double, program: Program?)?
    private func lookBack(isNew: Bool = false) {
        guard page == .processor else { return }
        if stretch == .hour, !isNew, beats % 5 != 0 { return }
        let all = seconds(stretch.rawValue)
        if stretch == .hour { hour = Strip(all, .processor, over: 3600, now: now, count: 144) }
        frozen = all.filter(\.isFrozen)
        top = all.max { $0.load < $1.load }.map { s in (s.load, moment(of: s)?.busiest { $0.cpu }.first) }
    }
    /// The second written down nearest to a time.
    func near(_ at: Date) -> Second? {
        #if DEBUG
        if let madeUp { return madeUp.seconds.min { abs($0.at.timeIntervalSince(at)) < abs($1.at.timeIntervalSince(at)) } }
        #endif
        return recorder.series(last: max(3, now.timeIntervalSince(at) + 3)).first { $0.at >= at } ?? recorder.series(last: 3).last
    }

    // MARK: Memory that grew

    /// Bytes by which each program is larger than an hour ago.
    private(set) var grown: [Running.ID: Int64] = [:]
    private func lookAtGrowth() {
        #if DEBUG
        if isPretending { return }
        #endif
        guard let v = vitals, let then = recorder.series(last: 3600).first, now.timeIntervalSince(then.at) > 3300, let old = recorder.moment(of: then) else { return }
        let before = Dictionary(old.programs.map { ($0.id, $0.memory) }, uniquingKeysWith: { a, _ in a })
        grown = Dictionary(v.programs.compactMap { p in before[p.id].flatMap { $0 > 0 ? (p.id, p.memory - $0) : nil } }, uniquingKeysWith: { a, _ in a })
    }

    // MARK: Parts of the disk

    private(set) var parts: DiskParts?
    @ObservationIgnored private var owners: [(owner: DiskOwner, size: Int64)] = []
    /// Who takes the most room of those that have a name.
    private(set) var largest: (owner: DiskOwner, size: Int64)?
    private func count(_ found: [(owner: DiskOwner, size: Int64)]? = nil) {
        if let found {
            owners = found
            largest = found.first { ![.system, .small, .shared, .swap, .temporary, .unknown].contains($0.owner) }
        }
        guard let d = disk, parts == nil || !stage.isWork else { return }
        let owners = owners, shares = junk?.shares.map { Dictionary($0.compactMap { k, v in DiskParts.Kind(rawValue: k).map { ($0, v) } }, uniquingKeysWith: +) } ?? junk.map { [.rest: $0.bytes] }
        Task { [weak self] in
            let home = NSHomeDirectory()
            let new = await Task.detached { DiskParts(used: d.used, owners: owners, junk: shares) { FileManager.default.fileExists(atPath: home + $0.dropFirst() + "/.git") } }.value
            self?.parts = new
        }
    }

    // MARK: Devices

    /// Being joined or let go.
    private(set) var joining: Set<String> = []
    /// Joined when the panel last looked, and gone since.
    private(set) var cutNow: Set<String> = []
    @ObservationIgnored private var isLooking = false
    /// macOS joins devices and lets them go by itself, and they are put on a cable at any moment. An open panel sees it within two seconds.
    private func lookAtGear() {
        guard !isLooking, leaving.isEmpty else { return }
        isLooking = true
        Task {
            defer { isLooking = false }
            take(await monitor.gear())
        }
    }
    private func take(_ new: Slow) { slow = { var s = new; s.gadgets = gadgets; return s }() }
    private func take(_ new: [Gadget]?) {
        guard let new else { return }
        let was = Set(gadgets.filter(\.isConnected).map(\.id)), now = Set(new.filter(\.isConnected).map(\.id)), cut = cutNow.union(was).subtracting(now)
        // Nothing is drawn anew when nothing has changed.
        if cut != cutNow { cutNow = cut }
        if new != gadgets { slow = { var s = slow ?? Slow(); s.gadgets = new; return s }() }
        // Plugged in again right after it was let go.
        guard !ejected.isEmpty else { return }
        let there = Set((FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil) ?? []).map(\.path))
        for g in ejected where g.volume.map({ there.contains($0.path) }) == true {
            ejected.removeAll { $0.id == g.id }
            put("disk-\(g.id)", nil)
        }
    }
    func join(_ g: Gadget) {
        guard joining.insert(g.id).inserted else { return }
        let on = !g.isConnected
        Task {
            defer { joining.remove(g.id) }
            #if DEBUG
            if isPretending {
                try? await Task.sleep(for: .milliseconds(700))
                if let i = slow?.gadgets.firstIndex(where: { $0.id == g.id }) { slow!.gadgets[i].isConnected = on }
                return
            }
            #endif
            switch await GadgetLink.set(g.id, on: on) {
            case .done: break
            case .forbidden: say(tr("Bluetooth uçun ruxsat yöq"), tr("Tizim sozlamalarida Maxfiylik bölimidan yoqiş kerak"), .trouble)
            case .failed: say(on ? tr("\(BarText.short(g)) ulanmadi") : tr("\(BarText.short(g)) uzilmadi"), on ? tr("Qurilma yoqilgan va yaqin bölişi kerak") : "", .trouble)
            }
            take(await monitor.gear())
        }
    }

    // MARK: How much a phone may give

    private var caps: [String: Int] = (UserDefaults.standard.dictionary(forKey: "net.caps") as? [String: Int]) ?? [:]
    /// Gigabytes a month, 0 when there is no limit.
    func cap(of id: KnownNetwork.ID) -> Int { caps[String(id)] ?? 0 }
    func setCap(_ n: Int, of id: KnownNetwork.ID) {
        caps[String(id)] = min(100, max(0, n))
        #if DEBUG
        if isPretending { return }
        #endif
        UserDefaults.standard.set(caps, forKey: "net.caps")
    }

    @ObservationIgnored private var isChecking = false
    private func lookForOutage() {
        #if DEBUG
        if isPretending { return }
        #endif
        guard !isChecking, let n = vitals?.network else { return }
        isChecking = true
        Task {
            defer { isChecking = false }
            // Much coming in shows that it works, and then an answer could be late as well.
            let found = n.down > 100_000 && n.link != .none ? nil : await Outage.check(n)
            if found != outage { if outage == nil { outageSince = .now }; outage = found }
        }
    }

    // MARK: Disks, the network, sleep

    func eject(_ g: Gadget) {
        guard let volume = g.volume, leaving.insert(g.id).inserted else { return }
        let row = "disk-\(g.id)"
        put(row, nil)
        // A big disk writes down for many seconds what it still holds. The panel goes on meanwhile.
        Task {
            defer { leaving.remove(g.id) }
            do {
                #if DEBUG
                if isPretending { try await Task.sleep(for: .seconds(1)); if Self.isStuck { throw CocoaError(.fileLocking) }; slow?.gadgets.removeAll { $0.id == g.id } } else { try await Self.letGo(volume) }
                #else
                try await Self.letGo(volume)
                #endif
                if isSeen(row) {
                    ejected.append(g)
                    put(row, Attempt(stage: .done, title: tr("Uziş mumkin")), for: 9)
                    Task { try? await Task.sleep(for: .seconds(9)); ejected.removeAll { $0.id == g.id } }
                } else { say(tr("\(g.name) uzildi"), tr("Qurilmani uziş mumkin")) }
            } catch {
                var who = ((error as NSError).userInfo[NSFileManagerUnmountDissentingProcessIdentifierErrorKey] as? NSNumber).flatMap { NSRunningApplication(processIdentifier: $0.int32Value)?.localizedName }
                #if DEBUG
                if isPretending { who = "Figma" }
                #endif
                let line = who.map { tr("Undagi fayl oçiq: \($0)") } ?? tr("Undagi oçiq fayllarni yopiş kerak")
                // The row has the name of the disk already.
                fail(row, isSeen(row) ? who.map { tr("Band: \($0)") } ?? tr("Band") : tr("\(g.name) band"), line)
            }
            #if DEBUG
            if isPretending { return }
            #endif
            take(await monitor.gear())
        }
    }
    /// All the volumes of the disk, and then the disk itself.
    nonisolated static func letGo(_ volume: URL) async throws { try await FileManager.default.unmountVolume(at: volume, options: [.allPartitionsAndEjectDisk, .withoutUI]) }

    func measureSpeed() {
        if isMeasuring { return }
        let before = speed
        let start = SpeedTest.Run(since: .now)
        drop()
        speed = .measuring(start)
        measuring = Task {
            var run = start
            let down = await measure(.down)
            var up: SpeedTest.Reading?
            if let down, !Task.isCancelled {
                run.goUp(after: down.bits, at: .now)
                speed = .measuring(run)
                up = await measure(.up)
            }
            // Stopped by hand: what was known before still holds.
            speed = Task.isCancelled ? before == .failed ? .unknown : before : down.map { .known(SpeedTest(down: $0.bits, up: up?.bits, delay: $0.delay)) } ?? .failed
        }
    }
    private func measure(_ way: SpeedTest.Way) async -> SpeedTest.Reading? {
        speedNow = 0
        #if DEBUG
        if isPretending {
            let full = way == .down ? 214e6 : 96e6
            for i in 1...16 where !Task.isCancelled { try? await Task.sleep(for: .milliseconds(500)); now = .now; speedNow = full * (1 - exp(-Double(i) / 3)) * (1 + 0.04 * sin(Double(i) * 2)) }
            return SpeedTest.Reading(bits: full, delay: 28)
        }
        #endif
        let following = Task {
            var flow = await Task.detached { Flow() }.value
            while true {
                try? await Task.sleep(for: .milliseconds(500))
                if Task.isCancelled { return }
                let now = flow.read()
                speedNow = (way == .down ? now.down : now.up) * 8
            }
        }
        defer { following.cancel() }
        return await SpeedTest.measure(way)
    }
    func stopMeasuring() { measuring?.cancel() }
    var isMeasuring: Bool { if case .measuring = speed { true } else { false } }

    /// Only while the page of the internet is open, and again only when the Mac is on another network.
    private func lookOutside() {
        guard let n = vitals?.network, n.link != .none else { outside = .unknown; outsideOf = ""; return }
        let network = "\(n.link) \(n.router ?? "") \(n.address ?? "") \(n.hasTunnel)"
        guard network != outsideOf, outside != .asking else { return }
        outsideOf = network
        outside = .asking
        Task {
            #if DEBUG
            if isPretending { try? await Task.sleep(for: .milliseconds(600)); outside = .known("203.0.113.47"); return }
            #endif
            outside = await OutsideAddress.ask().map(Outside.known) ?? .failed
        }
    }

    /// When the internet is gone anyway there is nothing to ask.
    func rejoinNow() { Task { await rejoin() } }
    /// Off and on again: macOS then finds the network it knows by itself. The radio answers slowly, so it is never asked on the main thread.
    private func rejoin() async {
        guard !isJoining else { return }
        isJoining = true
        put("wifi", nil)
        defer { isJoining = false }
        #if DEBUG
        if isPretending {
            try? await Task.sleep(for: .milliseconds(1400))
            if Self.isStuck { fail("wifi", tr("Wi‑Fi qayta ulanmadi"), tr("Menyu qatoridagi Wi‑Fi belgisidan tarmoqni tanlaş kerak")) } else { outage = nil }
            return
        }
        #endif
        guard await WiFi.turn(on: false) else { return fail("wifi", tr("Wi‑Fi qayta ulanmadi"), tr("macOS ruxsat bermadi")) }
        try? await Task.sleep(for: .seconds(1))
        // It must never stay off because of this.
        for _ in 0..<5 {
            if await WiFi.turn(on: true) { break }
            try? await Task.sleep(for: .seconds(1))
        }
        // The last look may still be from before.
        await lookAgain()
        for _ in 0..<30 {
            if vitals?.network.link == .wifi, vitals?.network.address != nil { return }
            try? await Task.sleep(for: .milliseconds(500))
        }
        fail("wifi", tr("Wi‑Fi qayta ulanmadi"), tr("Menyu qatoridagi Wi‑Fi belgisidan tarmoqni tanlaş kerak"))
    }
    var wifiName: String? {
        #if DEBUG
        if isPretending { return BarDebug.word("Uy", "Дом", "Home") }
        #endif
        return vitals?.network.wifiName
    }

    /// After that the Mac goes to sleep by itself again.
    func stayAwake(_ how: Awake) {
        switch how {
        case .no: stay.release(); (awake, awakeUntil) = (.no, nil)
        case .always: keepAwake(how, until: .distantFuture)
        case .hour, .four: keepAwake(how, until: .now + how.rawValue * 3600)
        }
        if remembersAwake { store.awake = awakeUntil.map { (how, $0) } }
    }
    private func keepAwake(_ how: Awake, until: Date) {
        stay.hold(until: until, reason: "Cubeam")
        (awake, awakeUntil) = (stay.until == nil ? .no : how, stay.until)
    }
    /// macOS counts the time by itself, but the end may have passed while the lid was closed.
    private func endAwake() { if let until = awakeUntil, until <= .now { stayAwake(.no) } }
    private var remembersAwake: Bool {
        #if DEBUG
        // A bare trial copy shares its settings with the app the person is using.
        return !isPretending && Bundle.main.bundleURL.pathExtension == "app"
        #else
        return true
        #endif
    }
    var awakeChoice: Awake { awakeUntil == nil ? .no : awake }

    func copy(_ text: String) {
        copied = text
        // A made-up address must not take the place of what the person has copied.
        #if DEBUG
        let isReal = !isPretending
        #else
        let isReal = true
        #endif
        if isReal {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
        Task { try? await Task.sleep(for: .seconds(1.6)); if copied == text { copied = nil } }
    }

    func setLogin(_ on: Bool) {
        startsAtLogin = on
        asksAboutLogin = false
        put("login", nil)
        #if DEBUG
        if isPretending {
            if Self.isStuck, on { startsAtLogin = false; fail("login", tr("macOS ruxsat bermadi"), tr("Tizim sozlamalarida Kiriş obyektlari bölimidan yoqiş kerak")) }
            return
        }
        #endif
        store.askedAboutLogin = true
        store.startsAtLogin = on
        Task {
            defer { BarControl.tellChanged() }
            guard await !BarControl.setLogin(on) else { return }
            startsAtLogin = !on
            store.startsAtLogin = !on
            fail("login", tr("macOS ruxsat bermadi"), tr("Tizim sozlamalarida Kiriş obyektlari bölimidan yoqiş kerak"))
        }
    }

    private func keep(_ write: (BarStore) -> Void) {
        #if DEBUG
        if isPretending { return }
        #endif
        write(store)
    }

    // MARK: Keys

    enum Key { case up, down, left, right, enter }
    /// The big line takes left and right for itself: they move the held second.
    static let line = "line"
    private(set) var steps = 0
    func move(by n: Int) { steps += n }

    func key(_ k: Key) {
        if k == .enter {
            if let cursor, places[cursor] != nil { pressed += 1 } else { cursor = question != nil ? "deed-1" : places["deed-0"] != nil ? "deed-0" : first }
            return
        }
        guard let at = cursor.flatMap({ places[$0] }) else { cursor = question != nil ? "deed-1" : first; return }
        if cursor == Self.line, k == .left || k == .right { steps += k == .right ? 1 : -1; return }
        // The nearest place on that side; one that lies more straight ahead is nearer.
        func way(_ r: CGRect) -> CGFloat? {
            // What lies under or beside any part of it counts as straight ahead.
            let x = r.midX - at.midX, y = r.midY - at.midY, offX = max(0, r.minX - at.maxX, at.minX - r.maxX), offY = max(0, r.minY - at.maxY, at.minY - r.maxY)
            let (ahead, aside) = k == .left || k == .right ? (k == .right ? x : -x, offY) : (k == .down ? y : -y, offX)
            return ahead > 4 && aside < ahead * 3 + 60 ? ahead + aside * 2 : nil
        }
        let next = places.filter { $0.key != cursor }.compactMap { id, r in way(r).map { (id, $0) } }.min { ($0.1, $0.0) < ($1.1, $1.0) }
        if let next { cursor = next.0 }
    }
    private var first: String? { places.min { (($0.value.minY / 10).rounded(), $0.value.minX) < (($1.value.minY / 10).rounded(), $1.value.minX) }?.key }
}

/// Something that can be done right where it is told.
struct BarDeed {
    let title: String
    var isSoft = false, isOff = false
    var help = ""
    let run: @MainActor () -> Void
    init(_ title: String, isSoft: Bool = false, isOff: Bool = false, help: String = "", run: @escaping @MainActor () -> Void) { (self.title, self.isSoft, self.isOff, self.help, self.run) = (title, isSoft, isOff, help, run) }
}

/// What the main window last found that can go, left there for the menu bar. After two weeks nobody knows whether it still holds.
struct JunkNote: Codable, Equatable {
    var at: Date, bytes: Int64
    /// The same bytes by the part of the disk they lie in, `DiskParts.Kind`. nil in a note of an older version.
    var shares: [String: Int64]?
    /// By section and reason, with its ticks. nil in a note of an older version, and then the panel has nothing to show.
    var list: QuickList?
    /// Ticks set in the panel since then, by `QuickList.key`. The window and the next reading take them over.
    var ticks: [String: Bool]?
    /// Read without Full Disk Access.
    var isPartial: Bool?
    var isStale: Bool { -at.timeIntervalSinceNow > 14 * 86_400 }
}

extension Program {
    /// An ordinary app of the person. What belongs to macOS or to a project is not closed from a list.
    var canClose: Bool { !isSystem && !holdsWork && !bundle.isEmpty && bundle != "/System/Library/CoreServices/Finder.app" && id.pid != getpid() }
}

extension Matter {
    var kind: Int { switch self { case .busy: 0; case .froze: 1; case .idle: 2; case .ill: 3; case .low: 4; case .fine: 5 } }
    var isTrouble: Bool {
        switch self {
        case .fine: false
        case .ill(let d): d.cause != .lowPower && d.cause != .fine
        default: true
        }
    }
}

/// When each app was last in front. macOS keeps no such list, so it is written down from the moment the menu bar starts.
@MainActor final class LastFront {
    private var times: [pid_t: Date] = [:]
    private var began = Date.now, observers: [any NSObjectProtocol] = []

    func start() {
        guard observers.isEmpty else { return }
        began = .now
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] n in
                let pid = (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
                MainActor.assumeIsolated { if let pid { self?.times[pid] = .now } }
            })
        }
    }

    /// Ordinary apps that somebody opened to look at.
    var open: [App] {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        var out: [App] = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && !app.isTerminated {
            guard let url = app.bundleURL, !url.path.hasPrefix("/System/Library/") else { continue }
            let pid = app.processIdentifier
            out.append(App(pid: pid, id: app.bundleIdentifier ?? "", url: url, seen: pid == front ? .now : times[pid] ?? max(began, app.launchDate ?? began)))
        }
        let there = Set(out.map(\.pid))
        times = times.filter { there.contains($0.key) }
        return out
    }

    struct App: Sendable {
        let pid: pid_t, id: String, url: URL, seen: Date
        /// Those that wait for messages are doing their work in the background. What an app is stands in a file of its own, so this is not asked on the main thread.
        var waits: Bool {
            if ["com.apple.mail", "com.apple.iCal", "com.apple.reminders", "com.microsoft.Outlook", "com.microsoft.teams2", "com.tinyspeck.slackmacgap", "com.readdle.SparkDesktop"].contains(id) { return true }
            if let old = Self.known.withLock({ $0[url] }) { return old }
            let new = Bundle(url: url)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String == "public.app-category.social-networking"
            Self.known.withLock { $0[url] = new }
            return new
        }
        private static let known = Mutex<[URL: Bool]>([:])
    }
}

extension DiskSpace {
    /// So little that macOS itself begins to suffer.
    var isTight: Bool { free < Self.least(of: total) }
    static func least(of total: Int64) -> Int64 { max(5_000_000_000, total / 50) }
}

/// Kept with the main app's own settings, so both see the same.
@MainActor struct BarStore {
    nonisolated(unsafe) private let d: UserDefaults
    nonisolated init() {
        #if DEBUG
        // A trial has settings of its own and never writes into those of the app somebody uses.
        if BarDebug.isAtWork { d = .standard; return }
        #endif
        d = BarControl.isHelper ? UserDefaults(suiteName: BarControl.mainID) ?? .standard : .standard
    }

    /// The person wants it in the menu bar. Whoever says so themselves waits no longer.
    var wanted: Bool {
        get { !waits && d.object(forKey: "bar.wanted") as? Bool ?? true }
        nonmutating set { d.set(newValue, forKey: "bar.wanted"); if waits { waits = false } }
    }
    /// Somebody new gets to know the app first: for them the panel comes when the first check has ended. Nobody else ever has this mark.
    nonisolated var waits: Bool {
        get { d.bool(forKey: "bar.waits") }
        nonmutating set { d.set(newValue ? true : nil, forKey: "bar.waits") }
    }
    /// It has come by itself, and nobody has been told of it yet.
    var isNews: Bool {
        get { d.bool(forKey: "bar.news") }
        nonmutating set { d.set(newValue ? true : nil, forKey: "bar.news") }
    }
    var startsAtLogin: Bool {
        get { d.bool(forKey: "bar.login") }
        nonmutating set { d.set(newValue, forKey: "bar.login") }
    }
    /// Where the app stood when it was registered for that.
    nonisolated static let place = "bar.place"
    var place: String? {
        get { d.string(forKey: Self.place) }
        nonmutating set { d.set(newValue, forKey: Self.place) }
    }
    var askedAboutLogin: Bool {
        get { d.bool(forKey: "bar.askedLogin") }
        nonmutating set { d.set(newValue, forKey: "bar.askedLogin") }
    }
    /// Devices whose low charge has been told of.
    var toldLow: [String] {
        get { d.stringArray(forKey: "bar.toldLow") ?? [] }
        nonmutating set { d.set(newValue, forKey: "bar.toldLow") }
    }
    /// Launch files whose failure somebody has seen, each with the number it ends with.
    var seenFailures: [String] {
        get { d.stringArray(forKey: "bar.seenFailures") ?? [] }
        nonmutating set { d.set(newValue, forKey: "bar.seenFailures") }
    }
    /// Since when the script of a launch file has not been there.
    var missedScripts: [String: Date] {
        get { d.dictionary(forKey: "bar.missedScripts") as? [String: Date] ?? [:] }
        nonmutating set { d.set(newValue.isEmpty ? nil : newValue, forKey: "bar.missedScripts") }
    }
    /// When the panel last cleaned, so that the main window looks at its lists again.
    var quickAt: Date? {
        get { d.object(forKey: "bar.quickAt") as? Date }
        nonmutating set { d.set(newValue, forKey: "bar.quickAt") }
    }
    var beside: BarModel.Beside {
        get { d.string(forKey: "bar.beside").flatMap(BarModel.Beside.init) ?? .space }
        nonmutating set { d.set(newValue.rawValue, forKey: "bar.beside") }
    }
    /// By the name of the card, only those somebody has pressed.
    var cards: [PanelPlan.Card: Bool] {
        get { Dictionary(uniqueKeysWithValues: (d.dictionary(forKey: "bar.cards") as? [String: Bool] ?? [:]).compactMap { k, v in PanelPlan.Card(rawValue: k).map { ($0, v) } }) }
        nonmutating set { d.set(newValue.isEmpty ? nil : Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.rawValue, $0.value) }), forKey: "bar.cards") }
    }
    /// How long the Mac and its screen may not go off, and the moment that ends.
    var awake: (how: BarModel.Awake, until: Date)? {
        get {
            guard let how = (d.object(forKey: "bar.awake") as? Double).flatMap(BarModel.Awake.init), how != .no, let until = d.object(forKey: "bar.awakeUntil") as? Date else { return nil }
            return (how, until)
        }
        nonmutating set { d.set(newValue?.how.rawValue, forKey: "bar.awake"); d.set(newValue?.until, forKey: "bar.awakeUntil") }
    }
    var junk: JunkNote? {
        get { d.data(forKey: "bar.junk").flatMap { try? JSONDecoder().decode(JunkNote.self, from: $0) }.flatMap { $0.isStale ? nil : $0 } }
        nonmutating set { d.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "bar.junk") }
    }
    /// Set in the main app; nil leaves it to what is on this Mac.
    var showsDeveloper: Bool? { d.object(forKey: AppModel.developerKey) as? Bool }
    /// `BarControl.stamp` of the running menu bar, so that an updated or moved app knows to start it again.
    var version: String? {
        get { d.string(forKey: "bar.version") }
        nonmutating set { d.set(newValue, forKey: "bar.version") }
    }
    var isDiaryDue: Bool { DiaryWork.isDue(d) }
    /// What the daily look at worktrees last found, in bytes.
    var pile: Int64 { Int64(d.integer(forKey: "watch.pile")) }
    nonisolated var history: DiskHistory {
        get {
            let flat = d.array(forKey: "disk.history") as? [Int] ?? []
            return DiskHistory(stride(from: 0, to: flat.count - 1, by: 2).map { .init(day: flat[$0], free: Int64(flat[$0 + 1])) })
        }
        nonmutating set { d.set(newValue.days.flatMap { [$0.day, Int($0.free)] }, forKey: "disk.history") }
    }
}
