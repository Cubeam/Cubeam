import CoreServices
import Foundation
import Security

/// Reads the facts. Only looks: nothing is opened for writing, and nothing in the person's own folders is touched.
public struct OriginReader: Sendable {
    let workspace: Workspace
    let isLive: Bool
    /// Files looked at in one unit. Marks repeat, so more would say the same.
    let limit: Int
    /// Somebody is waiting for it. Otherwise it keeps out of the way of whatever else is going on.
    let isWaitedFor: Bool
    private var width: Int { isWaitedFor ? 4 : 2 }
    private var priority: TaskPriority { isWaitedFor ? .userInitiated : .utility }
    /// Without it the containers of other apps are known by their names only.
    let fullAccess: Bool
    /// Told after each step, to see where the time goes.
    let step: @Sendable (String) -> Void
    /// Told each place it comes to.
    let note: @Sendable (String) -> Void
    public init(_ workspace: Workspace, isLive: Bool = false, limit: Int = 240, isWaitedFor: Bool = true, fullAccess: Bool = true, note: @escaping @Sendable (String) -> Void = { _ in }, step: @escaping @Sendable (String) -> Void = { _ in }) { self.workspace = workspace; self.isLive = isLive; self.limit = limit; self.isWaitedFor = isWaitedFor; self.fullAccess = fullAccess; self.note = note; self.step = step }

    public func read() async throws -> OriginFacts { try await read(after: nil).facts }

