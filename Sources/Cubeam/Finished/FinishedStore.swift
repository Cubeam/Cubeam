import CubeamCore
import Foundation

/// What the person has set about finished worktrees, and what was already asked. Kept with the main app's own settings, so both programs see the same.
struct FinishedStore {
    nonisolated(unsafe) private let d: UserDefaults
    init() {
        #if DEBUG
        // A trial has settings of its own: a bare binary would write into those of the real app.
        if let name = ProcessInfo.processInfo.environment["CUBEAM_STORE"], let own = UserDefaults(suiteName: name) { d = own; return }
        #endif
        d = BarControl.isHelper ? UserDefaults(suiteName: BarControl.mainID) ?? .standard : .standard
    }

    private func bool(_ key: String, _ usual: Bool) -> Bool { d.object(forKey: "finished." + key) as? Bool ?? usual }
    private func read<T: Decodable>(_ key: String) -> T? { d.data(forKey: "finished." + key).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    private func write(_ value: some Encodable, _ key: String) { d.set(try? JSONEncoder().encode(value), forKey: "finished." + key) }

    /// Nothing is watched and nothing goes until this is on.
    var isOn: Bool { get { bool("on", false) && d.object(forKey: AppModel.developerKey) as? Bool ?? true } nonmutating set { d.set(newValue, forKey: "finished.on") } }
    var tellsRoom: Bool { get { bool("room", true) } nonmutating set { d.set(newValue, forKey: "finished.room") } }
    var asks: Bool { get { bool("asks", false) } nonmutating set { d.set(newValue, forKey: "finished.asks") } }
    var goesWhenMerged: Bool { get { bool("merged", false) } nonmutating set { d.set(newValue, forKey: "finished.merged") } }
    /// In whole GB, as the slider shows it.
    var limit: Int { get { min(50, max(5, d.object(forKey: "finished.limit") as? Int ?? 15)) } nonmutating set { d.set(newValue, forKey: "finished.limit") } }
    var limitBytes: Int64 { Int64(limit) * 1_000_000_000 }
    /// Projects where nobody has to be asked any more, by path.
    var always: [String] { get { d.stringArray(forKey: "finished.always") ?? [] } nonmutating set { d.set(newValue, forKey: "finished.always") } }
    /// The heap that had gathered before was offered once.
    var hasOffered: Bool { get { bool("offered", false) } nonmutating set { d.set(newValue, forKey: "finished.offered") } }

    var rule: RoomRule { get { read("rule") ?? RoomRule() } nonmutating set { write(newValue, "rule") } }
    var book: AskBook { get { read("book") ?? AskBook() } nonmutating set { write(newValue, "book") } }
    var pulls: [String: [Pull]] { get { read("pulls") ?? [:] } nonmutating set { write(newValue, "pulls") } }

    /// What still holds of it. A merged one stays merged; the others are asked about again only while this is on.
    var settledPulls: [String: [Pull]] { isOn ? pulls : pulls.mapValues { $0.filter { $0.state == .merged } } }

    /// Projects GitHub said nothing about at the last look: on another server, not to be seen with this account, or there was no network.
    var silent: [String] { get { d.stringArray(forKey: "finished.silent") ?? [] } nonmutating set { if newValue != silent { d.set(newValue, forKey: "finished.silent") } } }
    func note(_ look: FinishedDesk.Look, of repositories: [String]) {
        pulls = pulls.merging(look.pulls) { $1 }
        silent = Set(silent).subtracting(repositories).intersection(self.repositories).union(look.silent).sorted()
    }

    /// Found by the last look through the home folder, the same list the daily watch uses.
    var repositories: [String] { get { d.stringArray(forKey: "watch.repositories") ?? [] } nonmutating set { d.set(newValue, forKey: "watch.repositories"); d.set(Date.now, forKey: "finished.searched") } }
    var searched: Date? { d.object(forKey: "finished.searched") as? Date }
}

/// `Cubeam --worktrees <word>`: the main program does the work with its own rights and without a window; the menu bar only asks and shows.
/// Full Disk Access belongs to the main app, and everything that is erased passes the same `Remover`.
enum FinishedWords {
    static let argument = "--worktrees"
    enum Word: String { case look, judge, room, erase, back, tidy, find }
    static func cleans(_ words: [String]) -> Bool { words.contains(argument) && words.contains(Word.erase.rawValue) }
    struct Room: Codable { var works: [FinishedWork], goal: Int64 }

