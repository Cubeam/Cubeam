import CoreServices
import Foundation

/// What an app that lies in the Trash has left on the disk, as it is told in the small window.
public struct LeftOffer: Codable, Sendable, Equatable, Identifiable {
    public struct Part: Codable, Sendable, Equatable {
        /// The thing in the list of the desk.
        public let item: String, size: Int64, places: Int
        public init(item: String, size: Int64, places: Int) { self.item = item; self.size = size; self.places = places }
    }
    public let app: ThrownApp
    /// What comes back by itself: ticked.
    public let files: Part?
    /// The memory of the app: talks, history, profile. Never ticked by us.
    public let inner: Part?
    /// What may be the person's own work. Never ticked by us.
    public var yours: Part?
    /// Never offered, only told.
    public let staying: [Staying]
    public var id: FileMark { app.mark }
    public var size: Int64 { (files?.size ?? 0) + (inner?.size ?? 0) + (yours?.size ?? 0) + staying.reduce(0) { $0 + $1.size } }
    public init(app: ThrownApp, files: Part?, inner: Part?, yours: Part? = nil, staying: [Staying]) { self.yours = yours; self.app = app; self.files = files; self.inner = inner; self.staying = staying }
}

/// The person said yes. `items`: what was ticked.
public struct LeftOrder: Codable, Sendable {
    public var apps: [ThrownApp], items: Set<String>
    public init(apps: [ThrownApp], items: Set<String>) { self.apps = apps; self.items = items }
}
public struct LeftOutcome: Codable, Sendable, Equatable {
    /// Those of which something went.
    public var apps: [ThrownApp] = [], size: Int64 = 0
    /// In how many places something stayed, and why.
    public var stayed = 0, why = ""
    public init() {}
}
public struct LeftReturn: Codable, Sendable, Equatable {
    /// Those of which something came back.
    public var apps: [ThrownApp] = [], size: Int64 = 0
    /// Some of it goes on lying in the Trash: something new stands in its place, or macOS did not let it go.
    public var isPartial = false
    public init() {}
}

/// Works out what an app has left when it was seen going into the Trash, and moves that after it when the person says so. Runs in the main program, which has the access to the disk.
///
/// `OriginJudge` waits ten minutes before it calls an app gone, for an update takes the old one away before the new one is there. An app that lies in the Trash itself, the same one
/// that stood in the folder for apps, is no such case, and a minute is enough. That holds only while every condition here is true, and only here: the judge, its objections,
/// `SafetyGuard` and the last look of `Remover` are the same as for everything else.
public struct LeftDesk: Sendable {
    /// Somebody may throw the old one away first and put the new one in by hand.
    public static let wait = 60.0
    /// Nobody is asked about less.
    public static let least: Int64 = 1_000_000

    public enum Refusal: String, Sendable, Codable {
        /// Not a minute yet, or one of its programs still runs. Later it may be right.
        case early, running
        /// Not in the Trash any more, or another thing under its name.
        case notInTrash
        /// The same app is on this Mac in another place too.
        case isHere
        /// Of macOS, Cubeam itself, or without an inner name.
        case notOurs
        public var mayPass: Bool { self == .early || self == .running }
    }

    let workspace: Workspace, id: String, fullAccess: Bool
    let runningApps: @Sendable () -> Set<String>
    /// All places macOS knows an app of this inner name in.
    let copies: @Sendable (String) -> [String]
    let now: @Sendable () -> Date
    /// Asks programs that run out of the leftovers to quit. It is given places, not inner names.
    let closing: Closing?
    /// They have no window with a question on it, so there is nothing to wait a minute for.
    let patience: Duration

    public init(_ w: Workspace, id: String, fullAccess: Bool = true, runningApps: @escaping @Sendable () -> Set<String>, closing: Closing? = nil) {
        let isLive = w.trashOverride == nil
        self.init(w, id: id, fullAccess: fullAccess, runningApps: runningApps, copies: { isLive ? Self.known($0) : [] }, now: { Date.now }, closing: closing)
    }
    init(_ w: Workspace, id: String, fullAccess: Bool = true, runningApps: @escaping @Sendable () -> Set<String>, copies: @escaping @Sendable (String) -> [String], now: @escaping @Sendable () -> Date, closing: Closing? = nil, patience: Duration = .seconds(10)) {
        workspace = w; self.id = id; self.fullAccess = fullAccess; self.runningApps = runningApps; self.copies = copies; self.now = now; self.closing = closing; self.patience = patience
    }

