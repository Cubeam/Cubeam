import Foundation

public struct InstalledApp: Identifiable, Sendable, Equatable, Codable {
    public var id: String { app.id }
    /// For an app that is gone, everything it left as one thing.
    public var app: CleanItem
    /// What it keeps outside itself and would make anew, a row for each purpose.
    public var leftovers: [CleanItem]
    public let bundleID: String
    /// When the person opened it last, as Finder says it. nil when macOS does not know.
    public var opened: Date?
    /// Dragged to the Trash some day, while what it kept elsewhere is still here.
    public var isGone = false
    /// What stays when it goes, and why. nil in a list from before this was told.
    public var staying: [Staying]?
    public var stays: Int64 { staying?.reduce(0) { $0 + $1.size } ?? 0 }
    public var total: Int64 { app.size + leftovers.reduce(0) { $0 + $1.size } }
    /// What goes when somebody says yes to the whole of it.
    public var parts: [CleanItem] { ([app] + leftovers).filter { !$0.needsOwnTick } }
    /// Nothing is left of it but what it remembered.
    public var isOnlyMemory: Bool { app.needsOwnTick }
    /// In how many places there is something of it.
    public var places: Int { ([app] + leftovers).reduce(0) { if case .trace(let t) = $1.kind { $0 + t.count } else { $0 } } }
}

public struct AppScanner: Sendable {
    let workspace: Workspace
    let runningApps: Set<String>
    let ownBundleID: String?
    /// Where the memory of earlier readings lies. Without one all is read anew.
    let memory: URL?
    let fullAccess: Bool
    public init(_ workspace: Workspace, runningApps: Set<String>, ownBundleID: String? = nil, memory: URL? = nil, fullAccess: Bool = true) {
        self.workspace = workspace
        self.runningApps = runningApps
        self.ownBundleID = ownBundleID
        self.memory = memory
        self.fullAccess = fullAccess
    }

    /// `only`: one program, by its inner name. The same judgement in seconds, for somebody who asks about one folder.
    /// `facts`: those that told whose the folder is, so that they are not read a second time.
    public func scan(only: String? = nil, facts known: OriginFacts? = nil, progress: @escaping ProgressHandler) async throws -> [InstalledApp] {
        let meter = ProgressMeter(progress), running = runningApps, home = workspace.home.path
        let found = Self.bundles(in: workspace).filter { !$0.1.hasPrefix("com.apple.") && $0.1 != ownBundleID }
        let wanted = only.map { id in found.filter { $0.1.lowercased() == id } } ?? found
        async let measured = concurrentMap(wanted) { url, id -> (InstalledApp, Int64) in
            meter.note(path: url.path)
            let m = try TreeWalker.measure(url)
            let used = (try? url.resourceValues(forKeys: [.contentAccessDateKey]))?.contentAccessDate
            // One that is open is in use today, whenever it was started. Whether it still is, the screen asks macOS itself: a list may be hours old.
            let opened = running.contains(id) ? .now : LastUse.opened(url)
            let name = url.deletingPathExtension().lastPathComponent
            let app = CleanItem(url: url, kind: .application(bundleID: id), name: name, group: "Ilovalar",
                                note: .plain(id), size: m.size, lastUsed: opened ?? used, verdict: .review)
            meter.note(path: url.path, bytes: m.size, items: 1)
            return (InstalledApp(app: app, leftovers: [], bundleID: id, opened: opened), m.shared)
        }
        let facts = if let known { known } else { try await OriginKeeper.shared.facts(in: workspace, file: memory, fullAccess: fullAccess) { meter.note(path: $0) } }
        let own = try await measured
        var apps = own.map(\.0)
        // Two copies of one app share their files, so those stay until the last copy goes.
        let copies = Dictionary(found.map { ($0.1.lowercased(), 1) }, uniquingKeysWith: +)
        let judge = OriginJudge(facts)
        let errands = OriginLeaving.errands(judge, for: only.map { [$0] }).filter { copies[$0.trace.bundleID] == 1 || $0.trace.isGone && !$0.isHere && !isOwn($0.trace.bundleID) }
        let looks = try await OriginLeaving.look(errands, judge.namesToLookFor(), home: home, guarded: fullAccess ? [] : OriginPlaces.guarded(in: workspace)) { meter.note(path: $0) }
        try Task.checkCancellation()
        var at = Dictionary(apps.enumerated().map { ($1.bundleID.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        for (e, look) in zip(errands, looks) {
            let l = OriginLeaving.weigh(e, look, judge)
            if let n = at.removeValue(forKey: l.id) {
                apps[n].leftovers = l.items(); apps[n].staying = l.staying()
                // Its own size holds only what nobody shares with it. What it shares with things that go along comes back too.
                if own[n].1 > 0 || apps[n].leftovers.contains(where: \.holdsClones) { apps[n].leftovers = try Self.weighed(apps[n].leftovers, beside: apps[n].app.url).sorted { $0.size > $1.size } }
            } else if l.isGone {
                // The first of these speaks for the app, the others are its rows.
                var rows = [l.whole, l.guarded(), l.memory].compactMap { $0 }
                if rows.contains(where: \.holdsClones) { rows = try Self.weighed(rows) }
                if let first = rows.first { apps.append(InstalledApp(app: first.named(l.name), leftovers: Array(rows.dropFirst()), bundleID: l.id, isGone: true, staying: l.staying())) }
            }
        }
        return apps.sorted { $0.total > $1.total }
    }

    /// The same rows, each with what really comes back when all of them go, and the app with them.
    static func weighed(_ rows: [CleanItem], beside app: URL? = nil) throws -> [CleanItem] {
        let places = rows.flatMap(\.places), first = app == nil ? 0 : 1
        let sizes = try TreeWalker.measure(together: (app.map { [$0] } ?? []) + places.map { URL(filePath: $0) })
        let now = Dictionary(zip(places, sizes.dropFirst(first)), uniquingKeysWith: { a, _ in a })
        return rows.map { row in
            guard case .trace(let t) = row.kind else { return row }
            return row.with(t.parts.map { Trace.Part(path: $0.path, size: now[$0.path] ?? $0.size) }.sorted { ($1.size, $0.path) < ($0.size, $1.path) }, of: t)
        }
    }

    /// Cubeam itself, also a copy of it that is only tried out: what those write is not told of as rubbish.
    private func isOwn(_ id: String) -> Bool { id == ownBundleID?.lowercased() || OwnID.isOwn(id) }

    /// Every app in the folders for apps, with its inner name.
    static func bundles(in w: Workspace) -> [(URL, String)] {
        let fm = FileManager.default
        var found: [(URL, String)] = []
        for folder in w.applicationFolders {
            for e in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                // One level of vendor folders, e.g. /Applications/Vendor/App.app
                let apps = e.pathExtension == "app" ? [e]
                    : ((try? fm.contentsOfDirectory(at: e, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "app" }
                found += apps.compactMap { a in bundleID(a).map { (a, $0) } }
            }
        }
        return found
    }

    static func bundleID(_ app: URL) -> String? {
        guard let data = try? Data(contentsOf: app.appending(path: "Contents/Info.plist")),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let id = plist["CFBundleIdentifier"] as? String, id.contains("."), id.count > 4 else { return nil }
        return id
    }
}
