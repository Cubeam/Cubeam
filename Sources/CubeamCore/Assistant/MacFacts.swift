import Foundation

/// Everything the AI may learn about this Mac, one line at a time: what kind of thing, folder names, sizes and dates.
/// Names of single files and their contents are never in here. The real things stay in `target`, on this Mac.
/// Every letter is paid for by the person, so what helps no answer stays out: safe things go as one sum, the rest by its largest.
public struct MacFacts: Sendable, Equatable {
    public enum Topic: String, CaseIterable, Sendable { case disk, asked, holders, agents, developer, junk, large, apps, copies, map, load }
    public enum Target: Sendable, Equatable {
        /// Told only so that it is known. Nothing can be done with it.
        case nothing
        case items([CleanItem])
        case program(Program)
        case server(Listener)
    }

    public struct Row: Sendable, Equatable, Identifiable {
        /// The short name the AI uses to point at it. Cubeam gives it, so a made-up one leads nowhere.
        public let id: String
        public let topic: Topic
        /// For the person: the same facts in their own language.
        public let label: Phrase
        public let place: String?
        public let size: Int64?
        /// Memory is counted in powers of two.
        public var isMemory = false
        public let used: Date?
        public let target: Target
        let says: [String]

        /// What was agreed to be sent. Figures may change until the next question, names may not.
        public var consent: String { [topic.rawValue, label.text(in: .en), place ?? ""].joined(separator: "\u{1F}") }
        /// Exactly this goes out. Names stand in quotes, so that none can pass for something else.
        public var text: String { id + ": " + says.filter { !$0.isEmpty }.joined(separator: ", ") }
    }

    public var rows: [Row] = []
    public init() {}
    public init(rows: [Row]) { self.rows = rows }

    public func row(_ id: String) -> Row? { rows.first { $0.id == id } }

    // MARK: Collecting

    public struct Source: Sendable {
        /// What is asked: things it names are told about, however small they are.
        public var question = ""
        public var disk: DiskSpace?
        public var diary = DiskDiary()
        public var forecast = DiskHistory.Forecast.steady
        public var agents: [CleanItem] = [], developer: [CleanItem] = [], junk: [CleanItem] = [], large: [CleanItem] = []
        public var apps: [InstalledApp] = []
        /// Inner names of the apps that are open. Those are in use, so they are told of only when the question names them.
        public var running: Set<String> = []
        /// Only if the person has already looked at them: finding copies takes a while.
        public var copies: (sets: Int, extra: Int64)?
        public var map: DiskMap?
        public var load: Load?
        public var home: URL
        public init(home: URL) { self.home = home }
    }

    /// How the Mac is doing right now, asked only for questions about that.
    public struct Load: Sendable {
        public var vitals: Vitals
        /// The names of programs as the rest of Cubeam says them.
        public var name: @Sendable (Program) -> String
        public init(_ vitals: Vitals, name: @escaping @Sendable (Program) -> String) { self.vitals = vitals; self.name = name }
    }

    /// More lines cost more and help little: the rest goes as one.
    static let most = (look: 4, holders: 8, apps: 8, asked: 5)

