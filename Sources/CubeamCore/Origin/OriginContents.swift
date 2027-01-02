import Foundation

/// What of a place may really go. Whose it is does not tell that: the projects made with a film editor lie in the editor's folder.
/// Nothing goes because it was not recognised as the person's work. It goes only when something proves that the program, or its maker, brings it back.
public struct OriginContents: Sendable {
    /// `inner`: the program's own memory. Nothing brings it back, and it is no work of the person's.
    public enum Kind: String, Sendable { case renewable, inner, work, unknown }
    public enum Reason: String, Sendable, CaseIterable {
        /// Proof that it comes back by itself.
        /// `cache`, `temporary` and `log` lie where macOS or the engine of a browser says so. `cacheByName` only has the name: songs saved for the way can be called so too.
        case cache, log, temporary, settings, session, launcher, ownCode, ownPackage, gallery, empty, cacheByName
        /// The program's own memory: the profile of a browser engine, a database for itself, what it noted down, and parts that were added to it.
        case profile, innerBase, innerState, delivered
        /// Cookies and whatever else holds a sign-in. macOS or the engine of a browser says so, which proves whose it is as well as a cache does, but only the person can sign in again.
        case signIn
        /// Of another program, which stays.
        case guest
        /// Signs of the person's own.
        case handMade, document, database, repository, secret, licence
        case none
        var isProof: Bool { [.cache, .log, .temporary, .settings, .session, .launcher, .ownCode, .ownPackage, .gallery, .empty, .cacheByName, .signIn].contains(self) }
        var isInner: Bool { [.signIn, .profile, .innerBase, .innerState, .delivered].contains(self) }
        /// What a file is when its place or its engine has given the reason.
        var kind: Kind { isInner ? .inner : .renewable }
        /// An app that stays does not miss it: no sign-in, no setting and nothing saved is lost with it. The rest comes back only for one that is put in anew.
        var goesAlone: Bool { [.cache, .log, .temporary].contains(self) }
    }
    public struct Piece: Sendable { public let path: String; public let kind: Kind; public var reason: Reason; public var bytes: Int64; public var files: Int }
    /// The program all this goes with.
    public struct Owner: Sendable {
        let team: String?, ids: Set<String>, packaged: [String: Date]
        /// A program to talk with, as its maker says.
        var talks = false
        /// Marks that only programs leave which stay.
        var strangers: Set<String> = []
        /// Places another program was proved to own.
        var guests: Set<String> = []
        /// `packages`: those that put the program here. A gone program has neither a team nor a package, only its inner names.
        public init(team: String?, ids: Set<String>, packages: Set<String> = []) { self.team = team; self.ids = ids; packaged = packages.isEmpty ? [:] : Packages.contents(of: packages)
            isCourier = ids.contains { i in i.contains("fileprovider") || i.hasSuffix(".fpext") || Self.couriers.contains(where: i.contains) }
        }
        /// Keeps files that also lie on a server. In its store may be the only copy of one that was not sent yet, whatever the folder is called.
        /// Asked about every single file, so it is found out once: it took most of the time of a reading.
        let isCourier: Bool
        private static let couriers = ["drivefs", "dropbox", "onedrive", "nextcloud", "owncloud", "seafile", "megasync", "yandex.disk", "pcloud", "syncthing", "resilio", "box.desktop"]
        func isNamed(_ id: String) -> Bool { ids.contains { id == $0 || id.hasPrefix($0 + ".") } }
        /// Lies inside the program itself, or is signed by its maker.
        func holds(_ path: String) -> Bool {
            if let end = path.range(of: ".app/") ?? (path.hasSuffix(".app") ? path.range(of: ".app", options: .backwards) : nil), let id = AppScanner.bundleID(URL(filePath: String(path[..<end.lowerBound]) + ".app")), isNamed(id.lowercased()) { return true }
            return Signature.read(URL(filePath: path)).map(made) ?? false
        }
        func made(_ s: Signature) -> Bool {
            if let team, s.team == team { return true }
            guard let id = s.id?.lowercased() else { return false }
            return ids.contains { id == $0 || id.hasPrefix($0 + ".") }
        }
    }

