import Foundation

/// Some of what a program left all over the disk, which program that is, and how to know its own code again.
public struct Trace: Sendable, Equatable, Codable {
    struct Part: Sendable, Equatable, Codable { var path: String, size: Int64 }
    /// What a part is for, in words that need no knowledge of macOS.
    public enum Sort: String, Sendable, Codable, CaseIterable { case files, settings, logs, code, state, inner, guarded, all
        /// May be the work of the person: projects, documents, keys, and what nobody could recognise. Never ticked by us, only by their own hand.
        case yours
        /// May go while the app stays. The others would sign the person out, or take from the app what it does not get back by itself.
        public var goesAlone: Bool { [.files, .logs].contains(self) }
    }

    public let bundleID: String, sort: Sort
    /// The program itself is not on this Mac any more.
    public let isGone: Bool
    let team: String?, ids: [String], packages: [String]
    var talks: Bool?, strangers: [String]?
    /// Places inside its own that another program was proved to own, one that stays.
    var guests: [String]?
    var parts: [Part]
    /// Folders in which a browser engine worked when the list was made. What tells it goes to the Trash too, and the last things of it would look like nobody's.
    var engines: [String]?
    /// Where the app was, for one whose inner name nobody wrote down.
    var was: String?
    /// The folder somebody asked about, when only what lies in it is meant. The rest keeps its own row.
    var place: String?
    public var count: Int { parts.count }
    var id: String { "/traces/\(bundleID)/\(sort.rawValue)" + (place ?? "") }

    func owner() -> OriginContents.Owner { var o = OriginContents.Owner(team: team, ids: Set(ids), packages: Set(packages)); o.talks = talks ?? false; o.strangers = Set(strangers ?? []); o.guests = Set(guests ?? []); return o }
    /// The last look: all of it still has to be something that comes back, or, in its own row, the memory of the program.
    /// `isAlone`: the app stays.
    func confirm(_ url: URL, of owner: OriginContents.Owner, in w: Workspace, isAlone: Bool = false) throws {
        let now = OriginContents.read(url.path, owner: owner, home: w.home.path, isPlace: false, engines: engines ?? []).pieces
        if isAlone, !now.allSatisfy(\.reason.goesAlone) { throw SafetyError.changedSinceScan(Self.onlyWithItsApp) }
        // Whoever ticked this row was told that it may be their work. What another program keeps there stays all the same.
        if sort == .yours { guard !now.isEmpty, !OriginContents.holdsGuest(url.path, owner) else { throw SafetyError.changedSinceScan("Boşqa ilovaga ham kerak bölişi mumkin") }; return }
        guard !now.isEmpty, now.allSatisfy({ $0.kind == .renewable || sort == .inner && $0.kind == .inner || sort == .guarded && !isGone && $0.reason == .signIn }) else { throw SafetyError.changedSinceScan("Içida qayta tiklab bölmaydigan fayllar bor") }
    }
    /// What has to go together or stay together: a database, and the files beside it with its newest entries.
    var sets: [[Part]] {
        var at: [String: Int] = [:], out: [[Part]] = []
        for p in parts {
            let base = ["-wal", "-shm", "-journal"].first(where: p.path.hasSuffix).map { String(p.path.dropLast($0.count)) } ?? p.path
            if let n = at[base] { out[n].append(p) } else { at[base] = out.count; out.append([p]) }
        }
        return out
    }
    static let onlyWithItsApp: Phrase = "Faqat ilova bilan birga öçiriladi"
    func with(_ parts: [Part], _ sort: Sort? = nil) -> Trace { Trace(bundleID: bundleID, sort: sort ?? self.sort, isGone: isGone, team: team, ids: ids, packages: packages, talks: talks, strangers: strangers, guests: guests, parts: parts, engines: engines, was: was, place: place) }
}

/// What stays when an app goes. It is never offered, but it is told: otherwise somebody finds out by chance that ten gigabytes were left.
public struct Staying: Sendable, Equatable, Codable {
    public enum Why: String, Sendable, Codable, CaseIterable {
        /// Projects, documents and keys of the person; somebody else may need the place; nothing proves that it comes back.
        /// `unticked`: it was offered, and nobody ticked it or macOS did not let it go.
        /// `yours`: that row, when nobody ticked it. Some of it may be nobody's work, so it is not called that.
        case work, shared, unknown, unticked, yours
        public var title: Phrase {
            switch self {
            case .work: "Loyiha, hujjat va kalitlar"
            case .shared: "Boşqa ilovaga ham kerak bölişi mumkin"
            case .unknown: "Vazifasi aniqlanmagan fayllar"
            case .unticked: "Köçirilmagan qoldiqlar"
            case .yours: "Sizniki bölişi mumkin bölgan fayllar"
            }
        }
    }
    public let why: Why, size: Int64
    /// The largest of these, to show in Finder.
    public let path: String
    /// All of these places, and how many files lie there. nil in what an older version wrote.
    public var places: [String]?, files: Int?
    public init(why: Why, size: Int64, path: String, places: [String]? = nil, files: Int? = nil) { self.why = why; self.size = size; self.path = path; self.places = places; self.files = files }
    /// Below this nobody misses the room, and the line of an app says nothing of it. Its rows and the page of the result tell of a single byte.
    public static let least: Int64 = 10_000_000
}

