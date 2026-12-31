import CubeamCore
import Foundation

/// `Cubeam --quick <word>`: the main program reads the Mac, cleans, puts back or erases for the panel, with its own rights and without a window.
/// It prints how far it is a few times a second, and a word to stop (SIGTERM) lets it finish the thing under way.
enum QuickWords {
    static let argument = "--quick"
    /// `look` is followed by the sections to read, `clean` by the sum the panel has shown and the ticks behind it.
    enum Word: String { case look, clean, back, erase }
    /// Among all programs of ours: one that only reads, and may be stopped at any time.
    static func onlyReads(_ words: [String]) -> Bool { words.contains(argument) && words.contains(Word.look.rawValue) }
    static func cleans(_ words: [String]) -> Bool { words.contains(argument) && (words.contains(Word.clean.rawValue) || words.contains(Word.erase.rawValue)) }

    private static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.3.0" }
    nonisolated static func quick(_ w: Workspace = FinishedWords.workspace()) -> QuickClean {
        var quick = QuickClean(w, id: BarControl.mainID, version: version, git: Git.locate(), runningApps: { AppModel.runningApps() })
        quick.ended = { freed, failed in Sharing.noteNow(freed: freed, failed: failed, in: w) }
        return quick
    }

    nonisolated static func answerAndQuit(_ words: [String]) -> Never {
        TreeWalker.forbidCloudDownloads()
        guard let word = words.first.flatMap(Word.init) else { exit(1) }
        #if DEBUG
        // A trial never touches the files of the Mac somebody works on.
        if ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] == nil { exit(1) }
        #endif
        // The panel may be gone before the work is over, and the work goes on without it.
        signal(SIGPIPE, SIG_IGN)
        if word == .look { look(words.dropFirst().compactMap(QuickList.Place.init)) }
        // What lies in the Trash is known only when nobody else is at it. Until the work begins a word to stop simply ends this program.
        let turn = QuickClean.turn(in: FinishedWords.workspace(), id: BarControl.mainID), quick = quick()
        let ticks = Dictionary(words.dropFirst().compactMap { w in w.firstIndex(of: "=").map { (String(w[..<$0]), String(w[w.index(after: $0)...])) } }, uniquingKeysWith: { _, b in b })
        let items = word == .clean ? quick.chosen(ticks.compactMapValues { ["0": false, "1": true][$0] }) : quick.waiting.map(\.item), total = items.reduce(0) { $0 + $1.size }
        let meter = EraseMeter(items, at: ProcessInfo.processInfo.systemUptime)
        let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .global(qos: .userInitiated))
        stop.setEventHandler { meter.stop() }
        // One line after another, and nothing after the last one.
        let line = DispatchQueue(label: "uz.cubeam.quick"), clock = DispatchSource.makeTimerSource(queue: line)
        clock.schedule(deadline: .now() + 0.2, repeating: 0.25)
        clock.setEventHandler { let p = meter.progress; if word != .back, !p.isOver { say(QuickClean.step(items, p)) } }
        @Sendable func work() async {
            var end: QuickClean.Step
            switch word {
            // The main window may have written another list since the panel read its own. What nobody has seen does not go.
            case .clean where ticks["sum"] != String(total): end = .init(done: 0, total: 0, isOver: true, waits: quick.waiting.reduce(0) { $0 + $1.item.size }); end.isOther = true
            case .clean, .look: end = await quick.clean(items, meter)
            case .back: end = quick.putBack()
            case .erase: end = await quick.erase(meter)
            }
            if let h = meter.held, h.bytes >= max(50_000_000, end.done / 10) { end.held = CubeWords.held([h]) }
            let isOther = end.isOther
            await MainActor.run {
                let store = BarStore()
                if word != .erase, !isOther {
                    let old = store.junk
                    store.junk = .of(quick.items, off: quick.off, rest: old?.list, at: old?.at ?? .now, isPartial: old?.isPartial)
                }
                store.quickAt = .now
            }
            withExtendedLifetime((stop, clock, turn)) { line.sync { clock.cancel(); say(end) } }
            exit(0)
        }
        // The word to stop is heard from here on.
        stop.setRegistrationHandler {
            signal(SIGTERM, SIG_IGN)
            clock.resume()
            Task.detached(priority: .userInitiated) { await work() }
        }
        stop.resume()
        dispatchMain()
    }
    private nonisolated static func say(_ s: some Encodable) {
        guard let data = try? JSONEncoder().encode(s) else { return }
        _ = (data + [10]).withUnsafeBytes { write(1, $0.baseAddress, $0.count) }
    }

    // MARK: Reading

    /// One section after another, so that the Mac stays free for whoever works on it. Everything is written down at the very end:
    /// a word to stop ends this program, and what was known before stays as it was.
    private nonisolated static func look(_ places: [QuickList.Place]) -> Never {
        let now = Looking(QuickLook(places)), clock = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))
        clock.schedule(deadline: .now(), repeating: 0.25)
        clock.setEventHandler { say(now.look) }
        clock.resume()
        Task.detached(priority: .userInitiated) {
            do { try await read(places, now) } catch { Journal.problem(.reading, error); exit(1) }
            withExtendedLifetime(clock) { clock.cancel() }
            now.change { $0.isOver = true }
            say(now.look)
            exit(0)
        }
        dispatchMain()
    }
    private final class Looking: @unchecked Sendable {
        private let lock = NSLock()
        private var state: QuickLook
        init(_ s: QuickLook) { state = s }
        var look: QuickLook { lock.withLock { state } }
        func change(_ c: (inout QuickLook) -> Void) { lock.withLock { c(&state) } }
    }
    private nonisolated static func read(_ places: [QuickList.Place], _ now: Looking) async throws {
        let w = FinishedWords.workspace(), folder = LastLook.folder(in: w, id: BarControl.mainID), quick = quick(w), asked = Date.now
        let turn = try await QuickClean.readingTurn(in: w, id: BarControl.mainID)
        defer { turn?.end() }
        let reading = Reading(w, git: Git.locate(), running: AppModel.runningApps()), isPartial = AppModel.access() == .missing
        var looks: [(section: Section, look: LastLook, isNew: Bool)] = []
        for place in places {
            // The window was at it while this one waited, so its list will do.
            let section = place.section
            if let known = LastLook.load(section.rawValue, version: version, in: folder), known.at > asked { looks.append((section, known, false)) } else {
                let tell: ProgressHandler = { p in now.change { $0.path = p.path } }
                looks.append((section, try await reading.look(at: section, progress: tell, also: tell), true))
            }
            let found = looks[looks.count - 1].look.items
            now.change { $0.end(place, found) }
        }
        let all = looks.flatMap(\.look.items), ticks = await MainActor.run { BarStore().junk?.ticks ?? [:] }, old = quick.items, was = Set(quick.chosen(ticks).map(\.id))
        // A thing the person has unticked, or ticked though it stays by itself, is so in the new list too.
        let on = Ticks.carry(was, from: old, to: all).ticked, off = Set(all.lazy.filter { !on.contains($0.id) }.map(\.id)), at = looks.map(\.look.at).min() ?? .now
        for l in looks where l.isNew { l.look.save(l.section.rawValue, version: version, in: folder) }
        quick.leave(all, off: off, at: at)
        await MainActor.run {
            let store = BarStore()
            store.junk = .of(all, off: off, at: at, home: w.home.path, isPartial: isPartial)
            store.quickAt = .now
        }
    }
}