    public private(set) var pieces: [Piece] = []
    /// `isPlace`: the whole place of a program, not a part of one that was looked through before.
    /// `engines`: folders known to hold a browser engine, whatever is left in them.
    public static func read(_ path: String, owner: Owner, home: String, isPlace: Bool = true, engines: [String] = []) -> OriginContents {
        var c = OriginContents(); let r = Reader(owner: owner, home: home, isPlace: isPlace, known: Set(engines))
        c.pieces = r.read(path); return c
    }
    /// Something of another program, however deep. A folder that is told as one piece does not say so, and whoever takes it whole has to ask.
    static func holdsGuest(_ path: String, _ owner: Owner) -> Bool {
        var queue = [path], st = stat()
        while let p = queue.popLast() {
            if autoreleasepool(invoking: { Reader.isGuest(p, owner) }) { return true }
            if lstat(p, &st) == 0, st.st_mode & S_IFMT == S_IFDIR { queue += autoreleasepool { ((try? FileManager.default.contentsOfDirectory(atPath: p)) ?? []).map { p + "/" + $0 } } }
        }
        return false
    }
    /// The folders above these places in which a browser engine works.
    static func engines(above paths: [String]) -> [String] {
        var seen: [String: Bool] = [:]
        for p in paths {
            var up = (p as NSString).deletingLastPathComponent
            while up.count > 1, seen[up] == nil { let names = Set((try? FileManager.default.contentsOfDirectory(atPath: up)) ?? []); seen[up] = Reader.isEngine(names) || InnerData.isGeckoPlace(up) && InnerData.isGecko(names); up = (up as NSString).deletingLastPathComponent }
        }
        return seen.filter(\.value).keys.sorted()
    }
    /// Of something that lay in a folder for caches, wherever it is now: is it nothing but a cache? One sign-in, document, repository or unsaved copy, and the whole is none.
    static func isCache(_ path: String) -> Bool {
        let all = Reader(owner: Owner(team: nil, ids: []), home: "", isPlace: false, known: []).cached(path)
        return all.allSatisfy { $0.kind == .renewable } && !Reader.holdsSignIn(path)
    }
    /// What lies there and is no cache. A folder there is called after its app, so nobody is asked whose it is.
    enum Stranger { case signIn, work }
    static func stranger(in path: String) -> Stranger? {
        let all = Reader(owner: Owner(team: nil, ids: []), home: "", isPlace: false, known: [], asksWhose: false).cached(path)
        return Reader.holdsSignIn(path) ? .signIn : all.allSatisfy { $0.kind == .renewable } ? nil : .work
    }
    public func bytes(_ kind: Kind) -> Int64 { pieces.reduce(0) { $0 + ($1.kind == kind ? $1.bytes : 0) } }

    // MARK: Reading