    // MARK: The conditions

    /// nil when all of them hold together. Asked before the reading, after it, and once more when the button is pressed.
    public func refusal(_ app: ThrownApp) -> Refusal? {
        let url = URL(filePath: app.to)
        guard !app.id.hasPrefix("com.apple."), !OwnID.isOwn(app.id), app.id != id.lowercased() else { return .notOurs }
        guard app.to.hasPrefix(AppWatch.trash(of: workspace)), FileMark(url) == app.mark else { return .notInTrash }
        guard AppScanner.bundleID(url)?.lowercased() == app.id else { return .notOurs }
        // Taken away in Cubeam's own window: what stayed was shown there, and the person has decided about it already.
        guard !TrashLedger.load(in: workspace, id: id).contains(where: { $0.moves.contains { $0.mark == app.mark } }) else { return .notOurs }
        let isInFolders = OriginReader.apps(in: workspace).contains { AppScanner.bundleID($0)?.lowercased() == app.id }
        guard !isInFolders, Remover.isGone(URL(filePath: app.from)), !copies(app.id).contains(where: { isAnother($0, than: app) }) else { return .isHere }
        guard now().timeIntervalSince(app.at) >= Self.wait else { return .early }
        let inside = app.to + "/"
        if runningApps().contains(where: { $0.lowercased() == app.id }) || Programs.now().all.contains(where: { $0.name.hasPrefix(inside) }) { return .running }
        return nil
    }
    private func isAnother(_ path: String, than app: ThrownApp) -> Bool {
        guard OwnCode.isOfPerson(path, home: workspace.home.path), let mark = FileMark(URL(filePath: path)) else { return false }
        return mark != app.mark
    }
    /// What macOS keeps a list of, what Spotlight knows, and the open disk images: those are in neither when nobody has started the app from there.
    private static func known(_ id: String) -> [String] {
        var all = ((LSCopyApplicationURLsForBundleIdentifier(id as CFString, nil)?.takeRetainedValue() as? [URL]) ?? []).map(\.path)
        let name = id.replacing("\\", with: "\\\\").replacing("'", with: "\\'")
        if let q = MDQueryCreate(nil, "kMDItemCFBundleIdentifier == '\(name)'c" as CFString, nil, nil) {
            MDQuerySetMaxCount(q, 50)
            if MDQueryExecute(q, CFOptionFlags(kMDQuerySynchronous.rawValue)) {
                for i in 0..<MDQueryGetResultCount(q) {
                    if let item = MDQueryGetResultAtIndex(q, i), let path = MDItemCopyAttribute(Unmanaged<MDItem>.fromOpaque(item).takeUnretainedValue(), kMDItemPath) as? String { all.append(path) }
                }
            }
        }
        for disk in FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeIsLocalKey], options: [.skipHiddenVolumes]) ?? []
        where disk.path != "/" && (try? disk.resourceValues(forKeys: [.volumeIsLocalKey]))?.volumeIsLocal == true {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: disk.path)) ?? [] where name.hasSuffix(".app") {
                let app = disk.appending(path: name)
                if AppScanner.bundleID(app)?.lowercased() == id { all.append(app.path) }
            }
        }
        return all
    }

    // MARK: Looking

    public struct Look: Codable, Sendable, Equatable {
        public var offers: [LeftOffer] = []
        /// Worth another look a little later.
        public var later: [ThrownApp] = []
        public init() {}
    }

    public func look(_ apps: [ThrownApp]) async throws -> Look {
        var look = Look(), ready: [ThrownApp] = []
        func sort(_ app: ThrownApp) -> Bool {
            guard let no = refusal(app) else { return true }
            if no.mayPass { look.later.append(app) }
            return false
        }
        for app in apps where sort(app) { ready.append(app) }
        guard fullAccess, !ready.isEmpty else { return look }

        // The whole Mac is read by one at a time.
        let turn = try await QuickClean.readingTurn(in: workspace, id: id)
        defer { turn?.end() }
        var facts = try await OriginKeeper.shared.facts(in: workspace, file: workspace.trashOverride == nil ? OriginKeeper.file(in: workspace, id: id) : nil, fullAccess: fullAccess, isWaitedFor: false)
        for app in ready { see(app, in: &facts) }
        var lines = Self.read([Line].self, offersFile) ?? []
        lines.removeAll { l in FileMark(URL(filePath: l.app.to)) != l.app.mark || ready.contains { $0.mark == l.app.mark } }
        for app in ready {
            let found = try await AppScanner(workspace, runningApps: runningApps(), ownBundleID: id, fullAccess: fullAccess).scan(only: app.id, facts: facts) { _ in }.first { $0.isGone && $0.bundleID.lowercased() == app.id }
            // Reading took a while, and the app may be back by now.
            guard let found, sort(app) else { continue }
            func row(_ s: Trace.Sort) -> CleanItem? { ([found.app] + found.leftovers).first { if case .trace(let t) = $0.kind { t.sort == s && t.isGone } else { false } } }
            func part(_ i: CleanItem?) -> LeftOffer.Part? { i.flatMap { i in if case .trace(let t) = i.kind { .init(item: i.id, size: i.size, places: t.count) } else { nil } } }
            let files = row(.all), inner = row(.inner), yours = row(.yours), offer = LeftOffer(app: app, files: part(files), inner: part(inner), yours: part(yours), staying: found.staying ?? [])
            guard (files?.size ?? 0) + (inner?.size ?? 0) >= Self.least else { continue }
            lines.append(Line(app: app, items: [files, inner, yours].compactMap { $0 }))
            look.offers.append(offer)
        }
        write(lines, to: offersFile)
        return look
    }

    /// Makes it one that has gone, with all it is made of read from where it lies now. So one that was put in today is known as well as an old one.
    /// These facts are thrown away afterwards: whoever else asks about the app hears what was known without this.
    private func see(_ app: ThrownApp, in facts: inout OriginFacts) {
        let url = URL(filePath: app.to)
        var p = ProgramReader.read(url, packages: Packages()), names: Set<String> = []
        func gather(_ u: OriginFacts.Unit) { names.insert(u.name); u.parts.forEach(gather) }
        facts.units.forEach(gather)
        (p.spoken, p.words) = SpokenNames.read(url, known: names)
        // The Trash may have given it a name of its own.
        if p.name != app.name { p.names.remove(p.name); p.names.insert(app.name); p.name = app.name }
        p.path = app.from
        if let old = facts.departed?.first(where: { $0.program.id == p.id })?.program { p.packages.formUnion(old.packages) }
        facts.departed = (facts.departed ?? []).filter { $0.program.id != p.id } + [.init(program: p, since: facts.at.addingTimeInterval(-OriginJudge.moment - 1))]
        // Its helpers are known to macOS in the Trash, and that is no other place.
        facts.elsewhere = facts.elsewhere.filter { !$0.value.isAt(app.to) }
        if workspace.trashOverride == nil, OwnCode.isAnywhere(app.from) { facts.moved.insert(app.from) }
    }

    // MARK: Moving

    /// Everything goes to the Trash, passing files too, so that all of it can come back.
    public func move(_ order: LeftOrder) async -> LeftOutcome {
        var out = LeftOutcome()
        let offered = Self.read([Line].self, offersFile) ?? [], remover = Remover(workspace, git: nil, runningApps: runningApps)
        guard let turn = QuickClean.turn(in: workspace, id: id) else { out.why = SafetyError.noPermission.localizedDescription; return out }
        defer { turn.end() }
        var kept = ledger
        for app in order.apps {
            guard let line = offered.first(where: { $0.app.mark == app.mark && $0.app.id == app.id }) else { out.why = tr("Amal yakunlanmadi. Qayta urinib köring"); continue }
            var isMoved = false
            for item in line.items where order.items.contains(item.id) {
                if let no = refusal(app) { out.stayed += item.places.count; out.why = Self.words(no); continue }
                let stubborn = await closing?.closeHelpers(in: item, workspace, patience: patience) ?? []
                guard stubborn.isEmpty else { out.stayed += item.places.count; out.why = SafetyError.notClosed.localizedDescription; continue }
                // That took its time, and the app may be back by now.
                if let no = refusal(app) { out.stayed += item.places.count; out.why = Self.words(no); continue }
                do {
                    let r = try await remover.moveToTrash(item)
                    guard !r.moves.isEmpty else { continue }
                    kept.append(Moved(app: app, removed: r))
                    // Whatever happens to this program, the way back is written down.
                    keep(kept)
                    isMoved = true
                    out.size += r.item.size
                    if let no = r.refused { out.stayed += no.item.places.count; out.why = no.reason }
                } catch SafetyError.missing {} catch {
                    out.stayed += item.places.count
                    out.why = RemovalFailure(item: item, error).reason
                }
            }
            if isMoved { out.apps.append(app) }
        }
        return out
    }
    private static func words(_ no: Refusal) -> String {
        switch no {
        case .running: SafetyError.appIsRunning.localizedDescription
        case .notInTrash: tr("Ilova Savatda yöq")
        case .isHere: SafetyError.changedSinceScan("Ilova qayta örnatilgan").localizedDescription
        case .early, .notOurs: SafetyError.protectedPlace.localizedDescription
        }
    }

    /// Back to every place that is empty. Where something stands by now nothing is touched, and what was there goes on lying in the Trash.
    public func bringBack(_ marks: [FileMark]) -> LeftReturn {
        var out = LeftReturn()
        guard let turn = QuickClean.turn(in: workspace, id: id) else { return out }
        defer { turn.end() }
        let remover = Remover(workspace, git: nil, runningApps: runningApps)
        var left: [Moved] = []
        // The last one first: a folder made anew for one must not stand in the way of another.
        for m in ledger.reversed() {
            guard marks.contains(m.app.mark), case .trace(let trace) = m.removed.item.kind else { left.insert(m, at: 0); continue }
            // A database and its newest entries come back together or not at all.
            let free = Set(trace.sets.filter { $0.allSatisfy { Remover.isGone(URL(filePath: $0.path)) } }.joined().map(\.path))
            let goes = m.removed.moves.filter { free.contains($0.from.path) }, stays = m.removed.moves.filter { !free.contains($0.from.path) }
            func some(_ moves: [Removed.Move]) -> Removed {
                let places = Set(moves.map(\.from.path))
                return Removed(item: m.removed.item.with(trace.parts.filter { places.contains($0.path) }, of: trace), moves: moves)
            }
            var isBack = false
            if !goes.isEmpty {
                do {
                    let part = some(goes), came = try remover.putBack(part)
                    isBack = true
                    out.size += part.item.size
                    if !came.lost.isEmpty { out.isPartial = true }
                } catch {}
            }
            let rest = isBack ? stays : m.removed.moves
            if !rest.isEmpty { out.isPartial = true; left.insert(Moved(app: m.app, removed: some(rest)), at: 0) }
            if isBack, !out.apps.contains(m.app) { out.apps.insert(m.app, at: 0) }
        }
        keep(left)
        return out
    }

    // MARK: What is written down

    private struct Line: Codable { let app: ThrownApp, items: [CleanItem] }
    private struct Record: Codable {
        struct Move: Codable { let from: String, to: String, mark: FileMark? }
        let app: ThrownApp, item: CleanItem, moves: [Move]
    }
    struct Moved { let app: ThrownApp, removed: Removed }

    private static func folder(in w: Workspace, id: String) -> URL { w.library.appending(path: "Application Support/\(id)") }
    private var offersFile: URL { Self.folder(in: workspace, id: id).appending(path: "left.json") }
    private static func trashFile(in w: Workspace, id: String) -> URL { folder(in: w, id: id).appending(path: "left-trash.json") }

    private var ledger: [Moved] { Self.ledger(in: workspace, id: id).filter { $0.removed.isThere } }
    private static func ledger(in w: Workspace, id: String) -> [Moved] {
        (read([Record].self, trashFile(in: w, id: id)) ?? []).map { r in Moved(app: r.app, removed: Removed(item: r.item, moves: r.moves.map { .init(from: URL(filePath: $0.from), to: URL(filePath: $0.to), mark: $0.mark) })) }
    }
    private func keep(_ all: [Moved]) {
        let file = Self.trashFile(in: workspace, id: id)
        guard !all.isEmpty else { try? FileManager.default.removeItem(at: file); return }
        write(all.map { m in Record(app: m.app, item: m.removed.item, moves: m.removed.moves.map { .init(from: $0.from.path, to: $0.to.path, mark: $0.mark) }) }, to: file)
    }
    /// Moved after an app and still in the Trash, for the main window.
    public static func waiting(in w: Workspace, id: String) -> [Removed] { ledger(in: w, id: id).map(\.removed).filter(\.isThere) }
    /// Whose things were moved. Needs no permission: the list is Cubeam's own file.
    public static func apps(in w: Workspace, id: String) -> [ThrownApp] { ledger(in: w, id: id).map(\.app).reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }

    private static func read<T: Decodable>(_ t: T.Type, _ file: URL) -> T? { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(t, from: $0) } }
    /// It names apps the person had, so nobody else on this Mac may read it.
    private func write(_ v: some Encodable, to file: URL) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(v).write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}