    /// Reads everything, or, when there is a memory of an earlier reading, only what changed since then.
    /// `births`: who was seen making new things since.
    public func read(after old: OriginMemory?, births: OriginBirths.Seen = [:]) async throws -> OriginMemory {
        var new = OriginMemory(), facts = OriginFacts()
        let roots = [workspace.home.path] + (isLive ? ["/Library", "/Users/Shared", "/private/var/folders"] : [])
        new.fullAccess = fullAccess; new.event = FileEvents.now; new.disk = FileEvents.disk(of: workspace.home.path)
        facts.home = workspace.home.path
        facts.system = ProcessInfo.processInfo.operatingSystemVersionString
        // A new macOS brings new marks and new names of its own, so it is a new beginning.
        var before = old.flatMap { $0.form == OriginMemory.form && $0.disk == new.disk && $0.facts.system == facts.system && $0.facts.home == facts.home && $0.fullAccess == fullAccess ? $0 : nil }
        var changed: Set<String> = []
        if let b = before { if let c = FileEvents.folders(under: roots, since: b.event) { changed = c } else { before = nil } }
        new.work.isWhole = before == nil; new.work.changes = changed.count; new.whole = before?.whole ?? .now
        step("changes")
        let receipts = Packages.stamp()
        let packages = !isLive ? Packages() : before.flatMap { $0.packages.stamp == receipts ? $0.packages : nil } ?? Packages.read(stamp: receipts), now = OpenPrograms.read(), reader = self
        new.seenOpen = (old?.seenOpen ?? [:]).filter { FileManager.default.fileExists(atPath: $0.key) }.merging(births) { $0.merging($1, uniquingKeysWith: +) }
        let open = now.merging(new.seenOpen.mapValues { Set($0.keys) }) { $0.union($1) }
        new.packages = packages
        step("packages and open files")

        let apps = Self.apps(in: workspace), stamps = Dictionary(apps.map { ($0.path, Self.stamp($0)) }, uniquingKeysWith: { a, _ in a })
        let kept = Dictionary((before?.facts.programs ?? []).compactMap { p in p.path.flatMap { stamps[$0] != nil && stamps[$0] == before!.stamps[$0] ? ($0, p) : nil } }, uniquingKeysWith: { a, _ in a })
        var programs = try await concurrentMap(apps, limit: width, priority: priority) { kept[$0.path] ?? ProgramReader.read($0, packages: packages) }
        let bundles = programs.compactMap(\.path)
        new.stamps = stamps; new.work.apps = apps.count - kept.count
        step("programs")

        // A unit is read again when something in it changed, and all are when an app came or went: small files name apps by their place.
        let jobs = jobs(), sameApps = Set(before?.stamps.keys.map { $0 } ?? []) == Set(stamps.keys)
        let touched = Touched(changed)
        let guarded = fullAccess ? [] : OriginPlaces.guarded(in: workspace)
        let known = Dictionary((before?.facts.units ?? []).map { ($0.path, $0) }, uniquingKeysWith: { a, _ in a }), treasure = before?.facts.treasure ?? [:]
        let results = try await concurrentMap(jobs, limit: width, priority: priority) { url, place -> (OriginFacts.Unit, [String: String], Bool) in
            reader.note(url.path)
            let u = known[url.path]
            if let u, touched.spares(u), sameApps || u.gone.isEmpty && u.speaksOf.isEmpty { return (reader.reopened(u, open), treasure[u.path] ?? [:], false) }
            let depth = ["Application Support", "Caches", "Logs", ".config", "Shared", "Library", "Shared library"].contains(place.folder) ? 2 : place.folder == "home" ? 1 : 0
            if guarded.contains(where: url.path.hasPrefix) { return (reader.unit(url, depth: 0, packages: packages, open: open, bundles: bundles, only: 0), [:], true) }
            // What macOS keeps for itself is known by its name, and looking into its containers is what takes longest.
            if OriginPlaces.isOfMac(url.lastPathComponent) { return (reader.unit(url, depth: 0, packages: packages, open: open, bundles: bundles, only: 1), [:], true) }
            let n = reader.unit(url, depth: depth, packages: packages, open: open, bundles: bundles, before: sameApps ? u : nil, touched: touched)
            guard n.isFolder else { return (n, [:], true) }
            // What was there before is known; only the folders that changed can hold something new.
            guard u != nil else { return (n, Treasure.find(in: url.path), true) }
            var held = (treasure[url.path] ?? [:]).filter { FileManager.default.fileExists(atPath: $0.key == "." ? url.path : url.path + "/" + $0.key) }
            for f in touched.folders(in: url.path) where held.count < 100 && !f.dropFirst(url.path.count).split(separator: "/").contains(where: { HandMade.passedOver.contains(String($0)) }) { for (k, v) in Treasure.find(in: f, levels: 0, isTop: f == url.path) { held[k == "." ? (f == url.path ? "." : String(f.dropFirst(url.path.count + 1))) : (f == url.path ? k : f.dropFirst(url.path.count + 1) + "/" + k)] = v } }
            return (n, held, true)
        }
        for (u, held, isNew) in results {
            facts.units.append(u)
            if !held.isEmpty { facts.treasure[u.path] = held }
            if isNew { new.work.units += 1 }
        }
        step("units")

        var names: Set<String> = [], older: Set<String> = []
        func gather(_ u: OriginFacts.Unit, _ into: inout Set<String>) { into.insert(u.name); for p in u.parts { gather(p, &into) } }
        for u in facts.units { gather(u, &names) }
        for u in before?.facts.units ?? [] { gather(u, &older) }
        // Searching all code for a few new names is dear, so they wait for the next whole reading; an app that is new is searched at once.
        let allNames = names
        new.waiting = (before?.waiting ?? []).union(before == nil ? [] : names.subtracting(older)).intersection(names); new.work.names = new.waiting.count
        let spoken = try await concurrentMap(programs, limit: width, priority: priority) { p -> (Set<String>, Set<String>) in
            guard let path = p.path else { return ([], []) }
            return kept[path].map { ($0.spoken, $0.words) } ?? SpokenNames.read(URL(filePath: path), known: allNames)
        }
        step("words in the code")
        for n in programs.indices { (programs[n].spoken, programs[n].words) = spoken[n] }
        facts.programs = programs
        facts.remember(old?.facts)
        if isLive {
            facts.ofSystem = before?.facts.ofSystem ?? Surroundings.system()
            (facts.tools, facts.lostTools) = Surroundings.tools(home: workspace.home)
        }
        facts.shell = Surroundings.shell(home: workspace.home)
        let own = Set(programs.flatMap(\.ids))
        facts.elsewhere = before?.facts.elsewhere.filter { !own.contains($0.key) && FileManager.default.fileExists(atPath: $0.value) } ?? [:]
        for name in before == nil ? names : names.subtracting(older) { if let id = Surroundings.innerName(name), !own.contains(id.lowercased()), let place = Surroundings.place(of: id) { facts.elsewhere[id.lowercased()] = place } }
        // One that was only moved is not gone.
        for d in facts.departed ?? [] { if let place = Surroundings.place(of: d.program.id), !place.contains("/.Trash") { facts.elsewhere[d.program.id] = place } }
        if isLive {
            let here = Set(bundles)
            func places(_ u: OriginFacts.Unit) -> [String] { (u.runsFrom.count == 1 ? Array(u.runsFrom.keys) : []) + u.parts.flatMap(places) }
            facts.moved = Set(facts.units.flatMap(places) + (facts.departed ?? []).compactMap(\.program.path)).filter { !here.contains($0) && OwnCode.isAnywhere($0) }
        }
        new.facts = facts
        step("surroundings")
        return new
    }