extension QuickList.Place {
    var section: Section { switch self { case .junk: .junk; case .agents: .agents; case .developer: .developer; case .large: .large; case .apps: .apps } }
    /// In the order they are read. Whoever writes no programs has neither of the two sections for that.
    static func all(forDeveloper: Bool) -> [Self] { allCases.filter { forDeveloper || !$0.section.isForDevelopers } }
}

extension JunkNote {
    /// `all`: whatever the sections have found; the note counts what the panel may take. `rest` keeps what an earlier list had beside it.
    static func of(_ all: [CleanItem], off: Set<String>, rest: QuickList? = nil, at: Date, home: String = NSHomeDirectory(), isPartial: Bool? = nil) -> JunkNote {
        let own = CleanItem.once(all.filter(QuickClean.fits)), list = rest == nil ? QuickList(all, off: off) : QuickList(own, off: off, restOf: rest)
        return JunkNote(at: at, bytes: list.size, shares: Dictionary(own.map { (DiskParts.kind(of: $0, home: home).rawValue, $0.size) }, uniquingKeysWith: +), list: list, isPartial: isPartial)
    }
}

/// How far the panel's own reading or clean-up is.
enum CleanStage: Equatable {
    /// Nothing is under way: the list of the last reading, or nothing known yet.
    case idle
    case looking(QuickLook)
    case cleaning(QuickClean.Step)
    case erasing(QuickClean.Step)
    case returning
    case done(Outcome)