    public init(_ s: Source, now: Date = .now, isFolder: (URL) -> Bool = MacFacts.isFolder) {
        let home = s.home.path
        func unused(_ d: Date?) -> String {
            guard let d, d > Date(timeIntervalSince1970: 86_400) else { return "" }
            return "unused \(max(0, Int(now.timeIntervalSince(d) / 86_400))) days"
        }
        func sum(_ items: [CleanItem]) -> Int64 { Finding.sum(items) }

        // What grew is told only to a question it bears on, or it turns up in every answer.
        let tellsGrowth = s.question.isEmpty || Wish.isAboutGrowth(s.question)
        if let d = s.disk {
            var says = ["\(Self.gb(d.free)) free of \(Self.gb(d.total))", "the Mac should keep \(Self.gb(RoomGoal.reserve(of: d.total))) of it for itself"]
            if tellsGrowth, let p = s.forecast.pace { says.append(p.isWhole ? "\(Self.gb(p.bytes)) taken up in the last \(p.days) days" : "\(Self.gb(p.perDay)) taken up on an ordinary day") }
            if !tellsGrowth {} else if case .fills(let days, _) = s.forecast { says.append("at this pace full in about \(days) days") } else if s.forecast.pace != nil { says.append("too early to say when it is full") }
            rows.append(Row(id: "disk", topic: .disk, label: "Diskdagi böş joy", place: nil, size: d.free, used: nil, target: .nothing, says: says))
        }

        /// One thing by itself. Of a single file only the kind and the folder are told.
        func row(_ i: CleanItem, _ topic: Topic, _ id: String) -> Row {
            let label: Phrase, place: String?, what: [String], why = i.note.withoutNames
            switch i.kind {
            case .buildCache(let w):
                let name = Self.tidy(i.name), of = Self.tidy("\(i.group.key)/\(w.lastPathComponent)")
                (label, place, what) = (.plain(name), of, ["build cache \(Self.quoted(name)) in git worktree \(Self.quoted(of))"])
            case .worktree:
                let name = Self.tidy(i.name), of = Self.tidy(i.group.key)
                (label, place, what) = (.plain(name), of, ["git worktree \(Self.quoted(name)) of \(Self.quoted(of))"])
            // A folder of builds stands on the list of large files as one thing, and one file it is not.
            case .largeFile where i.group == LargeFileScanner.builds && isFolder(i.url):
                let folder = Self.folder(i.url, home: home)
                (label, place, what) = (.plain(folder), nil, ["folder \(Self.quoted(folder)) with all in it", Self.tidy(i.group.text(in: .en))])
            case .largeFile, .copy:
                let type = Self.type(i.url), folder = Self.folder(i.url.deletingLastPathComponent(), home: home)
                (label, place, what) = (type.isEmpty ? "Bitta fayl" : "\(".\(type)") fayl", folder, ["one \(type.isEmpty ? "" : ".\(type) ")file in \(Self.quoted(folder))"])
            default:
                // Simulators, Docker and the fixed list of caches carry names made by tools, not by the person; anything else may be a single file.
                let kind = Self.tidy(i.group.text(in: .en)), isNamed = switch i.kind { case .simulator, .tool, .pieces, .trace: true; default: isFolder(i.url) }
                // Named by Cubeam after a program, a project folder or a model. Where the row is a single file, that file's own name is cut off.
                let name = Self.tidy(isNamed ? i.name : i.kind == .agent ? Self.without(i.url.lastPathComponent, in: i.name) : "")
                (label, place, what) = (name.isEmpty ? "Bitta fayl" : .plain(name), Self.tidy(i.group.text), [topic == .agents ? "left by AI agents: \(kind)" : kind, name.isEmpty ? "" : Self.quoted(name)])
            }
            // Told of, because they may ask about it. Pointed at it cannot be.
            if Backups.holds(i) { return Row(id: id, topic: topic, label: label, place: place, size: i.size, used: i.lastUsed, target: .nothing, says: what + [Self.gb(i.size), "a backup", "cannot be pointed at"]) }
            if let inside = i.inside { return Row(id: id, topic: topic, label: label, place: place, size: i.size, used: i.lastUsed, target: .nothing, says: what + [Self.gb(i.size), Self.tidy(inside.words.text(in: .en)), "cannot be pointed at"]) }
            return Row(id: id, topic: topic, label: label, place: place, size: i.size, used: i.lastUsed, target: .items([i]),
                       says: what + [Self.gb(i.size), unused(i.lastUsed), i.verdict == .safe ? "safe" : "look", why, i.skipsTrash ? "no trash" : ""])
        }
        func row(_ a: InstalledApp, _ topic: Topic, _ id: String) -> Row {
            let name = Self.tidy(a.app.name), isKept = Backups.holds(a)
            return Row(id: id, topic: topic, label: .plain(name), place: nil, size: a.total, used: a.app.lastUsed, target: isKept ? .nothing : .items(a.parts),
                       says: [a.isGone ? "what the removed app \(Self.quoted(name)) left" : "app \(Self.quoted(name)) with its data", Self.gb(a.total), unused(a.opened ?? a.app.lastUsed), isKept ? "holds a backup, cannot be pointed at" : "look"])
        }

        // A copy of a phone is for the person to decide about, so no plan can point at one.
        let large = s.large.filter { Reason.of($0) != .phones }
        // What the question calls by name comes first.
        var told: Set<String> = []
        if !s.question.isEmpty {
            let index = SearchIndex(items: s.agents + s.developer + s.junk + large, apps: s.apps, home: s.home), query = index.query(s.question)
            let isNaming = query.parts.contains { if case .text = $0.rule { true } else { false } }
            for hit in (isNaming ? index.search(query) : []).filter({ $0.isNamed && $0.item.verdict != .blocked && $0.item.kind.isTold }).prefix(Self.most.asked) {
                told.insert(hit.id)
                rows.append(hit.app.map { row($0, .asked, "n\(told.count)") } ?? row(hit.item, .asked, "n\(told.count)"))
            }
        }

        holders(s, home, now, isFolder, tellsGrowth)

        /// What may go without a thought is one sum. Of what needs a look the largest are named and the rest is one more sum.
        func list(_ topic: Topic, _ mark: String, _ about: String, _ items: [CleanItem]) {
            let open = items.filter { $0.verdict != .blocked && $0.size > 0 && !told.contains($0.id) && !Backups.holds($0) }.sorted { $0.size > $1.size }
            let safe = open.filter { $0.verdict == .safe }, look = open.filter { $0.verdict == .review }
            if !safe.isEmpty {
                rows.append(Row(id: "\(mark)_safe", topic: topic, label: "Bexatar tozalanadigani", place: nil, size: sum(safe), used: nil, target: .items(safe), says: [about, "\(safe.count) together", Self.gb(sum(safe)), "safe"]))
            }
            for (n, i) in look.prefix(Self.most.look).enumerated() { rows.append(row(i, topic, "\(mark)\(n + 1)")) }
            let rest = Array(look.dropFirst(Self.most.look))
            if !rest.isEmpty {
                rows.append(Row(id: "\(mark)_rest", topic: topic, label: "Qolgani, körib çiqiladi", place: nil, size: sum(rest), used: nil, target: .items(rest), says: [about, "\(rest.count) smaller ones", Self.gb(sum(rest)), "look"]))
            }
        }
        list(.agents, "w", "left by AI agents", s.agents)
        list(.developer, "d", "developer tools' data", s.developer)
        list(.junk, "j", "temporary files and logs of apps", s.junk)
        list(.large, "f", "large files", large)

        // The largest, and those nobody opens.
        let open = Set(s.running.map { $0.lowercased() })
        let apps = s.apps.filter { !open.contains($0.bundleID.lowercased()) && !told.contains($0.id) }.sorted { $0.total > $1.total }
        let idle = apps.filter { Reason.of($0, now: now) != nil }.prefix(Self.most.apps - 3), named = apps.filter { a in idle.contains { $0.id == a.id } || apps.prefix(3).contains { $0.id == a.id } }
        for (n, a) in named.enumerated() { rows.append(row(a, .apps, "a\(n + 1)")) }
        if apps.count > named.count {
            let size = apps.reduce(0) { $0 + $1.total } - named.reduce(0) { $0 + $1.total }
            rows.append(Row(id: "a_rest", topic: .apps, label: "Qolgan ilovalar", place: nil, size: size, used: nil, target: .nothing, says: ["\(apps.count - named.count) more apps", Self.gb(size), "cannot be pointed at"]))
        }

        if let c = s.copies, c.sets > 0 {
            rows.append(Row(id: "copies_total", topic: .copies, label: "Bir neça marta saqlangan fayllar", place: nil, size: c.extra, used: nil, target: .nothing, says: ["\(c.sets) files saved more than once", "\(Self.gb(c.extra)) too much"]))
        }
        if let l = s.load { rows += Self.load(l, now: now) }
    }