    private func jobs() -> [(URL, OriginPlaces.Place)] {
        var jobs: [(URL, OriginPlaces.Place)] = []
        for place in OriginPlaces.all(in: workspace, isLive: isLive) {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: place.url.path)) ?? [] {
                if place.isHidden, !name.hasPrefix(".") || OriginPlaces.ofPerson.contains(name) { continue }
                if place.folder == "Library", OriginPlaces.ofSystem.contains(name) || name.hasPrefix("com.apple.") { continue }
                if place.folder == "Shared library", OriginPlaces.ofSharedSystem.contains(name) || name.hasPrefix("com.apple.") { continue }
                if place.folder == "Recent", name.hasPrefix("com.apple.") { continue }
                if ["ByHost", "DiagnosticReports", ".DS_Store", ".localized", ".GlobalPreferences.plist", "Retired"].contains(name) { continue }
                if place.folder == "X", !OriginPlaces.isOwnClone(name) { continue }
                // Named after nobody: by the thousand, and macOS clears them away itself.
                if place.folder == "T", !name.contains(".") || name.wholeMatch(of: /[a-z]{2,8}\.[A-Za-z0-9_\-]+\.[A-Za-z0-9_.\-]+/) == nil || name.contains(/[0-9A-F]{8}-[0-9A-F]{4}-/) { continue }
                jobs.append((place.url.appending(path: name), place))
            }
        }
        return jobs
    }

    /// An app that was updated has another signature.
    private static func stamp(_ app: URL) -> String {
        ["Contents/Info.plist", "Contents/_CodeSignature/CodeResources", "Contents/MacOS"].map { part in
            var st = stat()
            return stat(app.path + "/" + part, &st) == 0 ? "\(st.st_mtimespec.tv_sec).\(st.st_size).\(st.st_ino)" : "-"
        }.joined(separator: "|")
    }
    private func reopened(_ u: OriginFacts.Unit, _ open: [String: Set<String>]) -> OriginFacts.Unit {
        var u = u; u.openBy = open[u.path] ?? []; u.parts = u.parts.map { reopened($0, open) }; return u
    }

    /// Every app a person could have put here, also those a vendor keeps in folders of its own.
    static func apps(in w: Workspace) -> [URL] {
        var found: [URL] = []
        func look(_ folder: URL, _ depth: Int) {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
                let url = folder.appending(path: name)
                var st = stat()
                guard lstat(url.path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR else { continue }
                if url.pathExtension == "app" { found.append(url) } else if depth < 4, url.pathExtension.isEmpty || url.pathExtension == "localized" { look(url, depth + 1) }
            }
        }
        w.applicationFolders.forEach { look($0, 0) }
        return found
    }

    /// "LastPlatformDir=/Applications/Firefox.app/Contents/Resources".
    static func lastBy(_ profile: String) -> String? {
        guard let text = try? String(contentsOfFile: profile + "/compatibility.ini", encoding: .utf8) else { return nil }
        return text.split(whereSeparator: \.isNewline).lazy.compactMap { l -> String? in
            guard l.hasPrefix("LastPlatformDir="), let end = l.range(of: ".app/Contents/") else { return nil }
            return String(l[l.index(l.startIndex, offsetBy: 16)..<end.lowerBound]) + ".app"
        }.first
    }

    func unit(_ url: URL, depth: Int, packages: Packages, open: [String: Set<String>], bundles: [String], before: OriginFacts.Unit? = nil, touched: Touched? = nil, only: Int? = nil) -> OriginFacts.Unit {
        var u = OriginFacts.Unit(path: url.path), st = stat()
        guard lstat(url.path, &st) == 0 else { return u }
        u.isFolder = st.st_mode & S_IFMT == S_IFDIR
        u.born = Date(timeIntervalSince1970: Double(st.st_birthtimespec.tv_sec)); u.changed = Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec))
        if st.st_mode & S_IFMT == S_IFLNK { u.leadsTo.insert(Workspace.real(url).path) }
        // Nearest first, so that a unit of a million files still shows what stands at its top.
        var queue: [(String, Int)] = [(url.path, 0)], next = 0, small = 0, signed = 0, children: [String] = []
        while next < queue.count, u.looked < only ?? limit {
            let (path, level) = queue[next]; next += 1
            guard lstat(path, &st) == 0 else { continue }
            u.looked += 1
            if let mark = Marks.origin(path) { u.marks[mark, default: 0] += 1 }
            if let agent = Marks.agent(path) { u.agents[agent, default: 0] += 1 }
            u.days.insert(st.st_mtimespec.tv_sec / 86_400)
            if u.births.count < 80 { u.births.insert(st.st_birthtimespec.tv_sec / 60) }
            if u.changes.count < 80 { u.changes.insert(st.st_mtimespec.tv_sec / 60) }
            switch st.st_mode & S_IFMT {
            case S_IFDIR:
                let names = ((try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []).filter { $0 != ".DS_Store" }
                if level == 0 { children = names; if names.contains("compatibility.ini"), InnerData.isGeckoPlace(path) { u.lastBy = Self.lastBy(path) } }
                let ending = (path as NSString).pathExtension
                if signed < 6, ["app", "framework", "bundle", "appex", "xpc", "plugin", "driver", "systemextension"].contains(ending) {
                    if let s = Signature.read(URL(filePath: path)) { u.signers.formUnion(s.marks); signed += 1 }
                    if ending != "bundle" { continue }
                }
                // A part of its own is read on its own below; here only its top is needed.
                if level < 5 { queue += names.prefix(level == 0 ? 400 : 60).map { (path + "/" + $0, level + 1) } }
            case S_IFREG:
                let ending = (path as NSString).pathExtension.lowercased()
                if signed < 6, st.st_mode & 0o111 != 0 || ending == "dylib", st.st_size > 4096, Marks.isProgram(path), let s = Signature.read(URL(filePath: path)) {
                    u.signers.formUnion(s.marks); signed += 1
                    u.masters.formUnion(s.masters)
                }
                if small < 16, level < 3, st.st_size < 200_000, ["plist", "json", "ini", "conf", "xml", "toml", "yml", "yaml", ""].contains(ending) {
                    small += 1
                    let said = SmallFile.read(path, bundles: bundles, home: workspace.home.path)
                    u.speaksOf.formUnion(said.names); u.gone.formUnion(said.gone); u.pointsAt.formUnion(said.places.prefix(max(0, 40 - u.pointsAt.count)))
                    if level == 0 { u.leadsTo.formUnion(said.programs) }
                }
            default: break
            }
        }
        let up = (url.path as NSString).deletingLastPathComponent, store = workspace.home.path + "/Library/Application Support"
        if u.isFolder, only == nil, up == store || (up as NSString).deletingLastPathComponent == store { u.runsFrom = OwnCode.read(url.path) }
        u.lost = u.leadsTo.filter { $0.hasPrefix("/") && !FileManager.default.fileExists(atPath: $0) }
        u.openBy = open[url.path] ?? []
        if let own = packages.owners(of: url.path) { u.packages = own }
        if depth > 0, u.isFolder, children.count <= 400 {
            let known = touched == nil ? [:] : Dictionary((before?.parts ?? []).map { ($0.path, $0) }, uniquingKeysWith: { a, _ in a })
            u.parts = children.map { name in
                let part = url.appending(path: name), old = known[part.path]
                if let old, touched!.spares(old) { return reopened(old, open) }
                return unit(part, depth: depth - 1, packages: packages, open: open, bundles: bundles, before: old, touched: touched)
            }
        }
        return u
    }
}

