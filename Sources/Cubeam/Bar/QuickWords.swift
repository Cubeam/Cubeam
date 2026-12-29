import CubeamCore
import Foundation

/// `Cubeam --quick <word>`: the main program moves, puts back or erases for the panel, with its own rights and without a window.
/// It prints how far it is a few times a second, and a word to stop (SIGTERM) lets it finish the thing under way.
enum QuickWords {
    static let argument = "--quick"
    enum Word: String { case move, back, erase }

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
        // What lies in the Trash is known only when nobody else is at it. Until the work begins a word to stop simply ends this program.
        let turn = QuickClean.turn(in: FinishedWords.workspace(), id: BarControl.mainID)
        let quick = quick(), items = word == .move ? quick.items : quick.waiting.map(\.item), total = items.reduce(0) { $0 + $1.size }
        let meter = EraseMeter(items, at: ProcessInfo.processInfo.systemUptime)
        let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .global(qos: .userInitiated))
        stop.setEventHandler { meter.stop() }
        @Sendable func say(_ s: QuickClean.Step) {
            guard let data = try? JSONEncoder().encode(s) else { return }
            _ = (data + [10]).withUnsafeBytes { write(1, $0.baseAddress, $0.count) }
        }
        // One line after another, and nothing after the last one.
        let line = DispatchQueue(label: "uz.cubeam.quick"), clock = DispatchSource.makeTimerSource(queue: line)
        clock.schedule(deadline: .now() + 0.2, repeating: 0.25)
        clock.setEventHandler { let p = meter.progress; if word != .back, !p.isOver { say(.init(done: Int64(p.done * Double(total)), total: total)) } }
        @Sendable func work() async {
            let end = switch word { case .move: await quick.move(meter); case .back: quick.putBack(); case .erase: await quick.erase(meter) }
            await MainActor.run {
                let store = BarStore()
                if word != .erase { store.junk = .of(quick.items, at: store.junk?.at ?? .now) }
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
}

extension JunkNote {
    static func of(_ items: [CleanItem], at: Date, home: String = NSHomeDirectory()) -> JunkNote {
        JunkNote(at: at, bytes: items.reduce(0) { $0 + $1.size }, shares: Dictionary(items.map { (DiskParts.kind(of: $0, home: home).rawValue, $0.size) }, uniquingKeysWith: +))
    }
}

/// How far the clean-up of the panel is.
enum CleanStage: Equatable {
    case idle
    case moving(done: Int64, total: Int64)
    /// It waits in the Trash. `asks`: whether to erase it is being asked.
    case trashed(Int64, asks: Bool)
    case returning(Int64)
    case erasing(done: Int64, total: Int64)
    case freed(Int64)

    var isWork: Bool { switch self { case .moving, .erasing, .returning: true; default: false } }
    /// What lies in the Trash because of the panel.
    var waits: Int64? { switch self { case .trashed(let b, _), .returning(let b): b; default: nil } }
}

/// The clean-up inside the panel: started here, done by the main program.
extension BarModel {
    /// The blue button of the disk. Without a list that still holds, the main window reads the Mac first.
    func clean() {
        guard !stage.isWork else { return }
        guard let total = junk?.bytes, total > 0 else { BarControl.openMain("check"); return }
        stage = .moving(done: 0, total: total)
        leftover = nil
        work(.move, { .moving(done: $0.done, total: $0.total) }) { model, end, wasStopped in
            guard let end else { model.stage = .idle; if !wasStopped { BarControl.openMain("check") }; return }
            // What an earlier clean-up left there goes and comes back together with this one, so the figure says all of it.
            model.stage = end.waits > 0 ? .trashed(end.waits, asks: false) : .idle
            if end.waits > 0, end.failed > 0 { model.leftover = .init(count: end.failed, why: end.isForbidden ? tr("\(end.failed) ta faylga macOS ruxsat bermadi") : end.why) }
            if end.done == 0, !wasStopped { end.total == 0 ? BarControl.openMain("check") : model.say(tr("Fayllar köçirilmadi"), tr("Ular hozir işlatilyapti yoki özgargan"), .trouble) }
        }
    }
    /// The thing under way is finished first. What has gone already waits in the Trash like after a whole clean-up.
    func stopCleaning() {
        #if DEBUG
        if isPretending { pretended?.cancel(); stage = .idle; return }
        #endif
        isStopping = true
        if let worker { kill(worker, SIGTERM) }
    }
    func askToErase(_ on: Bool) { if let b = stage.waits, !stage.isWork { stage = .trashed(b, asks: on) } }
    func eraseCleaned() {
        guard let total = stage.waits, !stage.isWork else { return }
        stage = .erasing(done: 0, total: total)
        work(.erase, { .erasing(done: $0.done, total: $0.total) }) { model, end, wasStopped in
            guard let end else { model.stage = .trashed(total, asks: false); if !wasStopped { model.say(tr("Fayllar öçirilmadi"), "", .trouble) }; return }
            guard end.total > 0 else { return model.missed() }
            model.leftover = end.failed > 0 ? .init(count: end.failed, why: tr("\(end.failed) tasi Savatdan öçirilmadi. Keyinroq qayta urinib köring")) : model.leftover
            model.stage = end.waits > 0 ? .trashed(end.waits, asks: false) : .freed(end.done)
        }
    }
    func bringBackFiles() {
        guard let total = stage.waits, !stage.isWork else { return }
        stage = .returning(total)
        leftover = nil
        work(.back, { _ in .returning(total) }) { model, end, _ in
            if end?.total == 0 { return model.missed() }
            if let end, end.failed == 0 { model.stage = .idle } else {
                model.stage = .trashed(end?.waits ?? total, asks: false)
                model.say(tr("\(end?.failed ?? 1) tasi qaytarilmadi, Savatda qoldi"), "", .trouble)
            }
        }
    }

    /// The Trash was emptied in Finder or in the main window meanwhile.
    private func missed() { stage = .idle; say(tr("Fayllar Savatda topilmadi"), "", .trouble) }

    /// `end` is also told whether the person has stopped it.
    private func work(_ word: QuickWords.Word, _ now: @escaping @MainActor (QuickClean.Step) -> CleanStage, _ end: @escaping @MainActor (BarModel, QuickClean.Step?, Bool) -> Void) {
        isStopping = false
        #if DEBUG
        if isPretending { pretend(word, now, end); return }
        #endif
        Task.detached(priority: .userInitiated) { [weak self] in
            nonisolated(unsafe) var last: QuickClean.Step?
            let isFine = BarControl.follow([QuickWords.argument, word.rawValue], began: { pid in Task { @MainActor in
                self?.worker = pid
                if self?.isStopping == true { kill(pid, SIGTERM) }
            } }) { line in
                guard let step = try? JSONDecoder().decode(QuickClean.Step.self, from: Data(line.utf8)) else { return }
                last = step
                if !step.isOver { Task { @MainActor in if self?.stage.isWork == true { self?.stage = now(step) } } }
            }
            let over = isFine && last?.isOver == true ? last : nil
            await MainActor.run {
                guard let self else { return }
                self.worker = nil
                end(self, over, self.isStopping)
                self.cleaned()
            }
        }
    }
}