    /// Who holds the disk and who grew, from the diary. Without one, the folders of the map.
    private mutating func holders(_ s: Source, _ home: String, _ now: Date, _ isFolder: (URL) -> Bool, _ tellsGrowth: Bool) {
        let owners = s.diary.owners.filter { $0.size >= 500_000_000 && $0.owner != .small && $0.owner != .shared }
        let grown = !tellsGrowth ? [:] : Dictionary(DiskDiary.sums(s.diary.measured(last: 7, today: DiskHistory.day(now))).map { ($0.owner, $0.net) }, uniquingKeysWith: { a, _ in a })
        let growers = Set(owners.filter { (grown[$0.owner] ?? 0) >= 1_000_000_000 }.sorted { grown[$0.owner]! > grown[$1.owner]! }.prefix(4).map(\.owner))
        for (n, o) in owners.enumerated().filter({ $0.offset < Self.most.holders || growers.contains($0.element.owner) }).map(\.element).enumerated() {
            let label: Phrase, name: String
            switch o.owner {
            case .program(let p): (label, name) = (.plain(Self.tidy(p)), Self.quoted(Self.tidy(p)))
            case .place(let path):
                let url = URL(filePath: path.hasPrefix("~") ? home + path.dropFirst() : path), folder = Self.folder(url, home: home)
                // One large file in the home folder can be an owner too, and its name stays here.
                guard isFolder(url) else { continue }
                (label, name) = (.plain(folder), "\(Backups.holds(url.path) ? "backup folder" : "folder") " + Self.quoted(folder))
            case .worktrees: (label, name) = ("Loyiha nusxalari", "git worktrees of AI agents")
            case .backups: (label, name) = ("iPhone nusxalari", "iPhone backups")
            case .photos: (label, name) = ("Fotolar", "Photos library")
            case .mail: (label, name) = (.plain("Mail"), "Mail")
            case .messages: (label, name) = (.plain("Messages"), "Messages")
            case .trash: (label, name) = ("Savat", "the Trash")
            case .temporary: (label, name) = ("Vaqtinça fayllar", "temporary files outside the home folder")
            case .swap: (label, name) = ("Xotiraga siğmagani", "memory swapped to the disk")
            case .system, .shared, .small, .unknown: (label, name) = ("macOS va boşqalar", "macOS and what cannot be read")
            }
            let more = grown[o.owner] ?? 0
            rows.append(Row(id: "h\(n + 1)", topic: .holders, label: label, place: nil, size: o.size, used: nil, target: .nothing, says: [name + " holds \(Self.gb(o.size))", abs(more) >= 200_000_000 ? "\(more > 0 ? "+" : "−")\(Self.gb(abs(more))) in 7 days" : ""]))
        }
        guard owners.isEmpty, let map = s.map else { return }
        var folders: [(name: String, size: Int64)] = []
        for top in map.root.children where top.kind == .home || top.kind == .folder {
            for f in top.kind == .home ? top.children : [top] where f.canOpen { folders.append((Self.folder(URL(filePath: f.path), home: home), f.size)) }
        }
        for (n, f) in folders.sorted(by: { $0.size > $1.size }).prefix(Self.most.holders).enumerated() where f.size > 500_000_000 {
            rows.append(Row(id: "m\(n + 1)", topic: .map, label: .plain(f.name), place: nil, size: f.size, used: nil, target: .nothing, says: ["folder \(Self.quoted(f.name)) holds \(Self.gb(f.size))"]))
        }
    }

