import Foundation

/// Somebody or something that may still need a place, though it is said to be left over or to go with an app.
public struct OriginObjection: Sendable {
    public enum Reason: String, Sendable, CaseIterable {
        /// Its files name another program; its files carry another one's marks; another one brought them; another one's settings lead here.
        case named, marked, brought, pointedAt
        /// A program is at work in it; a part goes by another one's name; another program of the same maker lies in it.
        case atWork, partNamed, sameMaker
        /// Keys, work or repositories of the person; it could not be read; it went on changing after the program was gone.
        case secret, work, repository, unreadable, aliveAfter
    }
    /// Who needs it: a program, or nil when it is the person or somebody unknown.
    public let who: OriginOwner?
    public let bits: Double, reasons: [Reason]
    /// From here on the place stays; from the lower one on it waits until those who may need it were at work.
    public static let keeps = 5.0, doubts = 3.0
}

/// What lies in a place, seen without knowing whose it is said to be. Read anew right before something is taken away.
public struct OriginWitness: Codable, Sendable {
    public var files = 0, read = 0, isUnreadable = false
    /// How many of the files that were read name a program, by its inner name.
    public var named: [String: Int] = [:]
    public var marks: [String: Int] = [:], agents: [String: Int] = [:]
    public var secrets: [String] = [], works: [String] = [], repositories: [String] = []
    /// How many files were changed on which day, counted from 1970.
    public var days: [Int: Int] = [:]
    /// Programs at work in it: each with those that started it, the nearest first.
    public var atWork: [[String]] = []
    public init() {}

    /// Ways to write a program's name that nobody uses by chance.
    public struct Names: Sendable {
        private var starts: [UInt64: [(bytes: [UInt8], id: String)]] = [:], filter = [Bool](repeating: false, count: 1 << 16)
        private static func slot(_ x: UInt64) -> Int { Int(truncatingIfNeeded: (x &* 0x9E37_79B9_7F4A_7C15) >> 48) }
        public init(_ names: [(id: String, spelled: [String])]) {
            for (id, all) in names { for s in Set(all.map { $0.lowercased() }) where s.utf8.count >= 8 {
                let b = Array(s.utf8), start = b.withUnsafeBytes { $0.loadUnaligned(as: UInt64.self) }
                starts[start, default: []].append((b, id)); filter[Self.slot(start)] = true
            } }
        }
        func found(in b: [UInt8]) -> Set<String> {
            var ids: Set<String> = []
            guard b.count >= 8 else { return ids }
            b.withUnsafeBytes { b in filter.withUnsafeBufferPointer { filter in
                for i in 0...(b.count - 8) {
                    let x = b.loadUnaligned(fromByteOffset: i, as: UInt64.self)
                    guard filter[Self.slot(x)], let all = starts[x] else { continue }
                    for (name, id) in all where i + name.count <= b.count && !ids.contains(id) && name.withUnsafeBytes({ memcmp($0.baseAddress!, b.baseAddress! + i, name.count) == 0 }) { ids.insert(id) }
                }
            } }
            return ids
        }
    }

    public static func read(_ path: String, names: Names, atWork: [AtWork] = []) -> OriginWitness {
        var w = OriginWitness(), files: [String] = [], st = stat()
        guard lstat(path, &st) == 0 else { return w }
        if st.st_mode & S_IFMT == S_IFDIR {
            if let d = opendir(path) { closedir(d) } else { w.isUnreadable = true }
            var queue = [path], next = 0
            while next < queue.count, files.count < 6000 {
                let folder = queue[next]; next += 1
                autoreleasepool {
                    guard let all = try? FileManager.default.contentsOfDirectory(atPath: folder) else { return }
                    if all.contains(".git") || all.contains("HEAD") && all.contains("refs") && all.contains("objects") { if w.repositories.count < 5 { w.repositories.append(folder) } }
                    for name in all.sorted() where name != ".DS_Store" {
                        let p = folder + "/" + name
                        guard lstat(p, &st) == 0 else { continue }
                        if st.st_mode & S_IFMT == S_IFDIR { queue.append(p) } else if st.st_mode & S_IFMT == S_IFREG {
                            files.append(p)
                            if w.secrets.count < 5, Self.isSecret(p, name) { w.secrets.append(name) }
                            if w.works.count < 5, Self.isWork(name) { w.works.append(name) }
                        }
                    }
                }
            }
        } else if st.st_mode & S_IFMT == S_IFREG { files = [path] }
        w.files = files.count
        // Evenly over everything, so that no corner is left out.
        let step = max(1, Double(files.count) / 260); var budget = 16_000_000, at = 0.0
        while Int(at) < files.count {
            let p = files[Int(at)]; at += step
            autoreleasepool {
                guard lstat(p, &st) == 0 else { return }
                w.days[st.st_mtimespec.tv_sec / 86_400, default: 0] += 1
                if let m = Marks.origin(p) { w.marks[m, default: 0] += 1 }
                if let a = Marks.agent(p) { w.agents[a, default: 0] += 1 }
                // A note for a browser is about the program that left it there, and is judged on its own: it says nothing of the folder.
                if p != path, p.contains("/NativeMessagingHosts/"), p.hasSuffix(".json") { return }
                guard budget > 0, st.st_size > 0, let f = FileHandle(forReadingAtPath: p) else { return }
                defer { try? f.close() }
                guard let d = try? f.read(upToCount: min(500_000, budget)) else { return }
                budget -= d.count; w.read += 1
                // Text of two bytes a letter reads as plain when the empty ones are left out.
                let isWide = d.prefix(400).count { $0 == 0 } > 100
                let low = d.map { $0 >= 65 && $0 <= 90 ? $0 | 32 : $0 }
                var who = names.found(in: low); if isWide { who.formUnion(names.found(in: low.filter { $0 != 0 })) }
                // A list of many programs speaks for none of them.
                if who.count < 4 { for id in who { w.named[id, default: 0] += 1 } }
            }
        }
        w.atWork = atWork.filter { $0.places.contains { $0 == path || $0.hasPrefix(path + "/") } }.map(\.line)
        return w
    }