/// What happens to everything a program left when it goes: a part goes along, the rest stays and is counted.
public struct OriginLeaving: Sendable {
    public let id: String, name: String, isGone: Bool
    /// Comes back by itself, or is the program's own memory: that one has a row of its own.
    public private(set) var goes: [OriginContents.Piece] = []
    /// The person's own work, and what nobody can prove anything about.
    public private(set) var stays: [OriginContents.Piece] = []
    /// Of those, where somebody else may need the whole place.
    private var shared: Set<String> = []
    /// Of those, what lies in a place that is this program's alone: a row of its own, for the person to tick.
    public private(set) var mine: [OriginContents.Piece] = []
    /// Every place that was looked into, to see afterwards what is left there.
    public private(set) var roots: [String] = []
    private let trace: Trace

    /// What has to be looked into for one program. The judge names all of it at once, and then many can look at the same time.
    struct Errand: Sendable {
        var trace: Trace
        let name: String
        /// It is in a folder for apps. One that is neither here nor gone lies somewhere else, and what it left is no rubbish.
        let isHere: Bool
        /// `isIts` is false where somebody else may need it, or where the whole place is the person's.
        let places: [(path: String, isIts: Bool)]
        /// Of those that are not its: the databases and disks of the person in a folder that is otherwise proved to be this program's.
        var works: Set<String> = []
        /// Of those that are not its: what the judge says several programs use.
        var common: Set<String> = []
    }
    struct Look: Sendable { let path: String, isIts: Bool, pieces: [OriginContents.Piece], seen: OriginWitness? }

