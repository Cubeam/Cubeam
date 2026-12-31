import Foundation

/// An app that is open is closed before it goes, the way ⌘Q closes it: it may first ask the person about work that is not saved. Nobody is forced.
public struct Closing: Sendable {
    /// Asks every running copy of it to quit.
    let ask: @Sendable (String) async -> Void
    /// After some seconds, about those that are still open: one of them may be asking something, and its window should be seen.
    let late: @Sendable (Set<String>) async -> Void
    let running: @Sendable () -> Set<String>
    public init(ask: @escaping @Sendable (String) async -> Void, late: @escaping @Sendable (Set<String>) async -> Void = { _ in }, running: @escaping @Sendable () -> Set<String>) {
        self.ask = ask
        self.late = late
        self.running = running
    }

    /// The open apps that have to be closed for these to go, by inner name, and what people call them. What an app keeps goes only while it is closed, so its rows count too.
    /// `at`: where each of them runs from (`places`), for the programs a gone app left behind.
    public static func needed(for items: [CleanItem], running: Set<String>, at places: [String: Set<String>] = [:]) -> [String: String] {
        let open = Set(running.map { $0.lowercased() })
        return items.reduce(into: [:]) { out, i in
            if case .trace(let t) = i.kind, t.isGone { for (id, at) in t.helpers(places) where open.contains(id) { out[id] = at.sorted().first.map { (($0 as NSString).lastPathComponent as NSString).deletingPathExtension } } }
            guard let id = i.appID, open.contains(id) else { return }
            if case .application = i.kind { out[id] = i.name } else if out[id] == nil { out[id] = i.group.text }
        }
    }

    /// Of the programs gone apps left behind, the running copies that may be asked, by inner name. Another copy under the same name works for an app that stays.
    /// An app that was put in again since the reading keeps its helper: its rows will not go either.
    public static func leftBehind(_ items: [CleanItem], at places: [String: Set<String>], in workspace: Workspace) -> [String: Set<String>] {
        let all = items.compactMap { i -> (Trace, [String: Set<String>])? in
            guard case .trace(let t) = i.kind, t.isGone else { return nil }
            let h = t.helpers(places)
            return h.isEmpty ? nil : (t, h)
        }
        guard !all.isEmpty else { return [:] }
        let here = Set(AppScanner.bundles(in: workspace).map { $0.1.lowercased() })
        return all.filter { !here.contains($0.0.bundleID.lowercased()) }.reduce(into: [:]) { $0.merge($1.1) { $0.union($1) } }
    }

    /// Those that are still open in the end. `patience`: long enough to answer a question and to save.
    public func close(_ ids: Set<String>, in workspace: Workspace, patience: Duration = .seconds(60), lateAfter: Duration = .seconds(4), isStopped: @Sendable () -> Bool = { false }) async -> Set<String> {
        for id in ids { await ask(id) }
        let began = ContinuousClock.now
        var left = ids, isLate = false
        while true {
            left.formIntersection(running().map { $0.lowercased() })
            let passed = ContinuousClock.now - began
            if left.isEmpty || isStopped() || Task.isCancelled || passed >= patience { break }
            if !isLate, passed >= lateAfter { isLate = true; await late(left) }
            try? await Task.sleep(for: .milliseconds(100))
        }
        // Its helpers end a moment after it, and until then they write into its folders.
        let gone = ids.subtracting(left), homes = AppScanner.bundles(in: workspace).filter { gone.contains($0.1.lowercased()) }.map(\.0)
        let end = ContinuousClock.now + .seconds(5)
        while !homes.isEmpty, !isStopped(), !Task.isCancelled, ContinuousClock.now < end {
            let open = OpenFiles.now()
            if !homes.contains(where: open.workOn) { break }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return left
    }
}

extension Trace {
    /// Programs a gone app left behind that still run, out of its own leftovers: macOS starts them at every login (Figma's agent), and "later" would never come.
    /// Only a copy that runs from there counts: the same helper may work for an app that stays. `places`: where the open programs lie, by inner name in small letters.
    func helpers(_ places: [String: Set<String>]) -> [String: Set<String>] {
        let mine = Set(ids.map { $0.lowercased() }).intersection(places.keys)
        guard !mine.isEmpty, was.map(FileManager.default.fileExists) != true else { return [:] }
        let homes = parts.map { URL(filePath: $0.path).resolvingSymlinksInPath().path }
        return mine.reduce(into: [:]) { out, id in
            let at = places[id]!.filter { p in let p = URL(filePath: p).resolvingSymlinksInPath().path; return homes.contains { p == $0 || p.hasPrefix($0 + "/") } }
            if !at.isEmpty { out[id] = at }
        }
    }
}

extension CleanItem {
    /// The app this is, or belongs to. nil for what a gone app left and for everything that is no part of an app.
    public var appID: String? {
        switch kind {
        case .application(let id): id.lowercased()
        case .trace(let t): t.isGone ? nil : t.bundleID.lowercased()
        default: nil
        }
    }

    /// How a row stands while nothing uses it.
    public struct Standing: Sendable, Equatable, Codable { let note: Phrase, verdict: Verdict }

    /// Used by a program at this moment, so it is not ticked by itself and says why.
    func waiting(_ why: Phrase, _ verdict: Verdict = .review) -> CleanItem {
        var i = self
        i.whenFree = Standing(note: note, verdict: self.verdict)
        (i.note, i.verdict, i.preselected) = (why, verdict, false)
        return i
    }

    /// Of those that wait for a program, the ones that wait no more, as they stand now. A list is read once, and the program may be closed a minute later.
    /// None of them is ticked by it: ticks on a list somebody has seen are theirs.
    public static func freed(_ items: [CleanItem], in workspace: Workspace, running: Set<String>) -> [CleanItem] {
        let all = items.filter { $0.whenFree != nil }
        guard !all.isEmpty else { return [] }
        let open = OpenFiles.anew(), agents = AgentScanner(workspace, runningApps: running)
        let booted = all.contains { if case .simulator = $0.kind { true } else { false } } ? workspace.tools.simulators().map { Set($0.filter(\.isBooted).map(\.id)) } : []
        return all.compactMap { i in
            let isHeld = switch i.kind {
            case .junk: JunkScanner.isHeld(i.url, running, open)
            case .developer: DeveloperScanner.hold(on: i.url, DeveloperScanner.place(of: i.url, in: workspace)?.owners ?? [], running, open) != nil
            case .agent, .pieces: agents.hold(on: i, open) != nil
            case .simulator(let id): booted?.contains(id) ?? true
            default: true
            }
            guard !isHeld, let free = i.whenFree else { return nil }
            var i = i
            (i.note, i.verdict, i.whenFree) = (free.note, free.verdict, nil)
            return i
        }
    }
}