    static func isSecret(_ path: String, _ name: String) -> Bool {
        let n = name.lowercased(), e = (n as NSString).pathExtension
        if ["p12", "pfx", "jks", "keystore", "ppk", "mobileprovision", "kdbx", "ovpn"].contains(e) || ["credentials", ".netrc", ".pgpass", ".env", "id_rsa", "id_ed25519", "id_ecdsa"].contains(n) || n.hasPrefix(".env.") { return true }
        // Lists of public certificates end the same way.
        guard ["pem", "key", "p8"].contains(e), let f = FileHandle(forReadingAtPath: path) else { return false }
        defer { try? f.close() }
        return (try? f.read(upToCount: 4000))?.range(of: Data("PRIVATE KEY".utf8)) != nil
    }
    private static let workEndings: Set<String> = ["doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "numbers", "psd", "ai", "sketch", "fig", "blend", "drp", "drt", "prproj", "aep", "logicx", "band", "als", "flp", "dwg", "skp", "c4d", "xcodeproj", "unity", "lrcat", "indd", "afphoto", "afdesign", "procreate"]
    static func isWork(_ name: String) -> Bool {
        let n = name.lowercased()
        return workEndings.contains((n as NSString).pathExtension) && !n.contains("pref") && !n.contains("startup")
    }

    /// A program that is running, those that started it, and where it stands.
    public struct AtWork: Sendable {
        public let line: [String], places: Set<String>
        public init(line: [String], places: Set<String>) { self.line = line; self.places = places }

        public static func now() -> [AtWork] {
            var pids = [pid_t](repeating: 0, count: 8192), path: [pid_t: String] = [:], up: [pid_t: pid_t] = [:]
            let bytes = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
            let all = pids.prefix(max(0, Int(bytes)) / MemoryLayout<pid_t>.size).filter { $0 > 0 }
            var own = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
            for p in all {
                if proc_pidpath(p, &own, UInt32(own.count)) > 0 { path[p] = String(cString: own) }
                var i = proc_bsdinfo(); let size = Int32(MemoryLayout<proc_bsdinfo>.size)
                if proc_pidinfo(p, PROC_PIDTBSDINFO, 0, &i, size) == size { up[p] = pid_t(i.pbi_ppid) }
            }
            func text<T>(_ x: T) -> String { withUnsafeBytes(of: x) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) } }
            return all.compactMap { p in
                // macOS itself looks into everything.
                guard let exe = path[p], !["/System/", "/usr/libexec/", "/usr/sbin/", "/sbin/", "/Library/Apple/"].contains(where: exe.hasPrefix) else { return nil }
                var line: [String] = [], x: pid_t? = p
                while let y = x, let e = path[y], line.count < 8 { line.append(e); x = up[y] }
                var places: Set<String> = [exe]
                var v = proc_vnodepathinfo(); let vs = Int32(MemoryLayout<proc_vnodepathinfo>.size)
                if proc_pidinfo(p, PROC_PIDVNODEPATHINFO, 0, &v, vs) == vs { places.insert(text(v.pvi_cdir.vip_path)) }
                let need = proc_pidinfo(p, PROC_PIDLISTFDS, 0, nil, 0)
                if need > 0 {
                    var list = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(need) / MemoryLayout<proc_fdinfo>.size)
                    let got = proc_pidinfo(p, PROC_PIDLISTFDS, 0, &list, need)
                    for fd in list.prefix(max(0, Int(got)) / MemoryLayout<proc_fdinfo>.size) where fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) {
                        var i = vnode_fdinfowithpath(); let size = Int32(MemoryLayout<vnode_fdinfowithpath>.size)
                        if proc_pidfdinfo(p, fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &i, size) == size { places.insert(text(i.pvip.vip_path)) }
                    }
                }
                return AtWork(line: line, places: places)
            }
        }
    }
}