    static func workspace() -> Workspace {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] { return .sandbox(URL(filePath: path)) }
        #endif
        return .live
    }
    static func desk(_ w: Workspace = workspace()) -> FinishedDesk? { FinishedDesk(w, id: BarControl.mainID, runningApps: { AppModel.runningApps() }) }

    static func answerAndQuit(_ words: [String]) -> Never {
        TreeWalker.forbidCloudDownloads()
        guard let word = words.first.flatMap(Word.init), let desk = desk() else { exit(1) }
        let data = Data((words.dropFirst().first ?? "").utf8)
        // Erasing is waited for; everything else gives way to whatever the person is doing.
        let priority: TaskPriority = [.erase, .back].contains(word) ? .userInitiated : .utility
        // The menu bar may be gone before the work is over, and the work goes on without it.
        signal(SIGPIPE, SIG_IGN)
        Task.detached(priority: priority) {
            func put(_ line: Data) {
                var rest = line + [10]
                while !rest.isEmpty {
                    let n = rest.withUnsafeBytes { write(1, $0.baseAddress, $0.count) }
                    if n < 0, errno == EINTR { continue }
                    guard n > 0 else { return }
                    rest.removeFirst(n)
                }
            }
            func say(_ v: some Encodable) -> Never {
                put((try? JSONEncoder().encode(v)) ?? Data())
                exit(0)
            }
            func ask<T: Decodable>(_ t: T.Type) -> T { if let v = try? JSONDecoder().decode(t, from: data) { v } else { exit(1) } }
            switch word {
            case .look:
                let store = FinishedStore(), some = ask([String].self)
                let look = await desk.look(some.map { URL(filePath: $0) }, known: store.pulls)
                store.note(look, of: some)
                say(look)
            case .judge: say(await desk.judged(ask([FinishedWork].self)))
            case .room: let r = ask(Room.self); say(await desk.room(r.works, goal: r.goal))
            case .erase:
                let order = ask(FinishedOrder.self)
                #if DEBUG
                // Only looks and tells, for a trial on a Mac somebody works on.
                if ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] == nil { exit(1) }
                #endif
                // Whoever asked for the steps gets the number of each on a line of its own, and the answer on the last line.
                let tells = words.last == Self.steps
                let out = await desk.erase(order) { n in if tells { put(Data("\(n)".utf8)) } }
                Sharing.note(out, in: workspace())
                say(out)
            case .back: say(desk.bringBack(ask([UUID].self)))
            case .tidy: desk.tidy(); say(true)
            // Without full access the walk could raise a question of macOS out of nowhere. Then it leaves those folders out, and what was known in them stays.
            case .find:
                let store = FinishedStore(), isFull = AppModel.hasFullAccess(), home = workspace().home.path + "/"
                let known = isFull ? [] : store.repositories.filter { p in WorktreeScanner.guarded.contains { p.hasPrefix(home + $0 + "/") || p == home + $0 } }
                store.repositories = Set(await desk.repositories(quietly: !isFull).map(\.path) + known).sorted()
                say(true)
            }
        }
        dispatchMain()
    }

    private static let steps = "steps"
    /// Erases and tells which one is under way.
    static func erase(_ order: FinishedOrder, began: @escaping @MainActor (Int) -> Void) async -> FinishedOutcome? {
        guard let data = try? JSONEncoder().encode(order) else { return nil }
        let words = [argument, Word.erase.rawValue, String(decoding: data, as: UTF8.self), steps]
        return await withCheckedContinuation { c in
            DispatchQueue.global(qos: .userInitiated).async {
                var last = ""
                _ = BarControl.follow(words, limit: 3600) { line in
                    #if DEBUG
                    if FinishedDebug.play != nil { FinishedDebug.say("erase: \(line.prefix(300))") }
                    #endif
                    if let n = Int(line) { Task { @MainActor in began(n) } } else { last = line }
                }
                c.resume(returning: try? JSONDecoder().decode(FinishedOutcome.self, from: Data(last.utf8)))
            }
        }
    }

    /// From the menu bar. nil when the main program did not answer.
    static func ask<T: Decodable>(_ word: Word, _ value: some Encodable, limit: Double = 300) async -> T? {
        #if DEBUG
        let began = Date.now
        defer { if FinishedDebug.play != nil { FinishedDebug.say(String(format: "%@ took %.1f s", word.rawValue, Date.now.timeIntervalSince(began))) } }
        #endif
        guard let data = try? JSONEncoder().encode(value), let answer = await BarControl.ask([argument, word.rawValue, String(decoding: data, as: UTF8.self)], limit: limit) else { return nil }
        return try? JSONDecoder().decode(T.self, from: Data(answer.utf8))
    }
}