    private static func load(_ l: Load, now: Date) -> [Row] {
        let v = l.vitals, m = v.memory
        var out: [Row] = []
        let verdict = switch v.diagnosis.cause {
        case .fine: "nothing stands out"
        case .memory: "memory is short"
        case .heat: "hot, so it slowed itself down"
        case .disk: "the disk is nearly full"
        case .processor: "the processor is busy"
        case .housekeeping: "macOS is doing work that ends by itself"
        case .lowPower: "low power mode is on"
        case .filling(let days, _): "at this pace the disk is full in about \(days) days"
        }
        var says = ["this Mac now: \(verdict)", "processor \(Int((v.signs.load * 100).rounded()))%", "memory \(memory(m.used)) of \(memory(m.total)) used, \(memory(m.swap)) moved to disk, pressure \(m.pressure == .calm ? "normal" : m.pressure == .tight ? "high" : "critical")"]
        if let chip = v.sensors.chip { says.append("chip \(Int(chip.rounded()))°") }
        if let b = v.battery { says.append("battery \(b.charge)%\(b.isPluggedIn ? ", plugged in" : "")") }
        if let booted = v.booted { says.append("on for \(max(0, Int(now.timeIntervalSince(booted) / 86_400))) days") }
        out.append(Row(id: "load", topic: .load, label: "Protsessor, xotira va batareya holati", place: nil, size: nil, used: nil, target: .nothing, says: says))

        // Whoever weighs most by memory, and whoever keeps the processor busiest.
        var seen: Set<Running.ID> = []
        let heavy = (v.programs.sorted { $0.memory > $1.memory }.prefix(6) + v.programs.sorted { $0.cpu > $1.cpu }.prefix(3)).filter { seen.insert($0.id).inserted }
        for (n, p) in heavy.enumerated() {
            let name = tidy(l.name(p)), canQuit = p.canBeAskedToQuit, cores = (p.cpu * 10).rounded() / 10
            var row = Row(id: "p\(n + 1)", topic: .load, label: .plain(name), place: nil, size: p.memory, used: nil, target: canQuit ? .program(p) : .nothing,
                          says: ["\(p.isSystem ? "part of macOS" : "program") \(quoted(name))", "memory \(memory(p.memory))", cores > 0 ? "\(cores) cores" : "", canQuit ? "can quit" : ""])
            row.isMemory = true
            out.append(row)
        }
        for (n, s) in Diagnosis.forgotten(v.listeners, now: now).sorted(by: { $0.memory > $1.memory }).prefix(4).enumerated() {
            let name = tidy(s.tool == .other ? s.name : s.tool.title), project = s.project.map { tidy($0) }
            var row = Row(id: "s\(n + 1)", topic: .load, label: .plain(name), place: project, size: s.memory, used: s.started, target: .server(s),
                          says: ["local server \(quoted(name))\(project.map { " of \(quoted($0))" } ?? "")", "memory \(memory(s.memory))", "nobody used it for \(max(0, Int(now.timeIntervalSince(s.started) / 86_400))) days"])
            row.isMemory = true
            out.append(row)
        }
        return out
    }