/// What else lives on this Mac and writes files, without being an app in the folder for apps.
enum Surroundings {
    static func system() -> Set<String> {
        var names: Set<String> = []
        func list(_ folder: String) -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] }
        for f in ["/bin", "/sbin", "/usr/libexec", "/usr/bin", "/usr/sbin", "/System/Library/CoreServices", "/System/Library/Frameworks", "/System/Library/PrivateFrameworks", "/System/Library/LaunchAgents", "/System/Library/LaunchDaemons",
                  "/System/Applications", "/System/Applications/Utilities", "/System/Library/ExtensionKit/Extensions", "/System/Library/Image Capture/Support", "/System/Library/Input Methods", "/System/Library/Services"] {
            names.formUnion(list(f).map { ($0 as NSString).deletingPathExtension.lowercased() })
        }
        for f in ["/System/Library/PrivateFrameworks", "/System/Library/Frameworks"] {
            for kit in list(f) { for inner in ["XPCServices", "Support", "Versions/A/XPCServices", "Versions/A/Support", "Versions/A/Resources"] {
                names.formUnion(list("\(f)/\(kit)/\(inner)").filter { inner != "Versions/A/Resources" || !$0.contains(".") || $0.hasSuffix(".app") }.map { ($0 as NSString).deletingPathExtension.lowercased() })
            } }
        }
        return names
    }
    /// Homebrew puts a few lines of script among the tools that only start an app. The tool is that app then.
    private static func started(by script: String) -> String? {
        var st = stat()
        // What somebody wrote for themselves may do much more than that.
        guard script.contains("/Caskroom/"), lstat(script, &st) == 0, st.st_size < 2000, let text = try? String(contentsOfFile: script, encoding: .utf8), text.hasPrefix("#!") else { return nil }
        let all = Set(text.matches(of: /\/Applications\/[^"'\n]+?\.app\/Contents\/MacOS\/[^"'\n\s]+/).map { String($0.0) })
        return all.count == 1 ? all.first : nil
    }
    static func tools(home: URL) -> (here: [String: String], lost: [String: String]) {
        var found: [String: String] = [:], lost: [String: String] = [:]
        for f in ["/opt/homebrew/bin", "/opt/homebrew/opt", "/usr/local/bin", "/usr/local/go/bin", home.path + "/.local/bin", home.path + "/.cargo/bin", home.path + "/.bun/bin", home.path + "/.pub-cache/bin", home.path + "/.composer/vendor/bin", home.path + "/.volta/bin"] {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: f)) ?? [] {
                let place = Workspace.real(URL(filePath: f + "/" + name)).path
                if FileManager.default.fileExists(atPath: f + "/" + name) { found[name.lowercased()] = started(by: place) ?? place } else if let to = try? FileManager.default.destinationOfSymbolicLink(atPath: f + "/" + name) { lost[f + "/" + name] = to }
            }
        }
        return (found, lost)
    }
    /// Places the settings of the terminal lead to: a tool in there may be used every day without leaving a trace.
    static func shell(home: URL) -> [String] {
        var found: Set<String> = []
        for f in [".zshrc", ".zprofile", ".zshenv", ".zlogin", ".bashrc", ".bash_profile", ".profile", ".config/fish/config.fish"] {
            guard let text = try? String(contentsOf: home.appending(path: f), encoding: .utf8) else { continue }
            for line in text.split(separator: "\n") where !line.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix("#") {
                for lead in ["$HOME/", "${HOME}/", "~/", home.path + "/"] {
                    for part in line.replacing("\\ ", with: " ").components(separatedBy: lead).dropFirst() {
                        // A place with a space in it stands in quotes, others end at one; both readings are kept.
                        let quoted = String(part.prefix { !"\"':;$`)".contains($0) }), plain = String(quoted.prefix { $0 != " " })
                        for p in [quoted, plain] where p.count > 1 { found.insert(p) }
                    }
                }
            }
        }
        return found.sorted()
    }
    /// "2BUA8C4S2C.com.maker.app.plist" is about com.maker.app.
    static func innerName(_ file: String) -> String? {
        var s = file
        for end in [".plist", ".savedState", ".binarycookies"] where s.hasSuffix(end) { s = String(s.dropLast(end.count)) }
        s = s.replacing(/^[A-Z0-9]{10}\./, with: "").replacing(/^group\./, with: "").replacing(/\.[0-9A-F]{8}-[0-9A-F\-]{27}$/, with: "")
        return s.wholeMatch(of: /[A-Za-z][A-Za-z0-9\-]{1,}\.[A-Za-z0-9\-_]+(\.[A-Za-z0-9\-_ ]+)*/) == nil ? nil : s
    }
    static func place(of id: String) -> String? { LSCopyApplicationURLsForBundleIdentifier(id as CFString, nil).flatMap { ($0.takeRetainedValue() as? [URL])?.first?.path } }
}

