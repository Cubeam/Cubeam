import CubeamCore
import Foundation
import Observation

/// `Cubeam --background <out|back> <what>`: the main program takes launch files away or puts them back for the panel, for only it may look into the Trash.
/// One line comes back, an `LaunchWork.Answer`.
enum BackgroundWords {
    static let argument = "--background"
    enum Word: String { case out, back }

    nonisolated static func answerAndQuit(_ words: [String]) -> Never {
        guard let word = words.first.flatMap(Word.init) else { exit(1) }
        #if DEBUG
        // A trial never touches what the Mac somebody works on starts by itself.
        if ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] == nil { exit(1) }
        #endif
        let data = Data((words.dropFirst().first ?? "").utf8), w = FinishedWords.workspace()
        // The panel may be gone before the work is over, and what was begun is finished without it.
        signal(SIGPIPE, SIG_IGN)
        Task.detached(priority: .userInitiated) {
            // One at a time, as with the rest that the panel moves.
            let turn = QuickClean.turn(in: w, id: BarControl.mainID), work = LaunchWork(w, id: BarControl.mainID)
            var answer = LaunchWork.Answer()
            switch word {
            case .out: if let items = try? JSONDecoder().decode([CleanItem].self, from: data) { answer = await work.takeAway(items) }
            case .back: if let paths = try? JSONDecoder().decode([String].self, from: data) { answer = work.putBack(paths) }
            }
            turn?.end()
            let line = ((try? JSONEncoder().encode(answer)) ?? Data()) + [10]
            _ = line.withUnsafeBytes { write(1, $0.baseAddress, $0.count) }
            exit(0)
        }
        dispatchMain()
    }
}

/// What goes on or comes back by itself on this Mac, as the second half of the page of projects shows it.
@MainActor @Observable final class BackgroundModel {
    /// Which part of the page a row stands in.
    enum Part { case lost, failing, own }
    /// Taken away from here a little while ago. It stays in its place in the list, with the way back.
    struct Gone: Equatable, Identifiable {
        let id: String, name: String, files: [Launcher], sign: Launcher.Sign, part: Part
        /// Where in the list it stood, and in which project.
        let at: Int, group: String?
        var time = Date.now
    }

    private(set) var now = Background()
    private(set) var isShown = false
    /// The row that shows more of itself.
    var opened: String?
    private(set) var gone: [Gone] = []
    /// Failures that somebody has looked at.
    private var seen: Set<String>
    @ObservationIgnored private let store: BarStore
    @ObservationIgnored private let watch: BackgroundWatch
    @ObservationIgnored private var changes = 0
    @ObservationIgnored private var isAtWork = false
    @ObservationIgnored private var lookedAt = Date.distantPast
    #if DEBUG
    @ObservationIgnored private var isPretending = false
    #endif

    init(store: BarStore) {
        self.store = store
        seen = Set(store.seenFailures)
        watch = BackgroundWatch(FinishedWords.workspace(), missed: store.missedScripts)
    }

    var isEmpty: Bool { now.isEmpty && gone.isEmpty }
    /// How many fail, until somebody has looked. Another failure is counted anew.
    var news: Int { now.failures.isSubset(of: seen) ? 0 : now.failing.count }

    // MARK: The page

    /// Whoever comes because of a failure finds it first.
    func enter() { opened = nil; isShown = news > 0 }
    func leave() { rest(); opened = nil; isShown = false }
    /// The panel closes, and may be opened again right away.
    func rest() { if isShown { note() } }
    func show(_ on: Bool) {
        if !on { rest() }
        opened = nil
        isShown = on
    }
    func toggle(_ row: String) { opened = opened == row ? nil : row }
    private func note() { seen = now.failures; keepSeen() }
    private func keepSeen() {
        #if DEBUG
        // What is made up is not to be remembered by the real one.
        if isPretending { return }
        #endif
        if Set(store.seenFailures) != seen { store.seenFailures = seen.sorted() }
    }