    // MARK: Words

    /// "Claude Code 2.1.310" is "Claude Code" when the file is called "2.1.310".
    private static func without(_ file: String, in name: String) -> String {
        name.hasSuffix(file) ? name.dropLast(file.count).trimmingCharacters(in: CharacterSet(charactersIn: " /")) : name
    }
    private static func rounded(_ v: Double) -> String { JSON.number(v >= 10 ? v.rounded() : (v * 10).rounded() / 10).text }
    private static func gb(_ bytes: Int64) -> String { bytes < 1_000_000_000 ? "\(bytes / 1_000_000) MB" : "\(rounded(Double(bytes) / 1e9)) GB" }
    private static func memory(_ bytes: Int64) -> String { bytes < 1 << 30 ? "\(bytes >> 20) MB" : "\(rounded(Double(bytes) / 1_073_741_824)) GB" }
    /// A quotation mark inside a name is marked as belonging to it.
    static func quoted(_ s: String) -> String { JSON.string(s).text }

    /// A name can hold anything, even text meant to look like something else. One line of visible letters, not too long.
    static func tidy(_ s: String, limit: Int = 80) -> String {
        let seen = s.precomposedStringWithCanonicalMapping.unicodeScalars.map { u -> Unicode.Scalar in
            switch u.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator, .privateUse, .surrogate, .unassigned: " "
            default: u
            }
        }
        let line = String(String.UnicodeScalarView(seen)).split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        return line.count > limit ? line.prefix(limit - 1) + "…" : line
    }
    /// Without the person's own name, which is the name of their home folder, and without the middle of a long path.
    static func folder(_ url: URL, home: String) -> String {
        let path = url.path
        var parts = path == home ? ["~"] : path.hasPrefix(home + "/") ? ["~"] + path.dropFirst(home.count + 1).split(separator: "/").map(String.init) : [""] + path.split(separator: "/").map(String.init)
        if parts.count > 5 { parts = parts.prefix(3) + ["…"] + parts.suffix(1) }
        return tidy(parts.joined(separator: "/"), limit: 120)
    }
    /// Only endings that are plainly a type: after the last dot of "Shartnoma v2.Akmal bilan" stands a name.
    static func type(_ url: URL) -> String {
        let e = url.pathExtension.lowercased()
        return e.count <= 14 && e.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) } ? e : ""
    }
    public static func isFolder(_ url: URL) -> Bool {
        var st = stat()
        return lstat(url.path, &st) == 0 && (st.st_mode & S_IFMT) == S_IFDIR
    }

    /// Which half of the facts a question needs. Both when it does not say.
    public static func scope(of question: String) -> (space: Bool, load: Bool) {
        let words = SmartQuery.fold(question).split { !$0.isLetter }.map(String.init)
        func has(_ starts: [String], _ whole: Set<String> = []) -> Bool { words.contains { w in whole.contains(w) || starts.contains { w.hasPrefix($0) } } }
        let load = has(["sekin", "qizi", "qizib", "osil", "batare", "quvvat", "tezla", "tezroq", "protsessor", "operativ", "ventilyator", "shovqin",
                        "medlen", "tormoz", "gree", "goryac", "batar", "zavis", "protses", "bistre", "uskor", "shumit", "zaryad",
                        "slow", "heat", "batter", "freez", "stuck", "faster", "speed", "beachball", "overheat"] + SmartQuery.stuck, ["lag", "lags", "hot", "fan", "fans", "ram", "cpu", "swap"])
        let space = has(["joy", "disk", "toz", "supur", "och", "olib", "fayl", "worktree", "papka", "ilova", "kesh", "katta", "eski", "video", "rasm",
                         "mest", "ocis", "udal", "papk", "prilojen", "kes", "star", "bols", "foto",
                         "space", "clean", "delet", "remov", "stor", "file", "folder", "app", "cache", "old", "large", "big", "photo"], ["gb", "gigabayt", "free"])
        return (space || !load, load)
    }
}

extension Program {
    /// An app with a window of its own that ⌘Q would close. Never a part of macOS, a developer's tool in the middle of its work, or Cubeam.
    public var canBeAskedToQuit: Bool { !isSystem && !holdsWork && bundle.hasSuffix(".app") && !isOwn }
    /// This app, whatever its file is called: an update leaves it the name it had, and anybody may give it another.
    var isOwn: Bool {
        let name = (bundle as NSString).lastPathComponent
        return name.hasPrefix("Cubeam") || name.hasPrefix(OldName.app) || Bundle(path: bundle)?.bundleIdentifier.map(OwnID.isOwn) == true
    }
}

private extension CleanItem.Kind {
    /// What an app left behind is told together with the app.
    var isTold: Bool { if case .trace = self { false } else { true } }
}

extension Phrase {
    /// In English, figures kept, names of files and branches left out.
    var withoutNames: String { isPlain ? "" : withNamesHidden.text(in: .en) }
}