/// The marks macOS leaves on files by itself.
enum Marks {
    private static func value(_ path: String, _ name: String) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: 512)
        let n = getxattr(path, name, &buffer, buffer.count, 0, XATTR_NOFOLLOW)
        return n > 0 ? Array(buffer.prefix(n)) : nil
    }
    /// Which chain of programs wrote it last. Since macOS 13 the system sets it for programs from outside the App Store; the number means nothing by itself.
    static func origin(_ path: String) -> String? {
        guard let v = value(path, "com.apple.provenance"), v.count >= 11 else { return nil }
        return v.dropFirst(3).map { String(format: "%02x", $0) }.joined()
    }
    /// The program that brought it, by the name macOS knew it under.
    static func agent(_ path: String) -> String? {
        guard let v = value(path, "com.apple.quarantine") else { return nil }
        let parts = String(decoding: v, as: UTF8.self).split(separator: ";", omittingEmptySubsequences: false)
        guard parts.count > 2, !parts[2].isEmpty else { return nil }
        return parts[2].replacingOccurrences(of: "\\x20", with: " ")
    }
    static func isProgram(_ path: String) -> Bool {
        guard let f = fopen(path, "r") else { return false }
        defer { fclose(f) }
        var magic: UInt32 = 0
        return fread(&magic, 4, 1, f) == 1 && [0xFEED_FACF, 0xCFFA_EDFE, 0xBEBA_FECA, 0xCAFE_BABE].contains(magic)
    }
}