    // MARK: Looking

    /// Every five minutes while the panel is closed: often enough to tell a script that keeps failing from one that failed once.
    func lookQuietly(_ listeners: [Listener]) async { if -lookedAt.timeIntervalSinceNow > 290 { await look(listeners) } }
    func look(_ listeners: [Listener]) async {
        #if DEBUG
        if isPretending { return }
        #endif
        guard !isAtWork else { return }
        lookedAt = .now
        let turn = changes, new = await watch.look(listeners)
        // Something was taken away or put back meanwhile, and this look may still know the old.
        guard turn == changes, !isAtWork else { return }
        take(new)
    }
    private func take(_ new: Background) {
        if new.missed != store.missedScripts { store.missedScripts = new.missed }
        if now != new { now = new }
        // One that works again and fails later is news.
        if !seen.isSubset(of: new.failures) { seen.formIntersection(new.failures); keepSeen() }
        let there = Set((new.lost + new.failing).map(\.id) + new.own.flatMap { row in switch row { case .one(let l): [l.id]; case .many(let g): g.members.map(\.id) } })
        let left = gone.filter { g in g.time.timeIntervalSinceNow > -3600 && !g.files.contains { there.contains($0.id) } }
        if gone != left { gone = left }
    }

    /// They have ended, and the next look will not find them.
    func forget(_ ids: [Running.ID]) {
        let left = now.open.filter { !$0.processes.allSatisfy(ids.contains) }
        if left.count != now.open.count { now.open = left; changes += 1 }
    }

    // MARK: Taking away and putting back

    /// `files` go together. Each comes back by itself when `isEach`.
    func takeAway(_ files: [Launcher], name: String, part: Part, at: Int, group: String? = nil, isEach: Bool = false) async -> LaunchWork.Answer {
        let answer = await work(.out, files.map(\.item), files.map(\.id)), went = files.filter { answer.done.contains($0.id) }
        guard !went.isEmpty else { return answer }
        if isEach {
            gone += files.enumerated().filter { answer.done.contains($1.id) }.map { Gone(id: "gone-" + $1.id, name: $1.name, files: [$1], sign: $1.sign, part: part, at: at + $0, group: group) }
        } else { gone.append(Gone(id: "gone-" + went[0].id, name: name, files: went, sign: went.count > 1 ? .server : went[0].sign, part: part, at: at, group: group)) }
        now = now.without(Set(went.map(\.id)))
        return answer
    }
    func putBack(_ g: Gone) async -> LaunchWork.Answer {
        let paths = g.files.map(\.id), answer = await work(.back, paths, paths)
        let left = g.files.filter { !answer.done.contains($0.id) }
        gone.removeAll { $0.id == g.id }
        if !left.isEmpty { gone.append(Gone(id: g.id, name: g.name, files: left, sign: g.sign, part: g.part, at: g.at, group: g.group, time: g.time)) }
        return answer
    }
    private func work(_ word: BackgroundWords.Word, _ what: some Encodable, _ paths: [String]) async -> LaunchWork.Answer {
        isAtWork = true
        defer { isAtWork = false; changes += 1 }
        #if DEBUG
        if isPretending { return await pretend(word, paths) }
        #endif
        guard let data = try? JSONEncoder().encode(what),
              // macOS waits for each to end, and there may be several.
              let line = await BarControl.ask([BackgroundWords.argument, word.rawValue, String(decoding: data, as: UTF8.self)], limit: 60 + 45 * Double(paths.count)),
              let answer = try? JSONDecoder().decode(LaunchWork.Answer.self, from: Data(line.utf8)) else {
            var none = LaunchWork.Answer()
            for p in paths { none.failed[p] = tr("Keyinroq qayta urinib köring") }
            return none
        }
        return answer
    }