    fileprivate struct Reader {
        let owner: Owner, home: String, isPlace: Bool, known: Set<String>
        var asksWhose = true

        static func isGuest(_ path: String, _ owner: Owner) -> Bool { owner.guests.contains(path) || !owner.strangers.isEmpty && Marks.origin(path).map(owner.strangers.contains) == true || InnerData.isGuest(path, owner) }

        func read(_ path: String) -> [Piece] {
            var st = stat()
            guard lstat(path, &st) == 0 else { return [] }
            if st.st_mode & S_IFMT == S_IFREG {
                // Asked about one by one before they go, a database and the files beside it get the same answer as in their folder.
                let name = (path as NSString).lastPathComponent, folder = (path as NSString).deletingLastPathComponent, isFile = { lstat(folder + "/" + $0, &st) == 0 && st.st_mode & S_IFMT == S_IFREG }
                let base = Self.base(of: name).flatMap { isFile($0) ? $0 : nil } ?? name, set = [base] + ["-journal", "-wal", "-shm"].map { base + $0 }.filter(isFile)
                if set.count > 1 {
                    var all = set.flatMap { alone(folder + "/" + $0) }.filter { $0.reason != .empty }
                    keepTogether(&all, folder, set) { _ in {} }
                    if let mine = all.first(where: { $0.path == path }) { return [mine] }
                }
            }
            return alone(path)
        }
        private func alone(_ path: String) -> [Piece] {
            var st = stat()
            guard lstat(path, &st) == 0 else { return [] }
            // What the folders above it are for holds for it as well.
            var above = path.hasPrefix(home + "/") ? home : "", given: Reason?, isClosed = false
            for part in (path as NSString).deletingLastPathComponent.dropFirst(above.count).split(separator: "/") { above += "/" + part; given = purpose(of: above, given); given = engines(path, in: above, given); if above.count > home.count, !isClosed, !Self.shelves.contains((above as NSString).lastPathComponent) { isClosed = InnerData.isProject(Set((try? FileManager.default.contentsOfDirectory(atPath: above)) ?? [])) } }
            // A part of such a set.
            if given == .cache, path.hasPrefix(home + "/.cache/"), above != home + "/.cache" { given = .cacheByName }
            if st.st_mode & S_IFMT == S_IFDIR { return folder(path, purpose(of: path, given), 0, isClosed) }
            return file(path, st, given, isClosed, isInDatabase: Self.isDatabase(Set((try? FileManager.default.contentsOfDirectory(atPath: above)) ?? []))).map { [$0] } ?? [Piece(path: path, kind: .renewable, reason: .empty, bytes: 0, files: 1)]
        }

        func cached(_ path: String) -> [Piece] {
            var st = stat()
            guard lstat(path, &st) == 0 else { return [Piece(path: path, kind: .unknown, reason: .none, bytes: 0, files: 0)] }
            let given = purpose(of: path, .cache)
            if st.st_mode & S_IFMT == S_IFDIR { return folder(path, given, 0, true) }
            return file(path, st, given, true, isInDatabase: false).map { [$0] } ?? []
        }
        /// Some programs let their browser engine work in a folder for caches, and then the sign-ins lie there too.
        static func holdsSignIn(_ path: String) -> Bool {
            func isOne(_ name: String) -> Bool {
                let low = name.lowercased()
                return ["cookies", "login data", "web data", "local state", "local storage", "session storage", "indexeddb"].contains { low == $0 || low.hasPrefix($0 + "-") || low.hasPrefix($0 + ".") || low.hasPrefix($0 + " ") }
                    || low.hasSuffix(".binarycookies") || low.contains("keychain") || low.contains("credential")
            }
            var queue = [path], st = stat()
            if isOne((path as NSString).lastPathComponent) { return true }
            while let f = queue.popLast() {
                for n in (try? FileManager.default.contentsOfDirectory(atPath: f)) ?? [] {
                    if isOne(n) { return true }
                    if lstat(f + "/" + n, &st) == 0, st.st_mode & S_IFMT == S_IFDIR { queue.append(f + "/" + n) }
                }
            }
            return false
        }

        private func folder(_ path: String, _ given: Reason?, _ level: Int, _ wasClosed: Bool) -> [Piece] {
            var st = stat(); let all = (try? FileManager.default.contentsOfDirectory(atPath: path))
            guard let all, level < 60 else { return [Piece(path: path, kind: .unknown, reason: .none, bytes: 0, files: 1)] }
            func whole(_ kind: Kind, _ reason: Reason) -> [Piece] { let s = Self.size(path); return [Piece(path: path, kind: kind, reason: reason, bytes: s.bytes, files: s.files)] }
            let names = Set(all)
            if names.contains(".git") || names.isSuperset(of: ["HEAD", "refs", "objects"]) { return whole(.work, .repository) }
            if !isPassing(given), InnerData.isWallet((path as NSString).lastPathComponent) { return whole(.work, .secret) }
            if Treasure.isDatabase(names) { return whole(.work, .database) }
            // A signed bundle of the owner, or an extension that lies in a public gallery under its number.
            // Steam keeps itself in a folder that is a program in all but its name.
            if Self.bundles.contains((path as NSString).pathExtension.lowercased()) || names.contains("Contents") && access(path + "/Contents/Info.plist", F_OK) == 0 && access(path + "/Contents/MacOS", F_OK) == 0, let s = Signature.read(URL(filePath: path)), owner.made(s) { return whole(.renewable, .ownCode) }
            if names.contains("package.json") || names.contains("manifest.json"), Gallery.has(path, names) { return whole(.renewable, .gallery) }
            if owner.guests.contains(path) || asksWhose && InnerData.isGuest(path, owner) { return whole(.unknown, .guest) }
            if given == .profile, !owner.talks, InnerData.isOwnPages(path) { return whole(.unknown, .none) }
            if names.contains("lib"), Published.isInShop(path) { return whole(.renewable, .gallery) }
            // A whole release of the owner as it was unpacked: its engine carries the owner's signature, and nothing was touched since.
            if names.count >= 4, let engine = all.first(where: { !$0.contains(".") && Self.isRunnable(path + "/" + $0) }), let s = Signature.read(URL(filePath: path + "/" + engine)), let team = owner.team, s.team == team, Gallery.isUntouched(path) { return whole(.renewable, .ownCode) }
            // A folder called after a version, with the owner's signed code in it, and nothing touched since: the program fetched a new release of its parts.
            if given == nil, (path as NSString).lastPathComponent.contains(/\d+\.\d+/), Gallery.isUntouched(path), InnerData.isOfParts(path), holdsOwnCode(path) { return whole(.renewable, .ownCode) }
            if given == nil, InnerData.isDelivered(path, names) {
                if holdsOwnCode(path) { return whole(.renewable, .ownCode) }
                if InnerData.isPublished(path, names) { return whole(.inner, .delivered) }
            }
            if InnerData.isVersions(path, names) { return whole(.work, .handMade) }
            let isClosed = wasClosed || InnerData.isProject(names)
            var inside: [(name: String, isFolder: Bool)] = [], stats: [String: stat] = [:]
            for n in all { guard lstat(path + "/" + n, &st) == 0 else { continue }; stats[n] = st; inside.append((n, st.st_mode & S_IFMT == S_IFDIR)) }
            if HandMade.isIn(path, inside, isTop: isPlace && level == 0) { return whole(.work, .handMade) }

            let isGecko = InnerData.isGecko(names) || known.contains(path) && InnerData.isGeckoPlace(path), isEngine = !isGecko && (Self.isEngine(names) || known.contains(path)), isDatabase = Self.isDatabase(names)
            var pieces: [Piece] = [], bare: Int64 = 0, bareCount = 0
            for (n, isFolder) in inside.sorted(by: { $0.name < $1.name }) {
                let p = path + "/" + n
                let own = holdsSignIns(n, given) ? .signIn : given != nil && given != .profile ? nil : isEngine ? Self.engineReason(n) : isGecko ? InnerData.geckoReason(n) : nil
                // Whatever macOS lends for one of them is given back with it, or a profile of a browser alone holds hundreds of megabytes until its end.
                if isFolder { pieces += autoreleasepool { folder(p, own ?? purpose(of: p, given), level + 1, isClosed) }; continue }
                // The engine leaves an empty file beside a database that is gone by now: its name says whose it is.
                if own != nil, stats[n]!.st_mode & S_IFMT == S_IFREG, stats[n]!.st_size == 0 { pieces.append(Piece(path: p, kind: own!.kind, reason: own!, bytes: 0, files: 1)); continue }
                if let x = autoreleasepool(invoking: { file(p, stats[n]!, own ?? given, isClosed, isInDatabase: isDatabase) }) { pieces.append(x) } else { bare += Int64(stats[n]!.st_blocks) * 512; bareCount += 1 }
            }
            keepTogether(&pieces, path, inside.filter { !$0.isFolder }.map(\.name)) { n in stats[n].map { $0.st_mode & S_IFMT == S_IFREG && $0.st_size == 0 } == true ? { bareCount -= 1 } : nil }
            // A project somebody can go on with. While something of it stays, all of it does: without its libraries, its lock file and its empty files it would not build.
            if given == nil, InnerData.hasManifest(names), pieces.contains(where: { $0.kind == .work || $0.kind == .unknown }) {
                let work = pieces.first { $0.kind == .work }
                return [Piece(path: path, kind: work == nil ? .unknown : .work, reason: work?.reason ?? .none, bytes: pieces.reduce(bare) { $0 + $1.bytes }, files: pieces.reduce(bareCount) { $0 + $1.files })]
            }
            // What holds nothing would be all that is left of the folder. Beside the person's work an empty file may belong to it, and has the same answer.
            // What another program put there is never told together with the rest.
            let hasGuest = pieces.contains { $0.reason == .guest }, isMixed = Set(pieces.map(\.kind)).count > 1 || hasGuest && pieces.contains { $0.reason != .guest }
            if bareCount > 0, isMixed {
                let told = Set(pieces.map(\.path)), isPlain = Set(pieces.map(\.kind)).isSubset(of: [.renewable, .inner])
                for (n, isFolder) in inside where !isFolder && ![".DS_Store", ".localized"].contains(n) && stats[n]!.st_mode & S_IFMT != S_IFLNK && !told.contains(path + "/" + n) {
                    pieces.append(Piece(path: path + "/" + n, kind: isPlain || stats[n]!.st_mode & S_IFMT != S_IFREG ? .renewable : .unknown, reason: .empty, bytes: Int64(stats[n]!.st_blocks) * 512, files: 1))
                }
            }
            // All of one kind: the folder itself is.
            guard !isMixed else {
                // Whole sets of tools live there, and half of one is worse than none for an app that stays. macOS's own caches may lose any part at any time.
                guard given == .cache, path.hasPrefix(home + "/.cache/") else { return pieces }
                return pieces.map { var p = $0; if p.reason == given { p.reason = .cacheByName }; return p }
            }
            // One sign-in among a thousand cached pictures, and the folder is no cache: it goes only with its app.
            let isAlone = given?.goesAlone == true || pieces.allSatisfy { $0.reason == .log } && !pieces.isEmpty && bareCount == 0 && ["log", "logs"].contains((path as NSString).lastPathComponent.lowercased())
            var by: [Reason: Int64] = [:]; for p in pieces where isAlone || !p.reason.goesAlone { by[p.reason, default: 0] += p.bytes + 1 }
            let reason = by.max { ($0.value, $1.key.rawValue) < ($1.value, $0.key.rawValue) }?.key ?? (isAlone ? given! : pieces.isEmpty ? .empty : .cacheByName)
            return [Piece(path: path, kind: pieces.first?.kind ?? .renewable, reason: reason, bytes: pieces.reduce(bare) { $0 + $1.bytes }, files: pieces.reduce(bareCount) { $0 + $1.files })]
        }

        /// What SQLite keeps beside a database: its newest entries. Without them the database is not whole, and without the database they are nothing.
        private static func base(of name: String) -> String? { ["-journal", "-wal", "-shm"].first { name.count > $0.count && name.hasSuffix($0) }.map { String(name.dropLast($0.count)) } }
        /// A database and the files beside it get one answer: that of the person's work or of a guest, if one of them is that, or else the database's own.
        /// `empty`: for a file that holds nothing, what to do when it gets a piece of its own; nil for others.
        private func keepTogether(_ pieces: inout [Piece], _ folder: String, _ names: [String], _ empty: (String) -> (() -> Void)?) {
            let here = Set(names); var sets: [String: [String]] = [:]
            for n in names.sorted() { if let b = Self.base(of: n), here.contains(b) { sets[b, default: [b]].append(n) } }
            guard !sets.isEmpty else { return }
            var at = Dictionary(pieces.enumerated().map { ($1.path, $0) }, uniquingKeysWith: { a, _ in a })
            for (_, set) in sets.sorted(by: { $0.key < $1.key }) {
                let told = set.compactMap { at[folder + "/" + $0] }.map { pieces[$0] }
                guard let first = told.first(where: { $0.kind == .work }) ?? told.first(where: { $0.reason == .guest }) ?? told.first else { continue }
                for n in set {
                    let p = folder + "/" + n
                    if let i = at[p] { pieces[i] = Piece(path: p, kind: first.kind, reason: first.reason, bytes: pieces[i].bytes, files: pieces[i].files) } else if let take = empty(n) { take(); at[p] = pieces.count; pieces.append(Piece(path: p, kind: first.kind, reason: first.reason, bytes: 0, files: 1)) }
                }
            }
        }

        /// nil: it says nothing by itself and goes the way of its folder.
        private func file(_ path: String, _ st: stat, _ given: Reason?, _ isClosed: Bool, isInDatabase: Bool) -> Piece? {
            let name = (path as NSString).lastPathComponent, low = name.lowercased(), ending = (low as NSString).pathExtension
            if st.st_mode & S_IFMT != S_IFREG || st.st_size == 0 || [".ds_store", ".localized", ".com.apple.containermanagerd.metadata.plist"].contains(low) { return nil }
            func say(_ k: Kind, _ r: Reason) -> Piece { Piece(path: path, kind: k, reason: r, bytes: Int64(st.st_blocks) * 512, files: 1) }
            if OriginWitness.isSecret(path, name) { return say(.work, .secret) }
            if OriginWitness.isWork(name) { return say(.work, .document) }
            if Treasure.isDisk(name, st) { return say(.work, .database) }
            if owner.guests.contains(path) || !owner.strangers.isEmpty && Marks.origin(path).map(owner.strangers.contains) == true || asksWhose && InnerData.isGuest(path, owner) { return say(.unknown, .guest) }
            if given == .log, Self.isTalk(path) { return say(.unknown, .none) }
            if InnerData.isWallet(name) { return say(.work, .secret) }
            if let given { return given == .settings ? settings(path, st, say) : say(given.kind, given) }
            // Inside a database a file called .log holds the newest entries.
            if isInDatabase { return !isClosed && InnerData.isMemory((path as NSString).deletingLastPathComponent, home: home, owner) ? say(.inner, .innerBase) : say(.unknown, .none) }
            // One with a name somebody typed is a record of something, not of the program.
            if Self.isLog(low), !Self.isTalk(path), Self.isAmongLogs(path) || !HandMade.isNamed(name) { return say(.renewable, .log) }
            if ["tmp", "temp", "lock", "pid", "sock", "dmp", "ips", "crash"].contains(ending) || low == "lock" { return say(.renewable, .cacheByName) }
            if let d = owner.packaged[path], Double(st.st_mtimespec.tv_sec) <= d.timeIntervalSince1970 + 60 { return say(.renewable, .ownPackage) }
            if Self.settingNames.contains((low as NSString).deletingPathExtension) || Self.settingNames.contains(low), ["", "json", "plist", "xml", "ini", "yaml", "yml", "toml", "cfg", "conf", "config"].contains(ending) { return settings(path, st, say) }
            if st.st_size > 4096, st.st_mode & 0o111 != 0 || ["dylib", "so", "node"].contains(ending), Self.isCode(path), let s = Signature.read(URL(filePath: path)), owner.made(s) { return say(.renewable, .ownCode) }
            if ending == "pkg" && Published.isInstaller(path, of: owner.team) || ending == "tgz" && Published.isPackage(path, of: owner.ids) { return say(.renewable, .ownPackage) }
            if !isClosed, let memory = InnerData.reason(path, st, home: home, owner) { return say(.inner, memory) }
            if !isClosed, Self.isBareMark(path, name, st) { return say(.inner, .innerState) }
            return say(.unknown, .none)
        }
        /// Settings come back as they were at first. A key the person paid for does not, and what is too long for settings holds something else.
        private func settings(_ path: String, _ st: stat, _ say: (Kind, Reason) -> Piece) -> Piece {
            guard st.st_size < 1 << 20, let d = FileManager.default.contents(atPath: path) else { return say(.unknown, .none) }
            return Licence.isIn(d) ? say(.work, .licence) : say(.renewable, .settings)
        }

        /// What the engine of a browser makes anew in the folder `above`, when `path` leads through it.
        private func engines(_ path: String, in above: String, _ given: Reason?) -> Reason? {
            guard let n = path.dropFirst(above.count + 1).split(separator: "/").first.map(String.init) else { return given }
            if holdsSignIns(n, given) { return .signIn }
            guard given == nil || given == .profile else { return given }
            if InnerData.isGeckoPlace(above), known.contains(above) || InnerData.isGecko(Set((try? FileManager.default.contentsOfDirectory(atPath: above)) ?? [])) { return InnerData.geckoReason(n) }
            guard let own = Self.engineReason(n) else { return given }
            return known.contains(above) || Self.isEngine(Set((try? FileManager.default.contentsOfDirectory(atPath: above)) ?? [])) ? own : given
        }
        /// The window as it was lies next to real caches there, and so do the sign-ins.
        private static func engineReason(_ name: String) -> Reason? { signIns.contains(name) ? .signIn : engineCaches.contains(name) ? .cache : engineOwn.contains(name) || InnerData.isComponent(name) ? .session : InnerData.isStore(name) ? .profile : nil }
        /// Sign-ins inside a folder that is already known to be something else: `Network` of an engine, and engines some programs let work among their caches.
        private func holdsSignIns(_ name: String, _ given: Reason?) -> Bool {
            switch given {
            case .session: Self.signIns.contains(name)
            case .cache, .temporary, .cacheByName: Self.signIns.contains(name) || name.hasSuffix(".binarycookies") || ["Login Data", "Web Data", "Account Web Data"].contains { name == $0 || name.hasPrefix($0 + "-") || name.hasPrefix($0 + " For Account") }
            default: false
            }
        }
        static func isEngine(_ names: Set<String>) -> Bool { names.intersection(engine).count >= 2 || names.intersection(engineStores).count >= 3 || names.contains("Local State") && !names.isDisjoint(with: ["Crashpad", "Default", "BrowserMetrics", "ShaderCache", "GrShaderCache"]) }
        static func isDatabase(_ names: Set<String>) -> Bool { names.contains("CURRENT") && names.contains { $0.hasPrefix("MANIFEST-") } }

        /// What macOS and everybody who writes programs keep in a folder of this name.
        private func purpose(of path: String, _ given: Reason?) -> Reason? {
            let name = (path as NSString).lastPathComponent, low = name.lowercased(), parent = ((path as NSString).deletingLastPathComponent as NSString).lastPathComponent
            // Something unfinished was saved here, wherever the folder lies.
            if ["autosave", "autorecover", "recover", "unsaved", "backup", "draft", "saves", "savegame", "saved games", "upload", "outbox", "pending", "unsent", "offline"].contains(where: low.contains) {
                // A new version of the program itself, fetched and waiting to be installed.
                return low == "pending" && (parent.hasSuffix("-updater") || parent.hasSuffix(".ShipIt")) && FileManager.default.fileExists(atPath: path + "/update-info.json") ? given : nil
            }
            if let given { return given }
            if parent == "Library" {
                switch name {
                case "Caches": return .cache
                case "Logs": return .log
                case "HTTPStorages", "Cookies": return .signIn
                case "Saved Application State": return .session
                case "Preferences", "SyncedPreferences": return .settings
                case "LaunchAgents", "LaunchDaemons": return .launcher
                default: break
                }
            }
            if path.hasPrefix("/private/var/folders/"), !path.hasPrefix(home + "/") {
                let p = path.split(separator: "/"); if p.count == 6 { return p[5] == "C" ? .cache : p[5] == "T" ? .temporary : nil }
                return nil
            }
            if path == home + "/.cache" { return .cache }
            if ["crashpad", "crashes", "crash reports", "crashreports", "diagnosticreports"].contains(low) { return .log }
            if name == "WebsiteData" || parent == "WebKit" { return .profile }
            if name == "NativeMessagingHosts" { return .launcher }
            if name == "com.apple.LSSharedFileList.ApplicationRecentDocuments" { return .session }
            // macOS itself may empty its own folder for caches. For any other there is only the name.
            if owner.isCourier { return nil }
            if ["cache", "caches"].contains(where: low.hasSuffix) || Self.cacheNames.contains(low) { return .cacheByName }
            if ["tmp", "temp"].contains(low) { return parent == "Data" && path.hasPrefix(home + "/Library/Containers/") ? .temporary : .cacheByName }
            return nil
        }

        static let shelves: Set<String> = ["Library", "Application Support", "Containers", "Group Containers", "Preferences", "Caches"]
        static let bundles: Set<String> = ["app", "framework", "bundle", "appex", "xpc", "kext", "plugin", "qlgenerator", "prefpane", "saver", "driver", "systemextension"]
        static let cacheNames: Set<String> = ["cache_data", "cacheddata", "cachedprofilesdata", "cachedextensionvsixs", "cachedconfigurations", "cachestorage", "scriptcache", "component_crx_cache", "extensions_crx_cache", "networkcache", "mediacache"]
        static let settingNames: Set<String> = ["settings", "preferences", "prefs", "config", "configuration", "options", "window-state", "windowstate", "window_state"]
        /// A browser engine at work: it is inside of every other program today. `engineOwn` it makes anew; bookmarks, passwords and what pages have stored are not among them.
        static let engine: Set<String> = ["Local Storage", "Session Storage", "Network Persistent State", "TransportSecurity", "GPUCache", "Local State", "IndexedDB", "Code Cache", "Cookies", "blob_storage", "Shared Dictionary", "Service Worker", "DIPS"]
        /// What is left of a profile when all of that has been cleaned already.
        static let engineStores: Set<String> = ["History", "Login Data", "Web Data", "Favicons", "Top Sites", "Shortcuts", "Network Action Predictor", "Affiliation Database", "Account Web Data"]
        /// Pictures, pages and compiled code that the engine fetches or makes once more. What a page itself has put aside (`CacheStorage`) is not among them.
        static let engineCaches: Set<String> = ["Cache", "Code Cache", "GPUCache", "ShaderCache", "GrShaderCache", "GraphiteDawnCache", "DawnCache", "DawnGraphiteCache", "DawnWebGPUCache", "CachedData", "component_crx_cache", "extensions_crx_cache"]
        static let signIns: Set<String> = ["Cookies", "Cookies-journal", "Trust Tokens", "Trust Tokens-journal"]
        static let engineOwn: Set<String> = ["Session Storage", "Network Persistent State", "TransportSecurity", "Reporting and NEL", "Reporting and NEL-journal", "SharedStorage", "SharedStorage-wal", "DIPS", "DIPS-wal", "Shared Dictionary",
            "blob_storage", "VideoDecodeStats", "GCM Store", "shared_proto_db", "Site Characteristics Database", "Segmentation Platform", "Safe Browsing", "Safe Browsing Network", "SafetyTips", "ZxcvbnData", "hyphen-data", "WidevineCdm", "Subresource Filter", "CertificateRevocation",
            "OriginTrials", "FileTypePolicies", "MEIPreload", "Crowd Deny", "TrustTokenKeyCommitments", "QuotaManager", "QuotaManager-journal", "Local State", "Preferences", "Secure Preferences", "Variations", "Last Version", "Last Browser", "First Run",
            "SingletonLock", "SingletonCookie", "SingletonSocket", "PKIMetadata", "SSLErrorAssistant", "OptimizationHints", "OnDeviceHeadSuggestModel", "AutofillStates", "component_crx_cache", "BrowserMetrics", "Network", "heavy_ad_intervention_opt_out.db", "PersistentOriginTrials", "WasmTtsEngine", "LOG", "LOG.old", "LOCK", "README"]

        private func isPassing(_ given: Reason?) -> Bool { given == .cache || given == .temporary || given == .log }
        /// Somewhere in it lies code with the owner's signature.
        private func holdsOwnCode(_ folder: String) -> Bool {
            var queue = [(folder, 0)], seen = 0, st = stat()
            while let (f, level) = queue.popLast(), seen < 4000 {
                for n in (try? FileManager.default.contentsOfDirectory(atPath: f)) ?? [] {
                    let p = f + "/" + n; seen += 1
                    guard lstat(p, &st) == 0 else { continue }
                    if st.st_mode & S_IFMT == S_IFDIR { if level < 5 { queue.append((p, level + 1)) } } else if ["node", "dylib", "so"].contains((n as NSString).pathExtension.lowercased()) || st.st_mode & 0o111 != 0, st.st_size > 4096, Self.isCode(p), let s = Signature.read(URL(filePath: p)), owner.made(s) { return true }
                }
            }
            return false
        }
        /// Nothing in it but the number of this installation, a version or an empty list: nobody writes that, and every program does.
        static func isBareMark(_ path: String, _ name: String, _ st: stat) -> Bool {
            guard st.st_size <= 64, !HandMade.isNamed(name), !["licen", "serial", "key", "token", "secret", "code", "activ", "regist", "purchase"].contains(where: name.lowercased().contains), ["", "json", "id", "dat"].contains((name as NSString).pathExtension.lowercased()), let d = FileManager.default.contents(atPath: path), let text = String(data: d, encoding: .utf8) else { return false }
            let t = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"")))
            return ["{}", "[]", "null"].contains(t) || UUID(uuidString: t) != nil || t.wholeMatch(of: /v?\d+\.\d+\.\d+/) != nil
        }
        static func isLog(_ low: String) -> Bool { low.hasSuffix(".log") || low.contains(".log.") }
        /// Programs to talk with keep the talks in files of the same ending.
        static func isTalk(_ path: String) -> Bool {
            guard let f = FileHandle(forReadingAtPath: path) else { return true }
            defer { try? f.close() }
            let text = String(decoding: (try? f.read(upToCount: 8000)) ?? Data(), as: UTF8.self)
            return text.split(separator: "\n").count { $0.prefix(60).contains(#/\d\d:\d\d[^<]{0,12}<[^<>/ ]{1,30}> |^[\d-]{10} \d\d:\d\d:\d\d\t[^\t\/]{1,30}\t/#) } >= 2
        }
        static func isAmongLogs(_ path: String) -> Bool { path.split(separator: "/").dropLast().contains { ["log", "logs"].contains($0.lowercased()) } }
        static func isRunnable(_ path: String) -> Bool { var st = stat(); return lstat(path, &st) == 0 && st.st_mode & S_IFMT == S_IFREG && st.st_mode & 0o111 != 0 && st.st_size > 4096 && isCode(path) }
        static func isCode(_ path: String) -> Bool {
            guard let f = FileHandle(forReadingAtPath: path), let d = try? f.read(upToCount: 4) else { return false }
            try? f.close(); return [[0xCF, 0xFA, 0xED, 0xFE], [0xCA, 0xFE, 0xBA, 0xBE], [0xCA, 0xFE, 0xBA, 0xBF]].contains(d.map { Int($0) })
        }
        static func size(_ path: String) -> (bytes: Int64, files: Int) {
            var bytes: Int64 = 0, files = 0, queue = [path], st = stat()
            while let f = queue.popLast() { autoreleasepool { for n in (try? FileManager.default.contentsOfDirectory(atPath: f)) ?? [] { guard lstat(f + "/" + n, &st) == 0 else { continue }; if st.st_mode & S_IFMT == S_IFDIR { queue.append(f + "/" + n) } else { bytes += Int64(st.st_blocks) * 512; files += 1 } } } }
            return (bytes, files)
        }
    }
}