struct Signature {
    var team: String?, id: String?, groups: Set<String> = [], places: Set<String> = [], isSandboxed = false, masters: Set<String> = []
    var marks: [String] { team.map { t in [t] + (id.map { ["\(t)/\($0)"] } ?? []) } ?? [] }

    static func read(_ url: URL) -> Signature? {
        var code: SecStaticCode?, info: CFDictionary?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess, let d = info as? [String: Any] else { return nil }
        var s = Signature()
        s.team = d[kSecCodeInfoTeamIdentifier as String] as? String
        s.id = d[kSecCodeInfoIdentifier as String] as? String
        let rights = d[kSecCodeInfoEntitlementsDict as String] as? [String: Any] ?? [:]
        s.groups = Set(rights["com.apple.security.application-groups"] as? [String] ?? [])
        s.isSandboxed = rights["com.apple.security.app-sandbox"] as? Bool ?? false
        for (key, value) in rights where key.contains("files.home-relative-path") { s.places.formUnion((value as? [String] ?? []).map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "/")) }) }
        if let plist = d[kSecCodeInfoPList as String] as? [String: Any], let who = plist["SMAuthorizedClients"] as? [String] {
            for line in who { for m in line.matches(of: /identifier "?([A-Za-z0-9.\-_]+)"?/) { s.masters.insert(String(m.1).lowercased()) } }
        }
        return s
    }
}