    /// What has come of it, until it was seen.
    struct Outcome: Equatable {
        /// The free room before, and how much there is more.
        var before: Int64 = 0, freed: Int64 = 0
        /// To the Trash, how many came back, and the size of what was erased.
        var moved: Int64 = 0, back = 0, erased: Int64 = 0
        /// Why less came free than was erased.
        var held = ""
        var failed = 0, name = "", why = "", isErasing = false
    }
    var isWork: Bool { switch self { case .looking, .cleaning, .erasing, .returning: true; default: false } }
    var isLooking: Bool { if case .looking = self { true } else { false } }
    var outcome: Outcome? { if case .done(let o) = self { o } else { nil } }
}

/// Reading and cleaning inside the panel: started here, done by the main program.
extension BarModel {
    /// What was found, whether it is ticked or not.
    var found: Int64 { junk?.list?.size ?? 0 }

    /// The list beside the panel. Whatever the last clean-up came to has been seen by then.
    func showFound() {
        if stage.outcome != nil { stage = .idle }
        go(.junk)
    }
    func look() {
        guard !stage.isWork else { return }
        let places = QuickList.Place.all(forDeveloper: isForDeveloper)
        asksBin = false
        stage = .looking(QuickLook(places))
        go(.junk)
        work(.look, places.map(\.rawValue), QuickLook.self, { .looking($0) }) { model, end, wasStopped in
            model.stage = .idle
            if end?.isOver != true {
                if !wasStopped { model.say(tr("Tekşirilmadi"), tr("Keyinroq qayta urinib köring"), .trouble) }
                if model.junk?.list == nil, model.page == .junk { model.go(nil) }
            }
        }
    }
    /// What is ticked in the list beside the panel, and only as it was shown there.
    func clean() {
        guard !stage.isWork, let list = junk?.list, list.chosen > 0 else { return }
        let ticks = list.parts.compactMap { p in p.on == p.size ? p.id + "=1" : p.on == 0 ? p.id + "=0" : nil }
        var first = QuickClean.Step(done: 0, total: list.chosen)
        for p in list.parts where p.on > 0 { first.left[p.place.rawValue, default: 0] += p.on }
        asksBin = false
        stage = .cleaning(first)
        work(.clean, ["sum=\(list.chosen)"] + ticks, QuickClean.Step.self, { .cleaning($0) }) { model, end, wasStopped in
            guard let end, !end.isOther else {
                model.stage = .idle
                if end != nil { model.say(tr("Röyxat yangilandi")) } else if !wasStopped { model.say(tr("Fayllar öçirilmadi"), "", .trouble) }
                return
            }
            model.binned = end.waits
            // Stopped before anything has gone.
            if end.freed == 0, end.moved == 0, end.failed == 0, end.done == 0 { model.stage = .idle; return }
            model.stage = .done(.init(before: end.before, freed: end.freed, moved: end.moved, erased: end.done - end.moved, held: end.held, failed: end.failed, name: end.name, why: end.isForbidden ? tr("\(end.failed) ta faylga macOS ruxsat bermadi") : end.why))
        }
    }
    /// The thing under way is finished first. What has gone already is told of like after a whole clean-up.
    func stopCleaning() {
        #if DEBUG
        if isPretending, !BarDebug.isAtWork { pretended?.cancel(); stage = .idle; return }
        #endif
        isStopping = true
        if let worker { kill(worker, SIGTERM) }
    }
    func eraseCleaned() {
        let total = binned, was = stage.outcome
        guard total > 0, !stage.isWork else { return }
        asksBin = false
        stage = .erasing(.init(done: 0, total: total))
        work(.erase, [], QuickClean.Step.self, { .erasing($0) }) { model, end, wasStopped in
            guard let end else { model.stage = was.map(CleanStage.done) ?? .idle; if !wasStopped { model.say(tr("Fayllar öçirilmadi"), "", .trouble) }; return }
            guard end.total > 0 else { return model.missed() }
            model.binned = end.waits
            guard end.done > 0 || end.failed > 0 else { model.stage = was.map(CleanStage.done) ?? .idle; return }
            // Both steps of one clean-up count together.
            let first = was.flatMap { $0.freed > 0 ? $0 : nil }
            model.stage = .done(.init(before: first?.before ?? end.before, freed: (first?.freed ?? 0) + end.freed, erased: (first?.erased ?? 0) + end.done, held: end.held, failed: end.failed,
                                      why: end.failed > 0 ? tr("\(end.failed) tasi Savatdan öçirilmadi. Keyinroq qayta urinib köring") : "", isErasing: true))
        }
    }
    func bringBackFiles() {
        guard binned > 0, !stage.isWork else { return }
        let was = stage.outcome
        asksBin = false
        stage = .returning
        work(.back, [], QuickClean.Step.self, { _ in .returning }) { model, end, _ in
            guard let end else { model.stage = was.map(CleanStage.done) ?? .idle; model.say(tr("Fayllar qaytarilmadi"), tr("Keyinroq qayta urinib köring"), .trouble); return }
            if end.total == 0 { return model.missed() }
            model.binned = end.waits
            var out = was ?? .init()
            (out.moved, out.back, out.failed, out.name, out.why) = (0, end.count, 0, "", "")
            model.stage = .done(out)
            if end.failed > 0 { model.say(tr("\(end.failed) tasi qaytarilmadi, Savatda qoldi"), end.why, .trouble) } else if !end.why.isEmpty { model.say(tr("\(end.count) ta fayl joyiga qaytarildi"), end.why, .trouble) }
        }
    }

