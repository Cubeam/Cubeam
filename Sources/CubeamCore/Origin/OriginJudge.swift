import Foundation

/// What was decided about one file or folder.
public struct OriginRuling: Sendable {
    public enum Verdict: String, Codable, Sendable {
        /// Goes with an app that is here, or was left by one that is gone.
        case app, leftover
        /// Several have a claim, so it stays whoever goes. `mixed`: its parts have owners of their own.
        case shared, mixed
        /// Its owner may be here in another shape; it is a terminal program's; macOS made it; it is the person's own work; nobody is known.
        case kept, tool, macOS, person, unknown
    }
    public let path: String, verdict: Verdict
    /// The best claimant, also when the claim was not good enough.
    public let owner: OriginOwner?
    /// In bits: ten more make a claim a thousand times likelier.
    public let score: Double
    public let traces: [OriginTrace]
}

public struct OriginOwner: Sendable, Hashable {
    public let id: String, name: String, path: String?
    /// Where the app was, when its own files say so.
    public var was: String?
}

/// One trace that speaks for an owner. Traces of one kind do not add up, those of different kinds do.
public struct OriginTrace: Sendable {
    public enum Kind: Int, Sendable, CaseIterable { case proof, inside, trace, name, code, open, time, maker, up }
    public enum Reason: String, Sendable {
        case runsFrom, innerName, partName, siblingName, helperName, longerName, crashReport, container, declared, launches, lastRunBy, onlyServes, samePackage, signedPart
        case namedInside, partsAgree, teamInside, saysAddress
        case mark, agent, markAgainst
        case sameName, nameAndVersion, likeName, makerName
        case speaksPlace, listed, speaksName, openNow, workedTogether, sameMaker, inItsFolder, cameAlong
    }
    public let kind: Kind, bits: Double, reason: Reason, times: Int
}

/// Decides whose a file is, from the facts alone: the same facts always give the same answer, on any Mac.
/// Every trace is weighed by how much likelier it is when the file is that program's than when it is not (Fellegi and Sunter),
/// and what the marks and hours mean is learned on each Mac from the files whose owner is certain.
public final class OriginJudge {
    /// Bits a trace is worth.
    enum Weight {
        static let own = 22.0, helper = 18.0, part = 14.0, sibling = 4.0, borrowed = 4.0, group = 18.0, launch = 16.0, master = 16.0, package = 16.0, declared = 16.0, signer = 14.0
        static let team = 6.0, said = 9.0, spoken = 9.0, word = 5.0, name = 12.0, called = 8.0, nameLike = 3.0, maker = 4.0, open = 10.0, trace = 9.0, time = 10.0, inherit = 14.0
    }
    typealias Kind = OriginTrace.Kind
    typealias Reason = OriginTrace.Reason
    typealias Verdict = OriginRuling.Verdict

    /// How sure it is that a program is here.
    enum Standing: String { case app, elsewhere, ghost, part, unsure, alive, fresh, weak, ghostpart }

    final class Owner: Hashable {
        let id: String, name: String, path: String?, maker: String
        var team: String?
        var standing: Standing, own: Set<String>, borrowed: Set<String>, groups: Set<String>, declared: Set<String>, names: Set<String>, spoken: Set<String>, words: Set<String>, runs: Set<String>
        let packages: Set<String>
        // Of a program known only by its traces.
        var units: [Node] = [], said: Set<String> = [], into: Owner?, scores: [(bits: Double, who: Owner, isHard: Bool)] = [], places: Set<String> = [], isWhole = false, wasApp = false, last: Double?, was: String?, ran: Double?
        /// Folders everybody knows it by.
        var listed: [String] = []
        /// It is one of those apps itself and no helper of theirs.
        var isOneOfThem = true

        init(_ id: String, _ name: String, _ standing: Standing, path: String? = nil, from d: OriginFacts.Program? = nil, ids more: [String] = []) {
            self.id = id; self.name = name; self.standing = standing; self.path = path ?? d?.path; team = d?.team
            let m = InnerName.maker(id); maker = m
            func short(_ i: String) -> String {
                let u = Array(i.utf8.prefix(11))
                return u.count == 11 && u[10] == 46 && u[..<10].allSatisfy { InnerName.isDigit($0) || $0 >= 97 && $0 <= 122 } ? String(i.dropFirst(11)) : i
            }
            var ids = (d?.ids ?? []).union(more).union([id])
            for i in ids { let s = short(i); if s != i, s.contains(".") { ids.insert(s) } }
            own = ids.filter { InnerName.maker($0) == m || short($0).hasPrefix(m + ".") }
            borrowed = ids.subtracting(own)
            groups = Set((d?.groups ?? []).map { $0.lowercased() }); declared = d?.declared ?? []
            names = Set(((d?.names).map(Array.init) ?? []).map(InnerName.plain) + [InnerName.plain(name)]).subtracting([""])
            spoken = d?.spoken ?? []; words = d?.words ?? []; runs = Set((d?.runs ?? []).map { $0.lowercased() }); packages = d?.packages ?? []
        }
        static func == (a: Owner, b: Owner) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
        var isHere: Bool { standing == .app || standing == .elsewhere }
        /// It was seen here, and everything about it is known as if it still were.
        var isRemembered = false
        /// The one that answers for it.
        var end: Owner { into ?? self }
        /// The name to show: the way other files spelled it, when they did.
        var shown: String { said.min { ($0.count, $0) < ($1.count, $1) } ?? name }
    }

    final class Node {
        let unit: OriginFacts.Unit, depth: Int, name: String, place: String, core: String, isTemporary: Bool, born: Double?, changed: Double?
        unowned let up: Node?
        var parts: [Node] = [], ghost: Owner?, taught: Owner?, proofs: [(who: Owner, bits: Double, why: Reason)]?, sittings: [[Int]]?, claims: [Claim]?, ruling: (verdict: Verdict, claims: [Claim])?, held: Owner?, keepers: [Owner]?
        init(_ u: OriginFacts.Unit, up: Node?, home: String, isKnown: (String) -> Bool) {
            unit = u; self.up = up; depth = (up?.depth ?? -1) + 1; name = u.name; core = InnerName.core(name, isKnown: isKnown)
            place = u.path.hasPrefix(home + "/") ? String(u.path.dropFirst(home.count + 1)) : u.path
            isTemporary = u.path.contains("/var/folders/"); born = u.born?.timeIntervalSince1970; changed = u.changed?.timeIntervalSince1970
        }
        var path: String { unit.path }
        var folder: String { (unit.path as NSString).deletingLastPathComponent }
        var folderName: String { (folder as NSString).lastPathComponent }
        /// macOS makes these by itself for every app, and for a program of the terminal hardly ever.
        var isMadeForApps: Bool { isTemporary && folder.hasSuffix("/C") || ["HTTPStorages", "WebKit", "Containers", "Application Scripts", "Saved Application State", "Preferences", "Cookies"].contains(folderName) }
        var isPlist: Bool { name.hasSuffix(".plist") || name.hasSuffix(".savedState") }
        /// Left in the folder of a browser, so that it can find the program. The program itself wrote it, and it is about nothing else.
        var isNote: Bool { folderName == "NativeMessagingHosts" && name.hasSuffix(".json") }
        /// Programs that brought it, except for macOS itself.
        var agents: [String] { unit.agents.keys.filter { !$0.lowercased().hasPrefix("com.apple") } }
    }

    /// All that speaks for one owner of one thing.
    struct Claim {
        let who: Owner
        var said: [Kind: (bits: Double, why: Reason, times: Int)] = [:]
        var score = 0.0
        /// Something says whose it is: a name, an address, a signature. Marks and hours alone only make it likely.
        var isTold = false
        subscript(_ k: Kind) -> Double { said[k]?.bits ?? 0 }
        var isNamed: Bool { said[.proof].map { $0.bits >= Weight.part } ?? false || said[.up] != nil }
        var isCertain: Bool { said[.proof].map { $0.bits >= Weight.package } ?? false }
    }

    let facts: OriginFacts, now: Double, atlas: Atlas
    /// An update takes the old app away before the new one is in its place.
    static let moment = 600.0
    var apps: [Owner] = [], ghosts: [Owner] = [], units: [Node] = []
    private var byOwn: [String: [Owner]] = [:], byBorrowed: [String: [Owner]] = [:], byMaker: [String: [Owner]] = [:], byTeam: [String: Set<String>] = [:], byName: [String: [Owner]] = [:]
    private var wordCount: [String: Int] = [:], placeCount: [String: Int] = [:], homes: [String] = [], commons: Set<String> = [], ofSystem: Set<String> = [], systemMakers: Set<String> = [], ghostNamed: [String: Owner] = [:]
    // Learned from what is certain.
    private var marks: [String: [Owner: Int]] = [:], agents: [String: [Owner: Int]] = [:], births: [(at: Double, who: Owner, of: Node)] = [], minutes: [Int: [(who: Owner, of: Node)]] = [:]
    private var leaves: [Owner: Double] = [:], meetings: [Owner: Int] = [:], meetsOwn = 0.5, sittingCount = 0, count = 2.0