/// What small files say: places of apps, and what a launch entry starts.
enum SmallFile {
    static func read(_ path: String, bundles: [String], home: String) -> (names: Set<String>, programs: Set<String>, gone: Set<String>, places: [String]) {
        guard let data = FileManager.default.contents(atPath: path), !data.isEmpty else { return ([], [], [], []) }
        var names: Set<String> = [], programs: Set<String> = [], gone: Set<String> = [], places: Set<String> = []
        if data.starts(with: Data("bplist".utf8)) || path.hasSuffix(".plist") {
            guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) else { return ([], [], [], []) }
            if let d = plist as? [String: Any], d["Label"] != nil {
                if let p = d["Program"] as? String { programs.insert(p) }
                if let p = (d["ProgramArguments"] as? [String])?.first { programs.insert(p) }
                for a in d["AssociatedBundleIdentifiers"] as? [String] ?? [(d["AssociatedBundleIdentifiers"] as? String)].compactMap({ $0 }) { programs.insert("id:" + a.lowercased()) }
            }
            var left = 4000
            func walk(_ x: Any) {
                left -= 1
                guard left > 0 else { return }
                if let s = x as? String { note(s) } else if let a = x as? [Any] { a.forEach(walk) } else if let d = x as? [String: Any] { for (k, v) in d { note(k); walk(v) } }
            }
            walk(plist)
        } else if let text = String(data: data, encoding: .utf8) { note(text) }
        func note(_ s: String) {
            if places.count < 40 {
                for lead in [home + "/", "~/"] {
                    for part in s.components(separatedBy: lead).dropFirst().prefix(40) where part.hasPrefix("Library/") || part.first == "." && part.dropFirst().first?.isLetter == true {
                        let place = part.removingPercentEncoding ?? part, end = place.firstIndex { "\"'<>\n\r\t\\:;,|*?`$)".contains($0) } ?? place.endIndex
                        // The unit and a little below it are enough.
                        places.insert(place[..<end].split(separator: "/").prefix(4).joined(separator: "/").trimmingCharacters(in: .whitespaces))
                    }
                }
            }
            guard s.contains(".app") else { return }
            for b in bundles where s.contains(b + "/") || s.hasSuffix(b) { names.insert(b) }
            for m in s.matches(of: /\/Applications\/([^\/"<>\n:]{2,60}\/)?[^\/"<>\n:]{2,60}\.app/).prefix(20) where !FileManager.default.fileExists(atPath: String(m.0)) { gone.insert(String(m.0)) }
        }
        return (names, programs, gone, places.sorted())
    }
}