/// The other side. The judge looks for proof that a place belongs to a program; this one is only told which program goes,
/// and looks for anybody who would miss the place. It never learns what the judge's proof was.
extension OriginJudge {
    /// How the programs that stay would be named in files.
    public func namesToLookFor() -> OriginWitness.Names {
        OriginWitness.Names((apps + ghosts.filter { $0.into == nil }).map { o in
            let long = o.own.union(o.borrowed).filter { $0.split(separator: ".").count > 2 && !InnerName.hosts.contains(InnerName.maker($0)) && $0.count > 9 }
            let ids = long.filter { i in !long.contains { $0 != i && i.hasPrefix($0 + ".") } }
            let shown = (o.standing == .ghost ? o.said : o.said.union([o.name])).filter { $0.count > 3 }
            return (o.id, ids + shown.map { "/\($0).app" })
        })
    }

    /// Where macOS writes down which programs asked it for the network or for a right, and how big they are. Such a list is about the program that lies in the place;
    /// it needs nothing there. Only these: what else macOS remembers may be a picture on the desktop or something in the Dock.
    private static let records = ["com.apple.networkextension", "com.apple.universalaccess", "com.apple.universalaccessAuthWarning", "com.apple.settings.storage"]
    static func isRecord(_ path: String) -> Bool {
        let folder = (path as NSString).deletingLastPathComponent, name = (path as NSString).lastPathComponent
        guard folder.hasSuffix("/Library/Preferences") || folder.hasSuffix("/Library/Preferences/ByHost") else { return false }
        // Those of one Mac carry its number: "com.apple.settings.storage.43A1….plist".
        return records.contains { name == $0 + ".plist" || folder.hasSuffix("/ByHost") && name.hasPrefix($0 + ".") && name.hasSuffix(".plist") }
    }