/// An extension that was taken from a public gallery and never changed since: the program fetches it again by its name.
enum Gallery {
    static func has(_ folder: String, _ names: Set<String>) -> Bool {
        func json(_ n: String) -> [String: Any]? { FileManager.default.contents(atPath: folder + "/" + n).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] }
        let isListed: Bool
        func fromGallery(_ m: Any?) -> Bool { (m as? [String: Any]).map { $0["source"] as? String == "gallery" && $0["publisherId"] != nil } ?? false }
        if names.contains("package.json") {
            let own = (folder as NSString).lastPathComponent
            // The editor writes down for every extension where it came from, in the extension itself or in a list beside it.
            isListed = fromGallery(json("package.json")?["__metadata"]) || (FileManager.default.contents(atPath: (folder as NSString).deletingLastPathComponent + "/extensions.json").flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [[String: Any]])?.contains { $0["relativeLocation"] as? String == own && fromGallery($0["metadata"]) } ?? false
        // The gallery signs the list of all its files.
        } else if names.contains("manifest.json"), names.contains("_metadata"), names.contains("manifest.fingerprint") || json("manifest.json")?["update_url"] is String { isListed = FileManager.default.fileExists(atPath: folder + "/_metadata/verified_contents.json") }
        else { return false }
        return isListed && isUntouched(folder)
    }
    /// What a program wrote about its own work: no talk, no name somebody typed, no part of a database, whose newest entries lie in a file of the same ending.
    static func isPlainLog(_ path: String, among names: [String]) -> Bool { path.lowercased().hasSuffix(".log") && !OriginContents.Reader.isDatabase(Set(names)) && !HandMade.isNamed((path as NSString).lastPathComponent) && !OriginContents.Reader.isTalk(path) }
    /// Nothing in it was changed after it had been unpacked. A log beside the code grows with every start (Discord), and no hand wrote it.
    static func isUntouched(_ folder: String) -> Bool {
        var st = stat(), queue = [folder]
        guard lstat(folder, &st) == 0 else { return false }
        let unpacked = Double(st.st_birthtimespec.tv_sec) + 3600
        while let f = queue.popLast() {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: f)) ?? []
            for n in names where n != ".DS_Store" {
                guard lstat(f + "/" + n, &st) == 0 else { return false }
                if st.st_mode & S_IFMT == S_IFDIR { queue.append(f + "/" + n) } else if Double(st.st_mtimespec.tv_sec) > unpacked, !isPlainLog(f + "/" + n, among: names) { return false }
            }
        }
        return true
    }
}