    static func errands(_ judge: OriginJudge, _ rulings: [OriginRuling]? = nil, for ids: Set<String>? = nil) -> [Errand] {
        let units = Set(judge.units.map(\.path)), here = Set(judge.facts.programs.map { $0.id.lowercased() })
        // Of one that is gone all is still known that was read while it was here.
        let programs = Dictionary((judge.facts.programs + (judge.facts.departed ?? []).map(\.program)).map { ($0.id.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        let rulings = rulings ?? judge.rulings()
        var errands = Dictionary(grouping: rulings.filter { $0.owner != nil && ids?.contains($0.owner!.id) != false }, by: { $0.owner!.id }).map { id, all in
            let p = programs[id], all = all.sorted { $0.path < $1.path }
            func up(_ r: OriginRuling) -> String { (r.path as NSString).deletingLastPathComponent }
            // Folders of which the program certainly has a part. A doubtful part of one is told too, or it would be missing from the sum.
            let its = Set(all.filter { [.app, .leftover, .person].contains($0.verdict) }.map(up)).intersection(units)
            var places: [(String, Bool)] = [], works: Set<String> = [], common: Set<String> = []
            for r in all where !places.contains(where: { r.path == $0.0 || r.path.hasPrefix($0.0 + "/") }) {
                guard [.app, .leftover, .person, .kept, .shared].contains(r.verdict) || r.verdict == .unknown && its.contains(up(r)) else { continue }
                places.append((r.path, [.app, .leftover].contains(r.verdict)))
                if r.verdict == .shared { common.insert(r.path) }
                if r.verdict == .person, judge.isInProgramsPlace(r.path) { works.insert(r.path) }
            }
            let strangers = judge.strangers(to: id)
            return Errand(trace: Trace(bundleID: id, sort: .all, isGone: all.contains { $0.verdict == .leftover }, team: p?.team, ids: (p?.ids ?? []).union([id]).sorted(), packages: (p?.packages ?? []).sorted(), talks: p?.kind == "public.app-category.social-networking", strangers: strangers.isEmpty ? nil : strangers, parts: [], was: all.compactMap { $0.owner!.was }.first),
                          name: p?.name ?? AppNames.spelled(id, all[0].owner!.name, in: places.map(\.0)), isHere: here.contains(id), places: places, works: works, common: common)
        }.sorted { $0.trace.bundleID < $1.trace.bundleID }
        var whose: [String: Int] = [:]
        for (n, e) in errands.enumerated() { for p in e.places where p.isIts { whose[p.path] = n } }
        // A part may be another program's where the whole is told to be of one.
        for r in judge.everything() where r.verdict == .app && r.owner != nil {
            var up = r.path[...]
            while let cut = up.lastIndex(of: "/"), cut > up.startIndex {
                up = up[..<cut]
                guard let n = whose[String(up)] else { continue }
                if errands[n].trace.bundleID != r.owner!.id { errands[n].trace.guests = (errands[n].trace.guests ?? []) + [r.path] }
                break
            }
        }
        return errands
    }
    /// In the order of the errands. Many hands take one place after another, whosever it is: a few of them hold more than all the others together.
    static func look(_ all: [Errand], _ names: OriginWitness.Names, home: String, guarded: [String] = [], hands: Int = 6, note: @escaping @Sendable (String) -> Void = { _ in }) async throws -> [[Look]] {
        let atWork = OriginWitness.AtWork.now(), owners = try await concurrentMap(all, priority: .userInitiated) { $0.trace.owner() }
        let jobs = all.indices.flatMap { n in all[n].places.map { (n, $0, all[n].works.contains($0.path)) } }
        let looks = try await concurrentMap(jobs, limit: hands, priority: .userInitiated) { n, p, isWork in
            note(p.path)
            return (n, guarded.contains(where: p.path.hasPrefix) ? Look(path: p.path, isIts: p.isIts, pieces: [], seen: nil) : look(p, isWork, owners[n], names, atWork, home))
        }
        var out = [[Look]](repeating: [], count: all.count)
        for (n, l) in looks { out[n].append(l) }
        return out
    }
    private static func look(_ p: (path: String, isIts: Bool), _ isWork: Bool, _ owner: OriginContents.Owner, _ names: OriginWitness.Names, _ atWork: [OriginWitness.AtWork], _ home: String) -> Look {
        Look(path: p.path, isIts: p.isIts, pieces: OriginContents.read(p.path, owner: owner, home: home).pieces, seen: p.isIts || isWork ? OriginWitness.read(p.path, names: names, atWork: atWork) : nil)
    }
    static func weigh(_ e: Errand, _ looks: [Look], _ judge: OriginJudge) -> OriginLeaving {
        var l = OriginLeaving(id: e.trace.bundleID, name: e.name, isGone: e.trace.isGone, trace: e.trace)
        l.roots = looks.map(\.path)
        let owner = e.trace.owner()
        for x in looks {
            let isWork = e.works.contains(x.path)
            // Where somebody else may need it not even a cache goes.
            let isFree = (x.isIts || isWork) && x.seen.map { (judge.objection(to: x.path, going: l.id, seen: $0, ofPerson: false)?.bits ?? 0) < OriginObjection.doubts } == true
            for p in x.pieces {
                if isFree, !isWork, p.kind == .renewable || p.kind == .inner { l.goes.append(p) } else {
                    let isGuest = p.reason == .guest || isFree && OriginContents.holdsGuest(p.path, owner)
                    if isFree, !isGuest { l.mine.append(p) }
                    if isGuest || p.kind != .work && (x.isIts && !isFree || e.common.contains(x.path)) { l.shared.insert(p.path) }
                    l.stays.append(OriginContents.Piece(path: p.path, kind: p.kind == .work ? .work : .unknown, reason: p.kind == .work ? p.reason : .none, bytes: p.bytes, files: p.files))
                }
            }
        }
        return l
    }
    private init(id: String, name: String, isGone: Bool, trace: Trace) { self.id = id; self.name = name; self.isGone = isGone; self.trace = trace }

    /// `rulings`: when many programs are asked about, those the judge has made already.
    public static func of(_ id: String, judge: OriginJudge, rulings: [OriginRuling]? = nil) -> OriginLeaving? {
        errands(judge, rulings, for: [id]).first.map { e in
            let names = judge.namesToLookFor(), atWork = OriginWitness.AtWork.now(), owner = e.trace.owner()
            return weigh(e, e.places.map { look($0, e.works.contains($0.path), owner, names, atWork, judge.facts.home) }, judge)
        }
    }

    /// What stays, a line for each reason, the largest first.
    public func staying() -> [Staying] {
        let offered = Set(yours?.places ?? [])
        return Dictionary(grouping: stays.filter { !offered.contains($0.path) }) { p -> Staying.Why in shared.contains(p.path) ? .shared : p.kind == .work ? .work : .unknown }.compactMap { why, all in
            guard let first = all.max(by: { ($0.bytes, $1.path) < ($1.bytes, $0.path) }) else { return nil }
            // Clones of one file are each as large as it, and hold its room only once.
            // Of what is small nobody asks that, and there are many of these.
            let sum = all.reduce(0) { $0 + $1.bytes }, size = sum < Staying.least ? sum : (try? TreeWalker.measure(together: all.map { URL(filePath: $0.path) }))?.reduce(0, +) ?? sum
            return Staying(why: why, size: size, path: first.path, places: all.map(\.path).sorted(), files: all.reduce(0) { $0 + $1.files })
        }.sorted { ($1.size, $0.why.rawValue) < ($0.size, $1.why.rawValue) }
    }

    /// What the person's own hand can move, as few rows: one for each purpose.
    public func items() -> [CleanItem] {
        (Trace.Sort.allCases.compactMap { sort in item(goes.filter { $0.reason.sort == sort }, sort, sort.title.text) } + [guarded()].compactMap { $0 }).sorted { $0.size > $1.size }
    }
    /// What lies in folders only an administrator may change: launchers that start with the Mac, helpers, updaters. macOS asks for the password when they go.
    /// Its memory in such a place stays: nobody would look for that in this row. The sign-ins of an app that goes now go with it.
    public func guarded() -> CleanItem? { item(goes.filter { $0.kind == .renewable || !isGone && $0.reason == .signIn }, .guarded, Trace.Sort.guarded.title.text) }
    /// All of it as one row, for a program that is not here any more.
    public var whole: CleanItem? { item(goes.filter { $0.reason.sort != .inner }, .all, name) }
    /// The memory of one that is not here any more, and its sign-ins. Somebody may want to put the program in again and find it: so it is never ticked with the rest.
    public var memory: CleanItem? { item(goes.filter { $0.reason.sort == .inner }, .inner, Trace.Sort.inner.title.text) }
    /// What may be the person's work, in a place that nobody else needs. Until 0.31.0 it was only told, and whoever wanted it gone had to find it in Finder.
    public var yours: CleanItem? { item(mine, .yours, Trace.Sort.yours.title.text) }
    private func item(_ pieces: [OriginContents.Piece], _ sort: Trace.Sort, _ title: String) -> CleanItem? {
        let parts = pieces.filter { Self.isLocked($0.path) == (sort == .guarded) }.sorted { ($1.bytes, $0.path) < ($0.bytes, $1.path) }.map { Trace.Part(path: $0.path, size: $0.bytes) }
        guard let first = parts.first else { return nil }
        var listed = trace.with(parts, sort); listed.engines = OriginContents.engines(above: parts.map(\.path))
        return CleanItem(url: URL(filePath: first.path), kind: .trace(listed), name: title, group: .plain(name), note: "\(parts.count) ta joyda", size: parts.reduce(0) { $0 + $1.size },
                         verdict: .review)
    }
    /// Only an administrator could take it from its folder.
    static func isLocked(_ path: String) -> Bool {
        let folder = (path as NSString).deletingLastPathComponent
        var up = stat(), own = stat()
        guard lstat(path, &own) == 0, stat(folder, &up) == 0 else { return false }
        if access(folder, W_OK) != 0 || own.st_mode & S_IFMT == S_IFDIR && access(path, W_OK) != 0 { return true }
        return up.st_mode & S_ISVTX != 0 && own.st_uid != getuid() && up.st_uid != getuid()
    }
}

extension CleanItem {
    /// Of what a program left, only what lies in these folders, as a row of its own.
    func lying(in places: [String]) -> CleanItem? {
        guard case .trace(var t) = kind else { return nil }
        let parts = t.parts.filter { p in places.contains { p.path.isAt($0) || $0.isAt(p.path) } }
        guard !parts.isEmpty else { return nil }
        if parts.count < t.count { t.place = places.joined(separator: ":") }
        return with(parts, of: t)
    }
    /// A browser's clones of itself are among it. By their own size each would weigh as much as the browser.
    var holdsClones: Bool { places.contains { OriginPlaces.isOwnClone(($0 as NSString).lastPathComponent) || $0.contains(".code_sign_clone/") } }
    /// The folder goes with it as a whole.
    func takes(_ path: String) -> Bool { places.contains { path.isAt($0) } }
}
extension String {
    /// This place itself or something in it.
    func isAt(_ folder: String) -> Bool { self == folder || hasPrefix(folder + "/") }
}

extension OriginContents.Reason {
    var sort: Trace.Sort {
        switch self {
        case .settings, .launcher: .settings
        case .log: .logs
        case .ownCode, .ownPackage, .gallery: .code
        case .cache, .temporary: .files
        case .signIn, .profile, .innerBase, .innerState, .delivered: .inner
        default: .state
        }
    }
}
extension Trace.Sort {
    var title: Phrase {
        switch self {
        case .settings: "Ilova sozlamalari"
        case .logs: "Iş yozuvlari"
        case .code: "Ilovaning öz qismlari"
        case .state: "Holat yozuvlari"
        case .inner: "Içki maʼlumoti: kiriş, yozişmalar, tarix"
        case .guarded: "Himoyalangan qismlari"
        case .yours: "Sizniki bölişi mumkin bölgan fayllar"
        case .files, .all: "Vaqtinça fayllar"
        }
    }
}