    public init(_ facts: OriginFacts, atlas: Atlas = .known) {
        self.facts = facts; self.atlas = atlas; now = facts.at.timeIntervalSince1970
        gather(); index(); join(); index(); findCommons(); findGhosts(); learn(); resolve(); learn()
    }

    // MARK: Who and what there is

    private func gather() {
        var byID: [String: Owner] = [:]
        for d in facts.programs {
            let o = Owner(d.id, d.name, .app, from: d)
            // A second copy of an app that is here already.
            if let a = byID[d.id] { a.own.formUnion(o.own); a.words.formUnion(o.words); a.spoken.formUnion(o.spoken); a.declared.formUnion(o.declared); a.names.formUnion(o.names) } else { byID[d.id] = o; apps.append(o) }
        }
        // Apps macOS knows of in other places; the parts of one bundle belong together.
        var outer: [String: [String]] = [:], order: [String] = []
        let departed = facts.departed ?? [], remembered = Set(departed.flatMap { $0.program.ids.union([$0.program.id]) }.map { $0.lowercased() })
        // A copy of itself that a program keeps among its own things goes with them: it does not make the program be here.
        func isOwnCopy(_ id: String, _ path: String) -> Bool {
            guard path.hasPrefix(facts.home + "/Library/") else { return false }
            let place = path.dropFirst(facts.home.count + 1).lowercased()
            return remembered.contains(id) || atlas.entry(for: [id])?.places.contains { place.hasPrefix($0 + "/") } == true
        }
        for (id, path) in facts.elsewhere.sorted(by: { ($0.value.count, $0.value, $0.key) < ($1.value.count, $1.value, $1.key) }) where !id.hasPrefix("com.apple.") && !isOwnCopy(id, path) {
            let top = path.range(of: ".app/").map { String(path[..<$0.lowerBound]) + ".app" } ?? path
            if outer[top] == nil { order.append(top) }
            outer[top, default: []].append(id)
        }
        for top in order {
            let ids = outer[top]!, id = ids.min { ($0.count, $0) < ($1.count, $1) }!
            apps.append(Owner(id, String((top as NSString).lastPathComponent.dropLast(4)), .elsewhere, path: top, ids: ids))
        }
        let known = Set(apps.flatMap(\.own))
        for d in departed where byID[d.program.id] == nil && !known.contains(d.program.id) && !facts.moved.contains(d.program.path ?? "") {
            // While an app is being replaced by its new version it is nowhere for a moment.
            let o = Owner(d.program.id, d.program.name, now - d.since.timeIntervalSince1970 < Self.moment ? .fresh : .ghost, from: d.program)
            o.isWhole = true; o.wasApp = true; o.was = d.program.path; o.said = [d.program.name]; o.isRemembered = true
            byID[o.id] = o; apps.append(o)
        }
        for o in apps {
            guard let e = atlas.entry(for: [o.id]) else { continue }
            o.listed = e.places
            // Two of three have to hold: the list knows its inner name, it is called as they are, it lies where a person puts apps. The Chrome that test tools bring along, the updater of Chrome and the shortcuts Drive makes have one each.
            let isPutThere = o.standing != .elsewhere || o.path.map { !$0.contains("/Library/") && !$0.contains("/.") } == true
            o.isOneOfThem = [e.ids.contains(o.id), Self.isCalled([InnerName.plain(o.name)], as: e), isPutThere].count { $0 } > 1
        }
        ofSystem = Set(facts.ofSystem.map { $0.lowercased() })
        systemMakers = Set(ofSystem.filter { $0.utf8.count(where: { $0 == 46 }) > 1 && !$0.hasPrefix("com.apple") }.map(InnerName.maker))
        homes = (Array(facts.tools.values) + facts.lostTools.values).filter { $0.hasPrefix("/") }
        let ids = Set(apps.flatMap { $0.own.union($0.borrowed) })
        func add(_ u: OriginFacts.Unit, _ up: Node?) -> Node { let n = Node(u, up: up, home: facts.home) { ids.contains($0) || atlas.isID($0) }; units.append(n); n.parts = u.parts.map { add($0, n) }; return n }
        for u in facts.units { _ = add(u, nil) }
    }

    private func index() {
        byOwn = [:]; byBorrowed = [:]; byMaker = [:]; byTeam = [:]; byName = [:]; wordCount = [:]; placeCount = [:]
        for p in apps {
            for i in p.own { byOwn[i, default: []].append(p) }
            for i in p.borrowed { byBorrowed[i, default: []].append(p) }
            for n in p.names { byName[n, default: []].append(p) }
            byMaker[p.maker, default: []].append(p)
            if let t = p.team { byTeam[t, default: []].insert(p.id) }
            for w in p.words { wordCount[w, default: 0] += 1 }
            for s in p.spoken { placeCount[s, default: 0] += 1 }
        }
    }

    /// An app outside the folders for apps is a part of one that is there when that one made the folder it lies in.
    private func join() {
        for e in apps where e.standing == .elsewhere && !InnerName.hosts.contains(InnerName.maker(e.id)) {
            for p in apps where p.standing == .app && p.maker == e.maker {
                let rest = e.id.hasPrefix(p.id + ".") ? e.id.dropFirst(p.id.count + 1).split(separator: ".").first : nil
                let isPart = rest.map { !InnerName.editions.contains(String($0)) } ?? false || p.path.map { e.path!.hasPrefix($0 + "/") } ?? false
                guard isPart || units.contains(where: { u in
                    u.unit.isFolder && u.depth < 3 && e.path!.hasPrefix(u.path + "/") && (p.spoken.contains(u.place) || p.declared.contains(u.place) || isNamed(u, after: p) || u.unit.signers.contains((p.team ?? "") + "/" + p.id))
                }) else { continue }
                p.own.formUnion(e.own); p.borrowed.formUnion(e.borrowed); p.names.formUnion(e.names)
                apps.removeAll { $0 === e }; break
            }
        }
    }

    /// "Google/Chrome" is Chrome's. "somebody/firefox" is what somebody else keeps of Firefox.
    private func isNamed(_ u: Node, after p: Owner) -> Bool {
        guard p.names.contains(InnerName.plain(u.name)) else { return false }
        let own = p.names.union(p.id.split(separator: ".").map { InnerName.plain(String($0)) })
        // "Logitech.localized" is Logi's.
        let maker = p.maker.split(separator: ".").last.map(String.init) ?? "", m = InnerName.hosts.contains(p.maker) || maker.count < 4 ? nil : maker
        var up = u.up
        while let x = up { let n = InnerName.plain(x.name); if !own.contains(n), m.map(n.hasPrefix) != true { return false }; up = x.up }
        return true
    }

    private func isApple(_ u: Node) -> Bool {
        let n = u.name.lowercased(), c = u.core
        if InnerName.isOfEngine(n) { return false }
        return c.hasPrefix("com.apple.") || c.hasPrefix("is.workflow.") || c.hasPrefix("systemgroup.com.apple") || c == "com.apple" || n.contains(".com.apple.") || n.hasPrefix("com.apple.") || n.hasPrefix("apple")
    }

    /// A crash report is named after the process it is about.
    private func report(_ u: Node) -> String? {
        guard ["DiagnosticReports", "CrashReporter"].contains(u.up?.name ?? u.folderName) else { return nil }
        let form = /(.+?)[_\-](?:[0-9A-F]{8}-[0-9A-F\-]{27}\.plist|\d{4}-\d{2}-\d{2}[-_].*\.(?:ips|diag|crash|spin|hang)(?:\.synced)?|\d{4}-\d{2}-\d{2}-\d{6}.*)/
        return u.name.wholeMatch(of: form).map { String($0.1).lowercased() }
    }

    /// Who is meant by an inner name.
    private func named(_ c: String) -> [(who: Owner, bits: Double, why: Reason)] {
        if let ps = byOwn[c] { return ps.map { ($0, Weight.own, .innerName) } }
        if let ps = byBorrowed[c] { return ps.map { ($0, max(1, Weight.borrowed - log2(Double(ps.count))), .partName) } }
        let parts = c.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count > 2 else { return [] }
        for n in stride(from: parts.count - 1, to: 1, by: -1) {
            let k = parts[..<n].joined(separator: ".")
            if let ps = byOwn[k], n > 2 || ps.contains(where: { $0.id == k }) {
                let rest = parts[n...].joined(separator: "."), first = String(parts[n]), isHelper = InnerName.isHelper(rest)
                // "com.maker.app.beta" is another app, not a part of this one.
                if InnerName.editions.contains(first), !InnerName.isHelper(first) { return ps.map { ($0, Weight.sibling, .siblingName) } }
                return ps.map { ($0, isHelper ? Weight.helper : Weight.part, isHelper ? .helperName : .longerName) }
            }
            if let ps = byBorrowed[k] { return ps.map { ($0, 1, .partName) } }
        }
        return []
    }

    // MARK: Programs that are only known by what they left