/// Which package put what where. `pkgutil` answers without any permission.
struct Packages: Codable, Sendable {
    private var files: [String: Set<String>] = [:]
    private(set) var stamp = ""
    /// Changes with every installation.
    static func stamp() -> String {
        ["/private/var/db/receipts", "/Library/Receipts", "/Library/Receipts/InstallHistory.plist"].map { var st = stat(); return stat($0, &st) == 0 ? "\(st.st_mtimespec.tv_sec).\(st.st_size)" : "-" }.joined(separator: "|")
    }
    static func read(stamp: String) -> Packages {
        var p = Packages(); p.stamp = stamp
        for id in run(["--pkgs"]) where !id.hasPrefix("com.apple.") {
            var base = "/"
            for line in run(["--pkg-info", id]) { if line.hasPrefix("volume: ") { base = String(line.dropFirst(8)) } else if line.hasPrefix("location: ") { base = (base as NSString).appendingPathComponent(String(line.dropFirst(10))) } }
            for file in run(["--files", id]).prefix(200_000) where file.split(separator: "/").count + base.split(separator: "/").count <= 5 {
                p.files[(base as NSString).appendingPathComponent(file), default: []].insert(id)
            }
        }
        return p
    }
    func owners(of path: String) -> Set<String>? { files[path] }
    /// Every single file these packages brought, and when.
    static func contents(of ids: Set<String>) -> [String: Date] {
        var all: [String: Date] = [:]
        for id in ids {
            var base = "/", at = Date.distantPast
            for line in run(["--pkg-info", id]) {
                if line.hasPrefix("volume: ") { base = String(line.dropFirst(8)) } else if line.hasPrefix("location: ") { base = (base as NSString).appendingPathComponent(String(line.dropFirst(10))) }
                else if line.hasPrefix("install-time: "), let t = Double(line.dropFirst(14)) { at = Date(timeIntervalSince1970: t) }
            }
            for file in run(["--files", id]).prefix(400_000) { all[(base as NSString).appendingPathComponent(file)] = at }
        }
        return all
    }

    private static func run(_ arguments: [String]) -> [String] {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(filePath: "/usr/sbin/pkgutil"); p.arguments = arguments
        p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
    }
}

/// Who has what open at this moment, by the folder that is a unit.
enum OpenPrograms {
    static func read() -> [String: Set<String>] {
        var found: [String: Set<String>] = [:]
        // Every folder above it, so that whichever of them is a unit is found.
        each { program, file in var path = file; while path.count > 1 { found[path, default: []].insert(program); path = (path as NSString).deletingLastPathComponent } }
        return found
    }
    /// Which of these files are open, and by whom.
    static func holding(_ files: Set<String>) -> [String: Set<String>] {
        var found: [String: Set<String>] = [:]
        each { program, file in if files.contains(file) { found[program, default: []].insert(file) } }
        return found
    }
    private static func each(_ tell: (_ program: String, _ file: String) -> Void) {
        var pids = [pid_t](repeating: 0, count: 8192)
        let bytes = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        for pid in pids.prefix(max(0, Int(bytes)) / MemoryLayout<pid_t>.size) where pid > 0 {
            var own = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
            guard proc_pidpath(pid, &own, UInt32(own.count)) > 0 else { continue }
            let program = String(cString: own), need = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
            guard need > 0, !program.hasPrefix("/System/"), !program.hasPrefix("/usr/") else { continue }
            var list = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(need) / MemoryLayout<proc_fdinfo>.size)
            let got = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &list, need)
            for fd in list.prefix(max(0, Int(got)) / MemoryLayout<proc_fdinfo>.size) where fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) {
                var info = vnode_fdinfowithpath()
                let size = Int32(MemoryLayout<vnode_fdinfowithpath>.size)
                guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &info, size) == size else { continue }
                tell(program, withUnsafeBytes(of: &info.pvip.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) })
            }
        }
    }
}