    /// The strongest objection to taking `path` away when the program `going` goes, or nil when nobody speaks up.
    /// `ofPerson`: also speak for the person. Not needed where every piece is looked at on its own: then their work stays and the cache beside it may go.
    public func objection(to path: String, going id: String, seen w: OriginWitness, ofPerson: Bool = true) -> OriginObjection? {
        guard let u = units.first(where: { $0.depth == 0 && $0.path == path }), let a = (apps + ghosts).first(where: { $0.id == id })?.end else { return nil }
        let going = Set([a] + (apps + ghosts).filter { $0.end === a })
        enum Who: Hashable { case owner(Owner), person, somebody, tool(String) }
        var said: [Who: [OriginObjection.Reason: Double]] = [:]
        func add(_ who: Who, _ why: OriginObjection.Reason, _ bits: Double) { said[who, default: [:]][why] = max(said[who]?[why] ?? 0, bits) }
        let lives = { (o: Owner) in [.app, .elsewhere, .unsure, .alive, .fresh].contains(o.standing) && !going.contains(o) }
        let byID = Dictionary((apps + ghosts).map { ($0.id, $0.end) }, uniquingKeysWith: { a, _ in a })

        // Its files name another program, and more often than the one that goes.
        let own = w.named.reduce(0) { $0 + (byID[$1.key].map(going.contains) ?? false ? $1.value : 0) }
        for (i, n) in w.named { if let o = byID[i], lives(o), n > own { add(.owner(o), .named, Weight.said * min(1, 0.4 + Double(n) / Double(max(3, w.read)))) } }

        // Its files carry another one's marks: how often either leaves them on what is certainly its own, this place not counted.
        let all = w.marks.values.reduce(0, +)
        if all > 0 {
            func carries(_ marks: [String: Int], _ m: String) -> Bool { let t = marks.values.reduce(0, +); return t > 0 && Double(marks[m] ?? 0) >= 0.2 * Double(t) }
            let taught = units.filter { $0.depth == 0 && $0 !== u && !$0.unit.marks.isEmpty }.compactMap { n in n.taught.map { ($0.end, n.unit.marks) } }
            func leaves(_ who: (Owner) -> Bool, _ m: String) -> Double { let x = taught.filter { who($0.0) }; return (Double(x.count { carries($0.1, m) }) + 0.25) / (Double(x.count) + 1.5) }
            for (m, n) in w.marks {
                let mine = leaves(going.contains, m)
                for o in Set(taught.filter { carries($0.1, m) }.map(\.0)) where lives(o) {
                    let b = min(7, log2(leaves({ $0 === o }, m) / mine)) * min(1, 0.35 + Double(n) / Double(all))
                    if b > 0 { add(.owner(o), .marked, b) }
                }
            }
        }
        // Two programs may go by one name (Telegram): then the one that goes brought it itself.
        for (g, n) in w.agents where !g.lowercased().hasPrefix("com.apple") && !going.contains(where: { $0.names.contains(InnerName.plain(g)) }) {
            for o in apps where lives(o) && o.names.contains(InnerName.plain(g)) { add(.owner(o), .brought, 6 * min(1, 0.35 + Double(n) / Double(max(1, w.files)))) }
        }

        // Somebody's settings lead here. One that leads to many places says less.
        for n in units where n.depth == 0 && n !== u && !Self.isRecord(n.unit.path) && n.unit.pointsAt.count <= 12 && n.unit.pointsAt.contains(where: { $0 == u.place || $0.hasPrefix(u.place + "/") }) {
            let many = log2(Double(max(1, n.unit.pointsAt.count)))
            if let o = n.taught?.end { if lives(o) { add(.owner(o), .pointedAt, 7 - many) } } else if !n.isNote { add(.somebody, .pointedAt, 4 - many) }
        }

        // A program is at work here: the app it is a part of, or was started by.
        for line in w.atWork {
            let o = line.lazy.compactMap { exe in self.apps.first { $0.path.map { exe.hasPrefix($0 + "/") } ?? false } ?? self.units.first { $0.depth == 0 && $0.taught != nil && exe.hasPrefix($0.path + "/") }?.taught?.end }.first
            if let o { if !going.contains(o) { add(.owner(o), .atWork, 12) } } else {
                let exe = InnerName.plain(line[0])
                if !going.contains(where: { $0.names.contains { $0.count > 4 && exe.contains($0) } }) { add(.tool((line[0] as NSString).lastPathComponent), .atWork, 12) }
            }
        }

        // Parts that go by a living program's name, and programs of the same maker.
        for c in u.unit.parts {
            let n = InnerName.plain((c.name as NSString).deletingPathExtension)
            guard n.count > 3, !InnerName.common.contains(n), !going.contains(where: { $0.names.contains(n) }) else { continue }
            for o in apps where lives(o) && o.names.contains(n) { add(.owner(o), .partNamed, c.isFolder ? 6 : 4) }
        }
        for t in u.unit.signers where !t.contains("/") && going.contains(where: { $0.team == t }) {
            let same = apps.filter { $0.team == t && lives($0) }
            for o in same { add(.owner(o), .sameMaker, 6 - 0.5 * log2(Double(same.count))) }
        }

        if w.isUnreadable { add(.somebody, .unreadable, 10) }
        if ofPerson {
            if !w.secrets.isEmpty { add(.person, .secret, 10) }
            if !w.works.isEmpty { add(.person, .work, 10) }
            if !w.repositories.isEmpty { add(.person, .repository, 10) }
        }
        // The program is gone, yet the place went on changing.
        if a.standing == .ghost {
            let last = units.filter { $0.depth == 0 && $0.taught?.end === a }.compactMap(\.unit.days).flatMap { $0 }.max() ?? 0
            let after = w.days.reduce(0) { $0 + ($1.key > last + 7 ? $1.value : 0) }
            if last > 0, after > 0 { add(.somebody, .aliveAfter, min(8, 3 + log2(Double(after)))) }
        }

        // Such a clone is named after the program it is of, and holds nothing but that. Its files speak of its maker, and so of all the maker's other programs.
        let place = (path as NSString).lastPathComponent, isItself = OriginPlaces.isOwnClone(place) && going.contains { $0.id.lowercased() == (place as NSString).deletingPathExtension.lowercased() }
        if isItself { said = said.compactMapValues { why in why[.atWork].map { [.atWork: $0] } } }

        func name(_ w: Who) -> String { switch w { case .owner(let o): o.id; case .tool(let t): t; case .person: ""; case .somebody: "~" } }
        guard let best = said.map({ ($0.key, $0.value.values.reduce(0, +), $0.value.keys.sorted { $0.rawValue < $1.rawValue }) }).max(by: { ($0.1, name($1.0)) < ($1.1, name($0.0)) }) else { return nil }
        let who: OriginOwner? = switch best.0 { case .owner(let o): OriginOwner(id: o.id, name: o.shown, path: o.path); case .tool(let t): OriginOwner(id: t, name: t, path: nil); default: nil }
        return OriginObjection(who: who, bits: best.1, reasons: best.2)
    }
}