    private func findGhosts() {
        var seen: [String: Set<String>] = [:]
        for u in units where u.depth == 0 && u.isMadeForApps { seen[u.core, default: []].insert(u.folder) }
        let flat = seen
        for c in flat.keys {
            // Every longer name also speaks for the shorter one.
            var p = c.split(separator: ".", omittingEmptySubsequences: false)
            while p.count > 1 { p.removeLast(); let k = p.joined(separator: "."); if flat[k] != nil { seen[k]!.formUnion(flat[c]!) } }
        }
        var byID: [String: Owner] = [:]
        for u in units where u.depth == 0 && !isApple(u) {
            let c = u.core, first = String(c.prefix { $0 != "." }), isAlways = u.isMadeForApps, isInner = InnerName.isInner(c)
            if isAlways && InnerName.isLoose(c) && seen[c]!.count >= 2 || isAlways && isInner && InnerName.tops.contains(first) {} else if !isInner || InnerName.isFile(c) || !InnerName.tops.contains(first) { continue }
            if ofSystem.contains(c) || systemMakers.contains(InnerName.maker(c)) || byBorrowed[c] != nil { continue }
            if let w = named(c).first, w.bits >= Weight.part { continue }
            var p = c.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            while p.count > 3, InnerName.isHelper(p.last!) { p.removeLast() }
            let two = p.prefix(2).joined(separator: "."), isHost = InnerName.hosts.contains(two)
            var k = p.prefix(isHost ? 4 : 3).joined(separator: ".")
            if p.count > 2, seen[two] != nil, !InnerName.tops.contains(p[0]) { k = two }
            let g = byID[k] ?? {
                let end = p.last!, g = Owner(k, !["app", "desktop", "mac", "client", "browser", "macos", "electron"].contains(end) && end.count > 2 ? end : p[1], .ghost)
                // The maker's name is no name of a product while other programs of that maker are here.
                g.names = Set(p.indices.filter { i in i > 0 && p[i].count > 2 && !InnerName.common.contains(p[i]) && !(i == 1 && (isHost || p.count > 2 && byMaker[two] != nil)) }.map { InnerName.plain(p[$0]) })
                byID[k] = g; ghosts.append(g); return g
            }()
            u.ghost = g; g.units.append(u)
        }
        for g in ghosts { for u in g.units { ghostNamed[u.core] = g } }
        // What the gone programs were called, by those who wrote it down.
        let living = Set(apps.flatMap(\.names))
        func title(_ path: String) -> String { String((path as NSString).lastPathComponent.dropLast(4)) }
        var gone: Set<String> = []
        for u in units where u.depth == 0 { gone.formUnion(u.unit.gone.filter { !$0.contains("%") && !ofSystem.contains(title($0).lowercased()) }) }
        for x in facts.lostTools.values { if let m = x.prefixMatch(of: /(\/Applications\/.+?\.app)\//) { gone.insert(String(m.1)) } }
        for g in ghosts {
            var who: [String: Int] = [:]
            for u in g.units { for a in u.agents where !living.contains(InnerName.plain(a)) && !InnerName.common.contains(InnerName.plain(a)) { who[a, default: 0] += 1 } }
            let all = who.values.reduce(0, +)
            for (a, n) in who where n >= 2 && Double(n) >= 0.5 * Double(all) { g.names.insert(InnerName.plain(a)); g.said.insert(a) }
            for u in g.units { for x in u.unit.gone where gone.contains(x) && !living.contains(InnerName.plain(title(x))) { g.names.insert(InnerName.plain(title(x))); g.said.insert(title(x)) } }
            for x in gone where g.names.contains(InnerName.plain(title(x))) { g.said.insert(title(x)) }
        }
        // A folder that ran from inside of one app of its own name, by its own logs and compiled code, and that app is gone.
        for u in units where u.depth < 2 && u.ghost == nil && !isApple(u) {
            guard u.unit.runsFrom.count == 1, let (x, hours) = u.unit.runsFrom.first, hours.count >= 2 else { continue }
            let t = title(x), n = InnerName.plain(t)
            guard n.count > 2, n == InnerName.plain(u.name), !living.contains(n), !InnerName.common.contains(n), !ofSystem.contains(t.lowercased()), !facts.moved.contains(x), !apps.contains(where: { $0.path == x }) else { continue }
            let known = ghosts.filter { $0.names.contains(n) }.min { $0.id < $1.id }, g = known ?? Owner(t.lowercased(), t, .ghost)
            if known == nil { ghosts.append(g) }
            // What is known of one by its inner name is weighed without this.
            if known == nil || !g.units.contains(where: { InnerName.isInner($0.core) }) { g.units.append(u) }
            g.was = x; g.ran = max(g.ran ?? 0, hours.max()!.timeIntervalSince1970); g.names.insert(n); g.said.insert(t); u.ghost = g
        }
        for g in ghosts {
            guard let e = atlas.entry(for: g.own.union(g.units.map(\.core))) else { continue }
            // Known by traces alone, it lies nowhere. Beside the app of the same line it has to be called so, as Firefox Nightly is: the settings of the emulator keep nothing for Android Studio.
            let last = InnerName.plain(g.id.split(separator: ".").last.map(String.init) ?? "")
            g.isOneOfThem = g.wasApp || Self.isCalled(g.names, as: e) || last.count > 3 && e.names.contains { InnerName.plain($0).contains(last) } || !apps.contains { $0.isOneOfThem && atlas.entry(for: [$0.id])?.ids == e.ids }
            g.listed = e.places; g.team = g.team ?? e.team; g.names.formUnion(e.names.map(InnerName.plain).filter { !living.contains($0) })
        }
    }

    private static func isCalled(_ names: Set<String>, as e: Atlas.Entry) -> Bool { e.names.contains { let k = InnerName.plain($0); return !k.isEmpty && names.contains { $0.hasPrefix(k) } } }

    // MARK: What is certain

    /// The one program that certainly made it, by its own inner name or by what macOS keeps in writing.
    private func sure(_ u: Node) -> Owner? {
        if let g = u.ghost { return g.into ?? (g.standing == .ghost ? g : nil) }
        let s = Set(proofs(u).filter { $0.bits >= Weight.package }.map(\.who))
        return s.count == 1 ? s.first : nil
    }

    private func proofs(_ u: Node) -> [(who: Owner, bits: Double, why: Reason)] {
        if let known = u.proofs { return known }
        var out: [(who: Owner, bits: Double, why: Reason)] = [], at: [Owner: Int] = [:]
        func add(_ p: Owner, _ b: Double, _ why: Reason) {
            if let i = at[p] { if out[i].bits < b { out[i] = (p, b, why) } } else { at[p] = out.count; out.append((p, b, why)) }
        }
        if !isApple(u), InnerName.isInner(u.core) || byOwn[u.core] != nil && u.core.utf8.count(where: { $0 == 46 }) == 1 { for x in named(u.core) { add(x.who, x.bits, x.why) } }
        let n = u.name.lowercased(), g = n.hasPrefix("group.") ? String(n.dropFirst(6)) : n, x = u.unit
        if let r = report(u) {
            let ps = apps.filter { $0.runs.contains(r) || r == $0.name.lowercased() }
            for p in ps { add(p, Weight.part - log2(Double(ps.count)), .crashReport) }
        }
        let masters = Set(x.masters.map { $0.lowercased() })
        for p in apps {
            if p.groups.contains(n) || p.groups.contains(g) { add(p, Weight.group, .container) }
            if p.declared.contains(u.place) { add(p, Weight.declared, .declared) }
            if x.leadsTo.contains(where: { leads($0, to: p) }) { add(p, Weight.launch, .launches) }
            if !masters.isDisjoint(with: p.own) { add(p, Weight.master, .onlyServes) }
            // Every receipt that brought it has to be the app's own, or others came with it.
            if !x.packages.isEmpty, x.packages.isSubset(of: p.packages) { add(p, Weight.package, .samePackage) }
            if let t = p.team {
                let signed = Set(x.signers.filter { $0.hasPrefix(t + "/") }.map { $0.dropFirst(t.count + 1).lowercased() }).intersection(p.own)
                // A signed program of the same maker that is not the app itself may live on its own.
                if signed.contains(where: { $0 == p.id || $0.hasPrefix(p.id + ".") }) || !signed.isEmpty && byTeam[t]!.count < 2 { add(p, Weight.signer, .signedPart) }
            }
        }
        u.proofs = out; return out
    }
    private func leads(_ l: String, to p: Owner) -> Bool { l.hasPrefix("id:") && p.own.contains(l.dropFirst(3).lowercased()) || p.path.map { l.hasPrefix($0 + "/") } ?? false }

    // MARK: Learning what marks and hours mean on this Mac

    private func learn() {
        marks = [:]; agents = [:]; births = []
        for u in units where u.depth == 0 && !isApple(u) {
            guard let p = sure(u) else { continue }
            let all = Double(u.unit.marks.values.reduce(0, +))
            for (m, c) in u.unit.marks where Double(c) >= 0.2 * all { marks[m, default: [:]][p, default: 0] += 1 }
            for a in u.agents { agents[a, default: [:]][p, default: 0] += 1 }
            u.taught = p
            if let b = u.born { births.append((b, p, u)) }
        }
        births.sort { $0.at < $1.at }
        learnHours()
        var seen: [Owner: (with: Double, of: Double)] = [:]
        for u in units where u.depth == 0 && u.taught != nil && u.unit.looked > 0 && !u.isPlist && !u.isTemporary && !["Containers", "Application Scripts"].contains(u.folderName) {
            var x = seen[u.taught!] ?? (0, 0); x.of += 1; if !u.unit.marks.isEmpty || !u.agents.isEmpty { x.with += 1 }; seen[u.taught!] = x
        }
        leaves = seen.mapValues { ($0.with + 0.5) / ($0.of + 1) }
        count = Double(apps.count + ghosts.count { $0.standing == .ghost && $0.into == nil } + 2)
    }

    /// When something in it came to be or changed, as separate sittings.
    private func sittings(_ u: Node) -> [[Int]] {
        if let known = u.sittings { return known }
        var out: [[Int]] = []
        for x in u.unit.births.union(u.unit.changes).sorted() { if let last = out.last?.last, x - last <= 20 { out[out.count - 1].append(x) } else { out.append([x]) } }
        u.sittings = Array(out.prefix(40)); return u.sittings!
    }

    /// Who was at work in which minute, and how often two things of one owner meet by being its, or by chance.
    private func learnHours() {
        minutes = [:]; meetings = [:]; sittingCount = 0
        let ts = units.filter { $0.depth == 0 && $0.taught != nil && !isApple($0) }
        for u in ts { for x in u.unit.births.union(u.unit.changes) { minutes[x, default: []].append((u.taught!, u)) } }
        var hits = 0
        for u in ts { for s in sittings(u) {
            let ps = active(s, but: u); sittingCount += 1
            if ps.contains(u.taught!) { hits += 1 }
            for q in ps where q !== u.taught! { meetings[q, default: 0] += 1 }
        } }
        meetsOwn = Double(hits + 1) / Double(sittingCount + 2)
    }
    private func active(_ sitting: [Int], but me: Node) -> Set<Owner> {
        var out: Set<Owner> = []
        for x in sitting { for d in -1...1 { for m in minutes[x + d] ?? [] where m.of !== me { out.insert(m.who) } } }
        return out
    }

    /// Worked together, stopped together.
    private func rhythm(_ u: Node) -> [(who: Owner, bits: Double, times: Int)] {
        var got: [Owner: [Double]] = [:], n = 0
        func chance(_ p: Owner) -> Double { (Double(meetings[p] ?? 0) + 0.5) / Double(sittingCount + 1) }
        for s in sittings(u) {
            let ps = active(s, but: u)
            guard !ps.isEmpty else { continue }
            n += 1
            // A minute in which half the Mac was at work tells nothing.
            if ps.count <= 5 { for p in ps { got[p, default: []].append(min(log2(meetsOwn / chance(p)), log2(count / Double(ps.count)))) } }
        }
        return got.compactMap { p, all in
            let w = all.filter { $0 > 0 }.sorted(by: >)
            var b = 0.0, fade = 1.0
            for x in w { b += x * fade; fade *= 0.6 }
            b += Double(n - all.count) * log2((1 - meetsOwn) / (1 - chance(p))) * 0.5
            return b > 0 ? (p, min(Weight.time, b), w.count) : nil
        }
    }

    /// How much of what carries this mark is p's, without counting the thing in question itself.
    private func share(_ t: [Owner: Int]?, _ p: Owner, _ u: Node? = nil) -> Double {
        guard let t else { return 0 }
        let own = u != nil && u!.taught === p ? 1 : 0, any = u?.taught.map { t[$0] != nil } ?? false ? 1 : 0
        return (Double(max(0, (t[p] ?? 0) - own)) + 0.5 / count) / (Double(max(0, t.values.reduce(0, +) - any)) + 0.5)
    }
    /// Marks that hardly anybody leaves but programs which stay. What carries one of them in the folder of `id` was put there by another.
    func strangers(to id: String) -> [String] {
        let own = apps.first { $0.id == id }
        return marks.filter { _, t in
            let all = t.values.reduce(0, +)
            guard all >= 3, !t.keys.contains(where: { $0.end.id == id || own != nil && ($0.end.maker == own!.maker || $0.end.team != nil && $0.end.team == own!.team) }), let best = t.max(by: { ($0.value, $1.key.id) < ($1.value, $0.key.id) }) else { return false }
            return best.key.end.isHere && Double(best.value) >= 0.95 * Double(all)
        }.keys.sorted()
    }
    private func near(_ b: Double, but me: Node) -> Set<Owner> {
        var low = 0, high = births.count
        while low < high { let mid = (low + high) / 2; if births[mid].at < b - 15 { low = mid + 1 } else { high = mid } }
        var out: Set<Owner> = []
        while low < births.count, births[low].at <= b + 15 { if births[low].of !== me { out.insert(births[low].who) }; low += 1 }
        return out
    }

    // MARK: Weighing

    private func claims(_ u: Node) -> [Claim] {
        if let known = u.claims { return known }
        var all: [Claim] = [], at: [Owner: Int] = [:]
        func place(_ p: Owner) -> Int { if let i = at[p] { return i }; at[p] = all.count; all.append(Claim(who: p)); return all.count - 1 }
        func add(_ p: Owner, _ k: Kind, _ b: Double, _ why: Reason, _ times: Int = 1) {
            let i = place(p.end)
            switch why {
            // Several programs of a maker sign for one container. Whose name it bears, that one's it is.
            case .container: if isNamedContainer(u, of: p) { all[i].isTold = true }
            case .runsFrom, .lastRunBy, .innerName, .helperName, .longerName, .crashReport, .declared, .launches, .onlyServes, .samePackage, .signedPart, .namedInside, .saysAddress, .openNow, .sameName, .nameAndVersion: if b >= 3 { all[i].isTold = true }
            case .teamInside: if b >= Weight.team { all[i].isTold = true }
            default: break
            }
            if let o = all[i].said[k], o.bits >= b { return }
            all[i].said[k] = (b, why, times)
        }
        let x = u.unit, everyone = apps + ghosts, n = log2(count)
        for p in proofs(u) { add(p.who, .proof, p.bits, p.why) }
        if u.isNote, x.speaksOf.isEmpty, x.pointsAt.count == 1, let to = x.pointsAt.first {
            for n in units where n.depth == 0 && n !== u && (to == n.place || to.hasPrefix(n.place + "/")) { if let o = n.taught { add(o, .proof, Weight.launch, .launches) } }
        }
        if let r = report(u) { for g in ghosts where g.said.contains(where: { $0.lowercased() == r }) || r.count > 4 && g.names.contains(InnerName.plain(r)) { add(g, .proof, Weight.part, .crashReport) } }
        if let g = u.ghost ?? ghostNamed[u.core] { if u.unit.runsFrom[g.was ?? ""] != nil { add(g, .proof, Weight.launch, .runsFrom) } else { add(g, .proof, Weight.own, isKin(g) ? .innerName : .cameAlong) } }

        if !u.parts.isEmpty {
            var inside: Set<Owner> = []
            for c in u.parts where !isApple(c) && InnerName.isInner(c.core) {
                let o = named(c.core).filter { $0.bits >= Weight.part }.map(\.who)
                inside.formUnion((o.isEmpty ? [ghostNamed[c.core]].compactMap { $0 }.filter(isKin) : o).map(\.end))
            }
            for p in inside { add(p, .inside, inside.count < 8 ? 10 - 3 * log2(Double(inside.count)) : 0, .namedInside) }
            if u.parts.count <= 120 {
                // Parts that each on their own lead to the same one, and none that leads elsewhere.
                var votes: [Owner: Int] = [:]
                for c in u.parts where !isApple(c) {
                    let s = claims(c)
                    if let a = s.first, a.score >= 5, a.said.count >= 2, s.count < 2 || a.score - s[1].score >= 4 { votes[a.who, default: 0] += 1 }
                }
                if votes.count == 1, let (p, k) = votes.first, k >= 3 { add(p, .inside, 9, .partsAgree, k) }
            }
        }
        let total = Double(x.marks.values.reduce(0, +))
        for (m, c) in x.marks { for p in (marks[m] ?? [:]).keys {
            let b = log2(max(share(marks[m], p, u) * count, 1e-6))
            if b > 0 { add(p, .trace, min(Weight.trace, b) * min(1, 0.35 + Double(c) / total), .mark) }
        } }
        for a in u.agents {
            let name = InnerName.plain(a), same = everyone.filter { $0.names.contains(name) }
            for p in same { add(p, .trace, Weight.trace - log2(Double(same.count)), .agent) }
            for p in (agents[a] ?? [:]).keys {
                let b = log2(max(share(agents[a], p, u) * count, 1e-6))
                if b > 0 { add(p, .trace, min(Weight.trace, b), .agent) }
            }
        }
        // A program whose own things carry its mark did not make one that carries none, or only the marks of others.
        if x.looked > 0, !u.isTemporary, !u.isPlist {
            let isBare = x.marks.isEmpty && u.agents.isEmpty
            for p in all.map(\.who) + apps.filter({ $0.names.contains(InnerName.plain(u.name)) || $0.spoken.contains(u.place) }) {
                guard let q = leaves[p], q >= 0.7 else { continue }
                let i = place(p)
                if all[i].said[.trace] == nil, all[i].said[.proof] == nil { all[i].said[.trace] = (isBare ? log2((1 - q + 0.05) / 0.5) : -3, .markAgainst, 1) }
            }
        }
        // Firefox writes into every profile which of its editions opened it last.
        if let by = opener(u) { for p in everyone where p.end.path == by || p.end.was == by { add(p, .proof, Weight.launch, .lastRunBy) } }
        weighName(u, everyone, add)
        if let k = placeCount[u.place] { for p in apps where p.spoken.contains(u.place) { add(p, .code, min(Weight.spoken, n - log2(Double(k)) + 2), .speaksPlace) } }
        // While another app that keeps things there is here, the list says nothing about who is gone.
        let listed = keepers(u)
        for p in listed where p.isHere || !isKept(u, beside: p) { add(p, .code, min(Weight.spoken, n - log2(Double(listed.count)) + 2), .listed) }
        if let k = wordCount[u.name], u.name.count > 4 { for p in apps where p.words.contains(u.name) { add(p, .code, min(Weight.word, n - log2(Double(k)) - 1), .speaksName) } }
        for t in x.signers where !t.contains("/") {
            let same = apps.filter { $0.team == t && (x.packages.isEmpty || x.packages.isSubset(of: $0.packages)) }
            for p in same { add(p, .inside, Weight.team - log2(Double(same.count)), .teamInside) }
        }
        for b in x.speaksOf { for p in apps where p.path != nil && (p.path == b || p.own.contains(b.lowercased())) { add(p, .inside, Weight.said - log2(Double(x.speaksOf.count)), .saysAddress) } }
        for o in x.openBy { for p in apps where p.path != nil && o.hasPrefix(p.path! + "/") { add(p, .open, Weight.open, .openNow) } }
        for r in rhythm(u) { add(r.who, .time, r.bits, .workedTogether, r.times) }
        if InnerName.isInner(u.core), let same = byMaker[InnerName.maker(u.core)], !InnerName.hosts.contains(InnerName.maker(u.core)) { for p in same { add(p, .maker, Weight.maker - log2(Double(same.count)), .sameMaker) } }
        // Speaking of a place is not owning it, but whoever speaks of it and left its mark there made it.
        // "com.fakemaker.paintfs" and the folder "PaintFS".
        let plain = InnerName.plain(u.name)
        if u.depth < 2, plain.count > 4, !InnerName.common.contains(plain) { for i in all.indices where all[i].who.id.split(separator: ".").count > 2 && InnerName.plain(String(all[i].who.id.split(separator: ".").last!)) == plain { all[i].isTold = true } }
        // A folder with the app's name and no trace of it: anybody may have made it.
        for i in all.indices where all[i].said[.name]?.why == .sameName && ![.speaksPlace, .listed].contains(all[i].said[.code]?.why) && !Kind.allCases.contains(where: { $0 != .name && $0 != .code && all[i][$0] > 0 }) { all[i].isTold = false }
        for i in all.indices where [.speaksPlace, .listed].contains(all[i].said[.code]?.why) && all[i][.code] >= 4 && all[i][.trace] >= 4 { all[i].isTold = true }
        // The list says it keeps a folder there, and the folder goes by its name, however short that is or whatever stands behind it: GIMP, Anki2, DBeaverData.
        for p in listed where listed.count == 1 && u.depth < 2 && (p.isHere || !isKept(u, beside: p)) && p.names.contains(where: { $0.count > 2 && !InnerName.common.contains($0) && InnerName.plain(u.name).hasPrefix($0) }) {
            let i = place(p.end); if all[i][.name] < Weight.called { all[i].said[.name] = (Weight.called, p.names.contains(InnerName.plain(u.name)) ? .sameName : .likeName, 1) }; all[i].isTold = true
        }
        for i in all.indices { all[i].score = -n - 1 + Kind.allCases.reduce(0) { $0 + all[i][$1] } }
        u.claims = all.sorted { ((-$0.score * 1e6).rounded(), $0.who.id) < ((-$1.score * 1e6).rounded(), $1.who.id) }
        return u.claims!
    }

    private func weighName(_ u: Node, _ everyone: [Owner], _ add: (Owner, Kind, Double, Reason, Int) -> Void) {
        // "chatty-updater": where an app keeps the new version of itself.
        let bare = u.name.hasSuffix(".plist") ? String(u.name.dropLast(6)) : u.name.hasSuffix("-updater") ? String(u.name.dropLast(8)) : u.name, name = InnerName.plain(bare).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        guard name.count > 2, !u.isTemporary else { return }
        let same = everyone.filter { $0.names.contains(name) }
        for p in same {
            var b = 4.0
            if name.count > 4, !InnerName.common.contains(name) {
                // Deep in a folder of somebody else's a name is worth half.
                let up = u.up.map { InnerName.plain($0.name) }
                b = Weight.name * (up == nil || p.names.contains(up!) || p.maker.split(separator: ".").last.map(String.init) == up ? 1 : 0.5)
            }
            // "Browser" is the name of too many things, and "Dia" of many that lie deep in somebody else's folder.
            let isItsOwn = !InnerName.common.contains(name) && (name.count > 4 || u.depth == 0)
            add(p, .name, b - log2(Double(same.count)), isItsOwn ? .sameName : .likeName, 1)
        }
        guard same.isEmpty else { return }
        // "AndroidStudio2025.3.1": the name and a version.
        if bare.contains("."), let m = bare.wholeMatch(of: /(.{4,}?)[ _\-]?v?\d+(\.\d+)+/) {
            let ps = apps.filter { $0.names.contains(InnerName.plain(String(m.1))) }
            for p in ps { add(p, .name, Weight.name - log2(Double(ps.count)), .nameAndVersion, 1) }
        }
        guard name.count > 4 else { return }
        let like = apps.filter { $0.names.contains { $0.count > 4 && (name.hasPrefix($0) || $0.hasPrefix(name)) } }
        for p in like { add(p, .name, Weight.nameLike - log2(Double(like.count)), .likeName, 1) }
        let made = apps.filter { $0.maker.split(separator: ".").last.map(String.init) == name }
        for p in made { add(p, .name, Weight.nameLike - log2(Double(made.count)), .makerName, 1) }
    }

    // MARK: An inner name nobody here goes by: a program that is gone, or a part of one that is not?

    private func resolve() {
        for g in ghosts { settle(g) }
        // A maker with one more program that is not clearly here or gone: what does not carry the living one's own name may be the other's.
        for g in ghosts where g.standing == .part && g.into != nil && !InnerName.hosts.contains(g.maker) {
            if !g.into!.own.contains(where: { g.id.hasPrefix($0 + ".") }), ghosts.contains(where: { $0 !== g && $0.maker == g.maker && $0.isWhole && [.unsure, .ghost].contains($0.standing) }) { g.standing = .unsure; g.into = nil }
        }
        // Two names of one gone program: one goes on where the other ends.
        for g in ghosts where g.standing == .weak && g.into == nil && !InnerName.hosts.contains(g.maker) {
            guard let o = ghosts.first(where: { $0 !== g && $0.maker == g.maker && [.ghost, .weak].contains($0.standing) && g.id.hasPrefix($0.id) && $0.id.count > $0.maker.count + 4 }) else { continue }
            o.places.formUnion(g.places); o.wasApp = o.wasApp || g.wasApp; if o.places.count >= 2, o.wasApp { o.standing = .ghost }
            g.into = o; g.standing = .ghostpart
        }
        // The kit parts of a gone program: a ghost whose traces all point to another ghost.
        for g in ghosts where g.standing == .ghost || g.standing == .weak {
            guard let o = g.scores.first(where: { $0.who.standing == .ghost && $0.who !== g && $0.bits + ($0.who.maker == g.maker && !InnerName.hosts.contains(g.maker) ? 4 : 0) >= 8 })?.who else { continue }
            if o.isRemembered || o.units.count >= g.units.count, o.into == nil { g.into = o; g.standing = .ghostpart }
        }
        for g in ghosts { while let further = g.into?.into { g.into = further } }
    }

    /// A part of a gone program that goes by its name, or that leads to it. Another one of the maker's, or a kit many are built with, only came along.
    private func isKin(_ g: Owner) -> Bool {
        guard let o = g.into else { return true }
        if g.scores.contains(where: { $0.who === o && $0.isHard }) { return true }
        // What it starts lies in the other one's folder.
        if g.units.contains(where: { u in u.unit.leadsTo.contains { l in units.contains { $0.depth < 2 && l.hasPrefix($0.path + "/") && isNamed($0, after: o) } } }) { return true }
        guard g.maker == o.maker, !InnerName.hosts.contains(g.maker) else { return false }
        var p = g.id.split(separator: ".").map(String.init)
        while p.count > 2, InnerName.isHelper(p.last!) { p.removeLast() }
        let id = p.joined(separator: ".")
        return p.count < 3 || id == o.id || o.id.hasPrefix(id + ".") || id.hasPrefix(o.id + ".")
    }

    private func settle(_ g: Owner) {
        var sum: [Owner: Double] = [:], hard: Set<Owner> = []
        func add(_ p: Owner, _ b: Double, isHard: Bool = false) { sum[p, default: 0] += b; if isHard { hard.insert(p) } }
        let names = Set(g.units.flatMap { [$0.name, $0.core] })
        for p in apps { if let k = names.filter({ p.words.contains($0) }).map({ wordCount[$0]! }).min() { add(p, min(7, log2(Double(apps.count) / Double(k)) + 2)) } }
        let same = InnerName.hosts.contains(g.maker) ? [] : byMaker[g.maker] ?? []
        for p in same { add(p, 5 - log2(Double(same.count))) }
        let real = g.units.filter { !$0.unit.marks.isEmpty || !$0.agents.isEmpty }
        var trace: [Owner: Double] = [:]
        for u in real {
            var best: [Owner: Double] = [:]
            for m in u.unit.marks.keys { for p in (marks[m] ?? [:]).keys where p !== g { best[p] = max(best[p] ?? 0, log2(max(1, share(marks[m], p) * count))) } }
            for a in u.agents { for p in byName[InnerName.plain(a)] ?? [] { best[p] = 9 } }
            for (p, b) in best { trace[p, default: 0] += b }
        }
        for (p, b) in trace { add(p, min(9, b / Double(real.count))) }
        for u in g.units {
            for l in u.unit.leadsTo {
                for p in apps where leads(l, to: p) { add(p, 16, isHard: true) }
                if let o = units.first(where: { $0.depth < 2 && l.hasPrefix($0.path + "/") && sure($0) != nil }).flatMap(sure), o !== g, o.standing != .ghost { add(o, 12, isHard: true) }
            }
            for t in u.unit.signers where !t.contains("/") {
                let ps = apps.filter { $0.team == t }
                for p in ps { add(p, 7 - log2(Double(ps.count)), isHard: true) }
            }
        }
        var moments: [Owner: Set<Int>] = [:]
        for u in g.units { if let b = u.born {
            let ps = near(b, but: u).subtracting([g])
            if ps.count <= 3 { for p in ps { moments[p, default: []].insert(Int(b / 600)) } }
        } }
        for (p, t) in moments { add(p, min(6, 3 * Double(t.count))) }
        g.scores = sum.map { ($1, $0, hard.contains($0)) }.sorted { ((-$0.bits * 1e6).rounded(), $0.who.id) < ((-$1.bits * 1e6).rounded(), $1.who.id) }
        g.into = nil; g.last = g.units.compactMap(\.changed).max()
        // Known by its app's place alone. An app that is here and left its mark on the same files may have come in its stead.
        if g.was != nil, !g.units.contains(where: { InnerName.isInner($0.core) }) {
            let isShared = g.scores.contains { $0.who.isHere && $0.isHard } || g.units.contains { u in
                let all = Double(u.unit.marks.values.reduce(0, +))
                return u.unit.marks.contains { m, c in Double(c) >= 0.2 * all && apps.contains { share(marks[m], $0) >= 0.5 } }
            }
            g.wasApp = true; g.isWhole = true; g.last = g.ran; g.standing = isShared ? .unsure : now - g.ran! < 3 * 86_400 ? .fresh : .ghost; return
        }
        g.places = Set(g.units.map { u in u.place.range(of: "/", options: .backwards).map { String(u.place[..<$0.lowerBound]) } ?? u.place })
        g.wasApp = !g.said.isEmpty || g.units.contains(where: \.isMadeForApps)
        // Something with settings, windows and a store of its own was an app itself, not a part of its neighbour.
        let whole = Set(g.units.filter { $0.core == g.id || g.own.contains($0.core) }.map(\.folderName)).intersection(["Preferences", "Saved Application State", "HTTPStorages", "WebKit", "Application Support", "Caches", "C"])
        g.isWhole = whole.count >= 2 && !InnerName.isHelper(String(g.id.split(separator: ".").last ?? "")) || g.places.contains { $0.hasSuffix("/Containers") }
        var live = g.scores.filter { $0.who.isHere }
        let isHard = live.first?.isHard ?? false
        if let a = live.first, a.who.maker != g.maker, !isHard { live = live.map { (min($0.bits, 9), $0.who, $0.isHard) } }
        if g.isWhole, let a = live.first, !isHard { if a.bits >= 8, a.who.maker == g.maker { g.standing = .unsure }; live = [] }
        if g.standing == .unsure { return }
        if let a = live.first, a.bits >= 10, live.count == 1 || a.bits - live[1].bits >= 3 { g.into = a.who; g.standing = .part }
        else if let a = live.first, a.bits >= 8 { g.standing = .unsure }
        else if g.id.hasPrefix("unity.") || g.id.contains(".defaultcompany.") { g.standing = .alive }
        else if g.units.contains(where: { u in u.unit.leadsTo.contains { $0.hasPrefix("/") && !u.unit.lost.contains($0) } }) { g.standing = .alive }
        else if let last = g.last, now - last < 3 * 86_400 { g.standing = .fresh }
        else {
            let strength = g.places.count + (g.said.isEmpty ? 0 : 1)
            // A program of the terminal was never among the apps: that it is not there says nothing.
            if !g.wasApp || strength < 2 || same.contains(where: \.isHere) && strength < 3 && !g.units.contains(where: { $0.unit.isFolder && !$0.isTemporary }) { g.standing = .weak }
        }
    }

    // MARK: Deciding

    private func bare(_ name: String) -> String { for e in [".plist", ".log", ".db"] where name.hasSuffix(e) { return String(name.dropLast(e.count)) }; return name }

    private func decide(_ u: Node) -> (verdict: Verdict, claims: [Claim]) {
        if let known = u.ruling { return known }
        var s = claims(u), v: Verdict
        if isApple(u), u.depth == 0 { v = .macOS } else {
            if let up = u.up {
                let (uv, us) = decide(up)
                if let known = u.ruling { return known }
                if [.app, .shared, .leftover].contains(uv), let a = us.first, !s.contains(where: { ($0.said[.proof]?.bits ?? 0) >= Weight.declared }), (a.said[.proof]?.bits ?? 0) >= Weight.declared || (s.first?.score ?? 0) < 5 {
                    s = [Claim(who: a.who, said: [.up: (Weight.inherit, .inItsFolder, 1)], score: a.score)]
                }
            }
            // Enough bits, and unless it is named, at least two kinds of traces, of which one is more than the code and the hour.
            var top = s.filter { c in c.score >= 5 && (c.said[.proof] != nil || c.said[.up] != nil || isOfSeries(u, c) || c.said.values.count { $0.bits >= 2 } >= 2 && [.trace, .inside, .name, .open].contains { c[$0] >= 2 }) }
            if let best = top.first?.score { top = top.filter { best - $0.score < 14 } }
            if let held = u.held, top.first?.who !== held { u.ruling = (.shared, s); return u.ruling! }
            v = top.isEmpty ? decideUnclaimed(u) : decide(u, s, top)
        }
        // What only came and went together with a program is likely its, and stays: nobody says so.
        if v == .app || v == .leftover, let a = s.first, !isTold(u, a) {
            u.parts.forEach(forget); u.ruling = (.mixed, s)
            if !u.parts.contains(where: { [.app, .leftover, .person, .mixed].contains(decide($0).verdict) }) { u.ruling = (.kept, s) }
            return u.ruling!
        }
        // A person's own databases and disks never go with a program: only what lies beside them does.
        let whole = v
        if v == .app || v == .leftover, holds(u) {
            if u.depth < 2, u.parts.contains(where: holds), !u.parts.allSatisfy(holds) {
                u.ruling = (v, s)
                for c in u.parts where !holds(c) { _ = decide(c) }
                v = .mixed
            } else { v = .person }
        }
        u.ruling = (v, s)
        let isSure = s.first.map { ($0.said[.proof]?.bits ?? 0) >= Weight.part && ($0.who.isHere || $0.who.standing == .ghost) } ?? false
        // Broken up only for the person's things, the rest has to pass the same question.
        if [.app, .leftover, .unknown, .shared].contains(whole), v != .person, !u.parts.isEmpty, !isSure, isDivided(u, whole, s) {
            u.parts.forEach(forget)
            u.ruling = (.mixed, s)
            judgeGuests(u)
        }
        return u.ruling!
    }

    /// "TEAM.com.fakemaker.paint" bears the name of Paint, also when Draw signed for it and Paint is not known here.
    private func isNamedContainer(_ u: Node, of p: Owner) -> Bool {
        var n = Substring(u.name.lowercased())
        if let t = p.team?.lowercased(), n.hasPrefix(t + ".") { n = n.dropFirst(t.count + 1) }
        for x in ["group.", (p.team ?? "-").lowercased() + "."] where n.hasPrefix(x) { n = n.dropFirst(x.count) }
        return !n.contains(".") || p.own.contains { n == $0 || n.hasPrefix($0 + ".") }
    }

    /// Said of the thing itself, or of a folder it lies in.
    private func isTold(_ u: Node, _ c: Claim) -> Bool {
        if c.isTold || c.said[.up] != nil || isOfSeries(u, c) { return true }
        var up = u.up
        while let x = up { if claims(x).contains(where: { $0.who === c.who && $0.isTold }) { return true }; up = x.up }
        return false
    }

    private func decideUnclaimed(_ u: Node) -> Verdict {
        let b = (u.name.hasSuffix(".plist") ? String(u.name.dropLast(6)) : u.name).lowercased()
        return ofSystem.contains(b) || ofSystem.contains(u.core) || isApple(u) ? .macOS : facts.tools[String(b.drop { $0 == "." })] != nil ? .tool : .unknown
    }

    private func decide(_ u: Node, _ s: [Claim], _ top: [Claim]) -> Verdict {
        let a = top[0], who = a.who, base = bare(u.name).lowercased(), plain = InnerName.plain(base), name = a[.name]
        if [.unsure, .alive, .fresh, .weak].contains(who.standing) { return .kept }
        if isPersons(u) { return .person }
        if isCommon(u, who) { return .shared }
        // It goes by the name of a program that is known by its traces only, and not by this one's.
        if !a.isNamed, a.said[.name] == nil, u.depth == 0, plain.count > 4, !InnerName.common.contains(plain), ghosts.contains(where: { g in g.end !== who && InnerName.plain(String(g.id.split(separator: ".").last ?? "")) == plain }) { return .shared }
        if who.standing == .ghost, u.depth == 0, byName[plain.trimmingCharacters(in: CharacterSet(charactersIn: "_"))]?.contains(where: { $0.standing != .ghost }) == true { return .shared }
        if !a.isNamed, u.depth == 0, a.said[.name] == nil, ofSystem.contains(base) || ofSystem.contains(plain) { return .macOS }
        // A second one close behind: contested, so it stays.
        if !a.isNamed, s.count > 1, s[1].score > 0, a.score - s[1].score < 5 { return .shared }
        // The home of a program run in the terminal.
        if u.depth == 0, !a.isCertain, homes.contains(where: { $0.hasPrefix(u.path + "/") }) { return .tool }
        if !a.isNamed, a.said[.name] == nil && !covers(u, who) || hasTwin(s) { return .shared }
        if isAnothers(u, than: who) { return .shared }
        if !a.isCertain, name < 8, serves(u, who) { return .shared }
        if !a.isCertain, !(name >= 8 && [.trace, .inside, .code].contains { a[$0] >= 4 }), facts.shell.contains(where: { $0 == u.place || $0.hasPrefix(u.place + "/") }) { return .shared }
        let isProven = (a.said[.proof]?.bits ?? 0) >= Weight.part
        if !isProven, (byBorrowed[u.core]?.count ?? 0) > 1 { return .shared }
        if isOnlyWritten(u, a) { return .shared }
        let here = Set(top.filter { $0.who.isHere }.map(\.who.id))
        if !isProven, isTools(u) { return .shared }
        if here.isEmpty { return .leftover }
        return here.count == 1 && !top.contains { $0.who.standing == .ghost } ? .app : .shared
    }

    /// Going as a whole takes every part along: one that rather speaks for somebody else breaks the whole up.
    private func isDivided(_ u: Node, _ v: Verdict, _ s: [Claim]) -> Bool {
        let mine = v == .unknown ? nil : s.first?.who
        var other = false
        for c in u.parts {
            let (cv, cs) = decide(c)
            if cv == .mixed || [.app, .shared, .leftover].contains(cv) && cs[0].said[.up] == nil && cs[0].who !== mine { other = true }
        }
        guard !other, v == .app || v == .leftover, let own = mine, s[0].said[.proof] == nil else { return other }
        for c in u.parts {
            let cs = claims(c), best = max(cs.first { $0.who === own }?.score ?? -9, 0), n = InnerName.plain(bare(c.name))
            for x in cs where x.who !== own && [.app, .elsewhere, .unsure, .alive].contains(x.who.standing) && x.who.maker != own.maker && (x.who.names.contains(n) && !own.names.contains(n) || x.score > best) { other = true; c.held = x.who }
        }
        return other
    }

    /// In somebody else's folder a mark and an hour are not enough: a guest has to be named.
    private func judgeGuests(_ u: Node) {
        var own: [Owner: Int] = [:], all: [(Node, [Claim])] = []
        for c in u.parts { let (v, s) = decide(c); if v == .app || v == .leftover { own[s[0].who, default: 0] += 1; all.append((c, s)) } }
        let n = InnerName.plain(u.name); var lead = n.count > 4 ? (apps + ghosts).filter { $0.names.contains(n) } : []
        if lead.isEmpty {
            let top = own.sorted { $0.value > $1.value }
            if let a = top.first, a.value >= 2, top.count < 2 || a.value >= 2 * top[1].value { lead = [a.key] }
        }
        guard !lead.isEmpty else { return }
        for (c, s) in all where !lead.contains(s[0].who) && !bears(c, s[0].who) && ![.proof, .inside, .name].contains(where: { k in
            // The maker's own signature does not tell which of its programs.
            s[0][k] >= 4 && s[0].said[k]!.why != .samePackage && !([.signedPart, .teamInside].contains(s[0].said[k]!.why) && lead.contains { $0.maker == s[0].who.maker })
        }) { forget(c); c.ruling = (.shared, s) }
    }

    private func forget(_ u: Node) { u.ruling = nil; u.parts.forEach(forget) }

    /// The place of a program run in the terminal that goes by this name and is no part of an app.
    private func isTools(_ u: Node) -> Bool {
        guard u.depth == 0, u.place.hasPrefix(".") || ["Library/Application Support/", "Library/Caches/", "Library/Logs/", "Library/Preferences/"].contains(where: u.place.hasPrefix) else { return false }
        var n = String(u.name.lowercased().drop { $0 == "." })
        for e in [".plist", "-nodejs", "-cli"] where n.hasSuffix(e) { n = String(n.dropLast(e.count)); break }
        guard let t = facts.tools[n] else { return false }
        return !apps.contains { $0.standing == .app && $0.path != nil && t.hasPrefix($0.path! + "/") }
    }

    private func holds(_ u: Node) -> Bool {
        var top = u; while let up = top.up { top = up }
        guard let t = facts.treasure[top.path] else { return false }
        return t.keys.contains { let x = $0 == "." ? top.path : top.path + "/" + $0; return x == u.path || x.hasPrefix(u.path + "/") || u.path.hasPrefix(x + "/") }
    }

    /// Most of what lies there has to carry its marks, or it is a place many work in.
    private func covers(_ u: Node, _ p: Owner) -> Bool {
        let all = u.unit.marks.values.reduce(0, +)
        guard all >= 3, u.unit.marks.keys.contains(where: { marks[$0] != nil }) else { return true }
        let own = u.unit.marks.filter { m, _ in (marks[m] ?? [:]).keys.contains { $0.end === p && share(marks[m], $0) * count > 1 } }.values.reduce(0, +)
        return Double(own) >= 0.5 * Double(all)
    }

    /// A signed program of its own, from a maker with several programs here: an updater or a driver may serve them all.
    private func serves(_ u: Node, _ p: Owner) -> Bool {
        guard let t = p.team, (byTeam[t]?.count ?? 0) > 1 else { return false }
        return u.unit.signers.contains { x in x.hasPrefix(t + "/") && { $0 != p.id && !$0.hasPrefix(p.id + ".") }(x.dropFirst(t.count + 1).lowercased()) }
    }

    /// All that are said to keep this folder. Firefox and its edition for developers have one together, and so have two different apps called Zen.
    private func keepers(_ u: Node) -> [Owner] {
        if let known = u.keepers { return known }
        let place = u.place.lowercased()
        u.keepers = u.depth < 3 ? (apps + ghosts).filter { !$0.listed.isEmpty && atlas.has($0.listed, place) } : []
        return u.keepers!
    }
    /// Whether one that is not surely gone keeps it beside `p`: by the list, or as one more app of the maker whose name the folder bears or whose apps it is for.
    private func isKept(_ u: Node, beside p: Owner) -> Bool {
        let all = keepers(u), n = InnerName.plain(u.name), isListed = all.contains(p)
        let isOfMaker = isListed && (u.folderName == "Group Containers" || n == p.maker.split(separator: ".").last.map(String.init) && !p.names.contains(n))
        return (apps + ghosts).contains { o in
            guard isStaying(o, beside: p) else { return false }
            return all.contains(o) && isKeeping(o, u) || isOfMaker && (o.maker == p.maker && !InnerName.hosts.contains(p.maker) || o.team != nil && o.team == p.team)
        }
    }
    private func isKeeping(_ o: Owner, _ u: Node) -> Bool { o.isOneOfThem || o.spoken.contains(u.place) }
    private func isStaying(_ o: Owner, beside p: Owner) -> Bool { o.end !== p.end && o.end.standing != .ghost }
    /// The app that opened this profile last. The caches of a profile lie in another folder, under the same name.
    private func opener(_ u: Node) -> String? {
        if let by = u.unit.lastBy { return by }
        guard u.up?.name == "Profiles", u.place.hasPrefix("Library/Caches/") else { return nil }
        return profiles["Library/Application Support/" + u.place.dropFirst("Library/Caches/".count)]
    }
    private lazy var profiles: [String: String] = Dictionary(units.compactMap { u in u.unit.lastBy.map { (u.place, $0) } }, uniquingKeysWith: { a, _ in a })

    /// Such a folder goes with none of them, and of what lies in it only what bears the name of the one that goes.
    private func isAnothers(_ u: Node, than p: Owner) -> Bool {
        // Each edition has profiles of its own, and its name stands in them.
        if let by = opener(u) { return by != p.path && by != p.was }
        var at: Node? = u
        while let x = at {
            // By its inner name a folder is one app's, whoever else its maker has here. Only who is said to keep that very folder has a word: ChatGPT writes into "com.openai.codex".
            let isNamed = claims(x).contains { $0.who === p && ($0.said[.proof]?.bits ?? 0) >= Weight.part }
            if isNamed ? keepers(x).contains(where: { isStaying($0, beside: p) && isKeeping($0, x) }) : isKept(x, beside: p) { return true }
            if isNamed || keepers(x).contains(p) || bears(x, p) { return false }
            at = x.up
        }
        return false
    }

    /// What goes by the name of such a program, or starts it, serves them all as well: also when only one of them carries it inside.
    private func isCommon(_ u: Node, _ p: Owner) -> Bool {
        let isOwn = u.core == p.id || u.core.hasPrefix(p.id + ".")
        return commons.contains { u.core == $0 || u.core.hasPrefix($0 + ".") || !isOwn && u.unit.leadsTo.contains("id:" + $0) }
    }
    private func findCommons() {
        for u in units { for s in u.unit.signers {
            guard let cut = s.firstIndex(of: "/"), let kin = byTeam[String(s[..<cut])], kin.count > 1 else { continue }
            let i = s[s.index(after: cut)...].lowercased()
            if i.count(where: { $0 == "." }) > 1, !kin.contains(where: { i == $0 || i.hasPrefix($0 + ".") }) { commons.insert(i) }
        } }
    }

    /// The folder of an older version: named and numbered like one beside it that more than the name proves.
    private func isOfSeries(_ u: Node, _ c: Claim) -> Bool {
        func base(_ n: String) -> Substring? { n.wholeMatch(of: /(.{4,}?)[ _\-]?v?\d+(\.\d+)+/)?.1 }
        guard c.said[.name]?.why == .nameAndVersion, let name = base(u.name) else { return false }
        return (u.up?.parts ?? units.filter { $0.depth == 0 && $0.folder == u.folder }).contains { v in
            guard v !== u, base(v.name) == name, let best = claims(v).first else { return false }
            return best.who === c.who && best.score >= 5 && best.said.values.count { $0.bits >= 2 } >= 2
        }
    }

    // MARK: Who wrote it is not yet whose it is

    /// A place that bears nobody's name may be a library's or an extension's, and serve others too.
    private func isOnlyWritten(_ u: Node, _ a: Claim) -> Bool {
        let p = a.who
        if [Kind.proof, .name, .inside, .up].contains(where: { a[$0] >= 4 && a.said[$0]!.why != .partsAgree }) || isProfile(u) || bears(u, p) { return false }
        var top = u
        while let up = top.up {
            if bears(up, p) || claims(up).contains(where: { $0.who === p && ($0[.proof] >= 4 || $0[.name] >= 4) }) { return false }
            top = up
        }
        let living = apps.filter { $0.standing == .app && $0 !== p && $0.end !== p }
        // Somebody else's code speaks of the place.
        if living.contains(where: { $0.spoken.contains { $0 == top.place || $0.hasPrefix(top.place + "/") } }) { return true }
        // The name of a library that another one carries too.
        func isOthers(_ n: String) -> Bool { n.count > 4 && living.contains { $0.words.contains(n) } }
        if isOthers(u.name) || u.up.map({ isOthers($0.name) }) ?? false && wordCount[u.name] != nil { return true }
        // A program that runs other people's extensions writes for them, and they live in others of its kind too.
        return hosting.contains(p) && living.contains(where: hosting.contains)
    }

    /// Its name, also short, with more behind it or split over two folders; the maker's only when they have one program here.
    private func bears(_ u: Node, _ p: Owner) -> Bool {
        let n = InnerName.plain(u.name).trimmingCharacters(in: CharacterSet(charactersIn: "_")), last = p.id.split(separator: ".").last.map(String.init) ?? ""
        var names = p.names.union(otherNames[p] ?? [])
        if last.count > 4, p.id.count(where: { $0 == "." }) > 1 { names.insert(last) }
        if names.contains(n) || u.up.map({ names.contains(InnerName.plain($0.name + u.name)) }) ?? false || names.contains(where: { $0.count > 4 && n.hasPrefix($0) }) { return true }
        let m = p.maker.split(separator: ".").last.map(String.init) ?? ""
        return m.count > 3 && !InnerName.hosts.contains(p.maker) && n.hasPrefix(m) && (byMaker[p.maker] ?? []).count { $0.standing == .app } < 2
    }

    /// The folder a program built on a browser keeps its own state in: no library and no extension has one.
    private func isProfile(_ u: Node) -> Bool { Set(u.parts.map(\.name)).intersection(Self.profile).count >= 3 }
    private static let profile: Set = ["Local State", "Preferences", "Cookies", "GPUCache", "Code Cache", "Local Storage", "Session Storage", "IndexedDB", "Network Persistent State", "DawnWebGPUCache", "blob_storage"]

    /// A program may go by another name than its inner one says: its own profile teaches that name.
    private lazy var otherNames: [Owner: Set<String>] = {
        var out: [Owner: Set<String>] = [:]
        for u in units where u.depth == 0 && u.place.hasPrefix("Library/Application Support/") && !isApple(u) && isProfile(u) {
            let n = InnerName.plain(u.name).trimmingCharacters(in: CharacterSet(charactersIn: "_")), s = claims(u)
            guard n.count > 4, !InnerName.common.contains(n), let a = s.first, a.score >= 5, s.count < 2 || a.score - s[1].score >= 5, a[.trace] >= 2, a[.time] >= 2 else { continue }
            out[a.who, default: []].insert(n)
        }
        return out
    }()

    /// Programs that run extensions other people wrote.
    private lazy var hosting: Set<Owner> = {
        var out: Set<Owner> = []
        for u in units where ["extensions", "plugins"].contains(u.name.lowercased()) {
            guard let m = u.unit.marks.max(by: { ($0.value, $0.key) < ($1.value, $1.key) }), m.value > 4, let p = marks[m.key]?.max(by: { ($0.value, $0.key.id) < ($1.value, $1.key.id) }) else { continue }
            out.insert(p.key.end)
        }
        return out
    }()

    /// Another program of the same maker whose mark fits as well or better: which of the two is not told by the hour alone.
    private func hasTwin(_ s: [Claim]) -> Bool {
        let a = s[0]
        return !InnerName.hosts.contains(a.who.maker) && a.said[.name] == nil && s.dropFirst().contains { $0.who.maker == a.who.maker && $0[.trace] >= max(a[.trace], 2) }
    }

    /// Not in a folder the person keeps themselves.
    func isInProgramsPlace(_ path: String) -> Bool { path.hasPrefix(facts.home + "/Library/") }
    /// Where a person keeps their own work no mark of a program makes it the program's.
    private func isPersons(_ u: Node) -> Bool {
        if u.place == u.path { return !["/Library", "/private/var/folders", "/Users/Shared", "/usr/local", "/opt"].contains { u.path.hasPrefix($0) } }
        let top = u.place.prefix { $0 != "/" }
        return !top.hasPrefix(".") && top != "Library" && top != "Applications"
    }

    // MARK: Answers

    private func ruling(_ u: Node) -> OriginRuling {
        let (v, s) = decide(u), a = s.first
        return OriginRuling(path: u.path, verdict: v, owner: a.map { OriginOwner(id: $0.who.id, name: $0.who.shown, path: $0.who.isRemembered ? nil : $0.who.path, was: $0.who.was) }, score: a?.score ?? 0, traces: Kind.allCases.compactMap { k in a?.said[k].map { OriginTrace(kind: k, bits: $0.bits, reason: $0.why, times: $0.times) } })
    }

    /// One answer for each thing that would go or stay as a whole: those of mixed ones for their parts.
    public func rulings() -> [OriginRuling] {
        var out: [OriginRuling] = []
        func look(_ u: Node) { let r = ruling(u); if r.verdict == .mixed { u.parts.forEach(look) } else { out.append(r) } }
        for u in units where u.depth == 0 { look(u) }
        return out
    }
    /// Every unit and part, also those that go with the whole. For checking.
    public func everything() -> [OriginRuling] { units.map(ruling) }
    /// Programs known only by their traces, and what they were taken for.
    public func known() -> [(owner: OriginOwner, standing: String, into: String?)] { (ghosts + apps.filter(\.isRemembered)).map { (OriginOwner(id: $0.id, name: $0.shown, path: nil), $0.standing.rawValue, $0.into?.id) } }
}