    #if DEBUG
    @ObservationIgnored private var whole = Background()
    func pose(_ b: Background) { isPretending = true; whole = b; now = b; gone = []; seen = []; opened = nil }
    /// Nothing is touched: what comes back is what was there at first.
    private func pretend(_ word: BackgroundWords.Word, _ paths: [String]) async -> LaunchWork.Answer {
        try? await Task.sleep(for: .milliseconds(500))
        var answer = LaunchWork.Answer()
        answer.done = paths
        if word == .back { now = whole.without(Set(gone.flatMap(\.files).map(\.id)).subtracting(paths)) }
        return answer
    }
    #endif
}

extension BarModel {
    static func row(_ l: Launcher) -> String { "launch-" + l.id }
    static func row(_ g: LaunchGroup) -> String { "launch-" + g.id }
    static func row(_ o: LeftOpen) -> String { "open-" + o.id }
    static let lostRow = "launch-lost"

    func lookAtBackground() async { if isForDeveloper { await background.look(vitals?.listeners ?? []) } }

    #if DEBUG
    /// The states of the second half, on a Mac that does not exist.
    func rear(_ word: String) {
        let b = background
        b.pose(.pretend(in: FileManager.default.temporaryDirectory.appending(path: "cubeam-rear-\(getpid())"), isLost: word == "rearlost"))
        b.show(word != "rearnews")
        switch word {
        case "rearopen": b.opened = b.now.failing.first.map { Self.row($0) }
        case "rearclaude": b.opened = b.now.open.first.map { Self.row($0) }
        case "rearask": asked = b.now.open.first.map { Self.row($0) }
        case "reargroup": if case .many(let g) = b.now.own.first { b.opened = Self.row(g) }
        case "rearaway": asked = b.now.failing.first.map { Self.row($0) }
        case "reargone": if let l = b.now.failing.first { takeAway([l], name: l.name, row: Self.row(l), part: .failing, at: 0) }
        case "rearfail": if let l = b.now.failing.first { put(Self.row(l), Attempt(stage: .failed, title: tr("\(l.name) olib taşlanmadi"), line: tr("macOS ruxsat bermadi"))) }
        default: break
        }
    }
    #endif

    /// `row` tells how it goes, and why it did not.
    func takeAway(_ files: [Launcher], name: String, row: String, part: BackgroundModel.Part, at: Int, group: String? = nil, isEach: Bool = false) {
        guard attempts[row]?.stage != .waits else { return }
        put(row, Attempt(title: tr("Olib taşlanmoqda")))
        Task {
            let answer = await background.takeAway(files, name: name, part: part, at: at, group: group, isEach: isEach)
            put(row, nil)
            if let why = answer.failed.values.sorted().first { fail(row, name.isEmpty ? tr("\(answer.failed.count) tasi olib taşlanmadi") : tr("\(name) olib taşlanmadi"), why) }
            await lookAtBackground()
        }
    }
    func putBack(_ g: BackgroundModel.Gone) {
        guard attempts[g.id]?.stage != .waits else { return }
        put(g.id, Attempt(title: tr("Qaytarilmoqda")))
        Task {
            let answer = await background.putBack(g)
            put(g.id, nil)
            if let why = answer.failed.values.sorted().first { fail(g.id, tr("\(g.name) qaytarilmadi"), why) } else if !answer.sleeping.isEmpty { say(tr("\(g.name) qaytarildi"), tr("Mac qayta yonganda avtomatik işga tuşadi")) }
            await lookAtBackground()
        }
    }
    /// It is asked to end, the way ^C asks. There is no harder way here: a database cut off in the middle may lose what it was writing.
    func stop(_ o: LeftOpen) {
        Task {
            await end(o.processes, o.name, row: Self.row(o), canForce: false)
            #if DEBUG
            if isPretending { if attempts[Self.row(o)] == nil { background.forget(o.processes) }; return }
            #endif
            await lookAtBackground()
        }
    }
}