    /// A tick of the page: all of a section, or one reason of it. The main program and the window learn of it from the note.
    func tick(_ place: QuickList.Place, _ reason: Reason? = nil) {
        guard !stage.isWork, var note = junk, var list = note.list else { return }
        let own = list.parts(of: place).filter { reason == nil || $0.reason == reason }, isOn = QuickList.tick(own) != .on
        for key in list.set(place, reason, to: isOn) { note.ticks = (note.ticks ?? [:]).merging([key: isOn]) { $1 } }
        note.list = list
        keepTicks(note)
    }

    /// The Trash was emptied in Finder or in the main window meanwhile.
    private func missed() { stage = .idle; binned = 0; say(tr("Fayllar Savatda topilmadi"), "", .trouble) }

    /// `end` is also told whether the person has stopped it.
    private func work<T: Decodable & Sendable>(_ word: QuickWords.Word, _ more: [String], _ kind: T.Type, _ now: @escaping @MainActor (T) -> CleanStage, _ end: @escaping @MainActor (BarModel, T?, Bool) -> Void) {
        isStopping = false
        #if DEBUG
        if isPretending, !BarDebug.isAtWork { pretend(word) { self.stage = ($0 as? T).map(now) ?? self.stage } end: { end(self, $0 as? T, false); self.cleaned() }; return }
        #endif
        Task.detached(priority: .userInitiated) { [weak self] in
            nonisolated(unsafe) var last: T?
            let isFine = BarControl.follow([QuickWords.argument, word.rawValue] + more, began: { pid in Task { @MainActor in
                self?.worker = pid
                if self?.isStopping == true { kill(pid, SIGTERM) }
            } }) { line in
                guard let step = try? JSONDecoder().decode(T.self, from: Data(line.utf8)) else { return }
                last = step
                Task { @MainActor in if self?.stage.isWork == true, self?.worker != nil { self?.stage = now(step) } }
            }
            let over = isFine ? last : nil
            await MainActor.run {
                guard let self else { return }
                self.worker = nil
                self.junk = BarStore().junk
                end(self, over, self.isStopping)
                self.cleaned()
            }
        }
    }
}