/// A key the person paid for: in no backup of the maker, and lost with the settings.
enum Licence {
    static func isIn(_ d: Data) -> Bool {
        if let p = try? PropertyListSerialization.propertyList(from: d, format: nil) { return look(p, 0) }
        if let j = try? JSONSerialization.jsonObject(with: d) { return look(j, 0) }
        return String(decoding: d, as: UTF8.self).split(separator: "\n").contains { line in
            let p = line.split(maxSplits: 1, whereSeparator: { $0 == "=" || $0 == ":" }); return p.count == 2 && isName(String(p[0])) && isValue(String(p[1]).trimmingCharacters(in: .whitespaces))
        }
    }
    private static func look(_ x: Any, _ level: Int) -> Bool {
        guard level < 8 else { return false }
        if let d = x as? [String: Any] { return d.contains { isName($0.key) && isValue($0.value) || look($0.value, level + 1) } }
        return (x as? [Any])?.contains { look($0, level + 1) } ?? false
    }
    private static func isName(_ name: String) -> Bool {
        let n = name.lowercased().filter(\.isLetter)
        return ["licens", "licenc", "serialnumber", "serialkey", "activationcode", "activationkey", "registrationcode", "registrationkey", "regcode", "productkey"].contains(where: n.contains) && !["accept", "agree", "eula", "shown", "seen", "url", "date", "version"].contains(where: n.contains)
    }
    private static func isValue(_ v: Any) -> Bool { (v as? String).map { $0.count >= 8 && !$0.hasPrefix("http") } ?? (v as? Data).map { $0.count >= 8 } ?? (v as? [String: Any]).map { $0.values.contains(where: isValue) } ?? false }
}
