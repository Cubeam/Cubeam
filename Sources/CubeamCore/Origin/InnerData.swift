import CoreServices
import Foundation
import SQLite3

/// What a program remembers for itself: its profile, talks and history, who is signed in, its own databases.
/// Nothing brings it back, and it is no work of the person's either. So it goes only together with its program, only to the Trash, in a row of its own.
/// Something has to speak for it here as well: what nothing speaks for stays, and one word of the person's work outweighs everything.
enum InnerData {
    // MARK: Browser engines

    /// What the engine of a browser keeps for the pages: here lie sign-ins, talks and settings of every other program today.
    private static let stores: Set<String> = ["Local Storage", "IndexedDB", "Service Worker", "WebStorage", "File System", "databases", "Extension State", "Extension Rules", "Extension Scripts", "Extension Activity", "Extension Cookies", "Local Extension Settings", "Sync Extension Settings",
        "Managed Extension Settings", "Sync Data", "Sync App Settings", "Sessions", "Sessions_Encrypted", "Storage", "Partitions", "Platform Notifications", "BudgetDatabase", "Feature Engagement Tracker", "optimization_guide_model_store", "segmentation_platform", "ads_service", "WebrtcVideoStats",
        "AutofillStrikeDatabase", "commerce_subscription_db", "chrome_cart_db", "discounts_db", "parcel_tracking_db", "PersistentCache", "Download Service", "Collaboration", "DataSharing", "Accounts", "Search Logos", "Web Applications", "BrowsingTopicsState", "BrowsingTopicsSiteData", "InterestGroups",
        "PrivateAggregation", "Conversions", "Visited Links", "README", "LOCK", "Google Profile.ico", "Profile Picture", "ChromeFeatureState", "first_party_sets.db", "declarative_performance_observer.db", "chrome_debug.log", "Safe Browsing Cookies", "Affiliation Database", "Webapps Registrar"]
    private static let storeStarts = ["History", "Login Data", "Web Data", "Account Web Data", "Favicons", "Top Sites", "Shortcuts", "Network Action Predictor", "Bookmarks", "AccountBookmarks", "Affiliation Database", "Device Bound Sessions", "MediaDeviceSalts", "Media History", "ServerCertificate", "PreferredApps",
        "ReadingList", "first_party_sets.db", "declarative_performance_observer.db", "Archived History", "Current Session", "Current Tabs", "Last Session", "Last Tabs", "KeyValueStorage", "ukm_db"]
    static func isStore(_ name: String) -> Bool { stores.contains(name) || storeStarts.contains { name == $0 || name.hasPrefix($0 + "-") || name.hasPrefix($0 + " For Account") } }

    /// A part of the engine itself, under the number its maker gave it: fetched anew by itself.
    static func isComponent(_ name: String) -> Bool { name.utf8.count == 32 && name.utf8.allSatisfy { $0 >= 97 && $0 <= 112 } }

    /// The profile of a browser of the other kind.
    static func isGecko(_ names: Set<String>) -> Bool { names.intersection(["prefs.js", "times.json", "compatibility.ini", "cert9.db", "key4.db", "places.sqlite", "cookies.sqlite", "sessionstore-backups"]).count >= 3 }
    static func isGeckoPlace(_ path: String) -> Bool { ((path as NSString).deletingLastPathComponent as NSString).lastPathComponent == "Profiles" }
    /// nil: letters that came to this Mac and lie nowhere else.
    static func geckoReason(_ name: String) -> OriginContents.Reason? { ["Mail", "ImapMail", "News", "calendar-data", "abook.sqlite", "abook.mab"].contains(name) ? nil : ["cache2", "startupCache", "shader-cache", "thumbnails", "jumpListCache"].contains(name) ? .cache : .profile }

    /// What a program with pages of its own keeps in its engine may be all the notes and drawings somebody made with it: no server has them.
    /// What the pages of the web keep there is a part of the profile.
    static func isOwnPages(_ path: String) -> Bool {
        func isOfWeb(_ s: some StringProtocol) -> Bool { ["http", "chrome", "devtools", "moz-"].contains(where: s.hasPrefix) }
        let name = (path as NSString).lastPathComponent, up = (path as NSString).deletingLastPathComponent, folder = (up as NSString).lastPathComponent
        if ["IndexedDB", "databases"].contains(folder) {
            // The engine of Safari writes beside it for whom that is.
            if let of = FileManager.default.contents(atPath: (up as NSString).deletingLastPathComponent + "/origin") { return of.range(of: Data("http".utf8)) == nil }
            return !isOfWeb(name)
        }
        guard name == "File System" else { return false }
        return ((try? FileManager.default.contentsOfDirectory(atPath: path + "/Origins")) ?? []).filter { $0.hasSuffix(".log") || $0.hasSuffix(".ldb") }.contains { f in
            String(decoding: FileManager.default.contents(atPath: path + "/Origins/" + f) ?? Data(), as: UTF8.self).components(separatedBy: "ORIGIN:").dropFirst().contains { !isOfWeb($0) }
        }
    }

    /// Money that lies in a browser: whoever loses the store loses it, unless the words were written down.
    private static let wallets: Set<String> = ["nkbihfbeogaeaoehlefnkodbefgpgknn", "bfnaelmomeimhlpmgjnjophhpkkoljpa", "hnfanknocfeofbddgcijnmhnfnkdnaad", "fhbohimaelbohpjbbldcngcnapndodjp", "egjidjbpglichdcondbcbdnbeeppgdph", "ibnejdfjmmkpcnlpebklmnkoeoihofec", "fnjhmkhhmkbjkkabndcnnogagogbneec",
        "mcohilncbfahbmgdjkbpemcciiolgcge", "acmacodkjbdgmoleebolmdjonilkdbch", "dmkamcknogkgcdfhhbddcghachkejeap", "aholpfdialjgjfhomihkjbmgjidlcdno", "bhhhlbepdkbapadjdnnojkbgioiodbic", "opcgpfmipidbgpenhmajoajpbobppdil", "omaabbefbmiijedngplfjmnooppbclkk", "fldfpgipfncgndfolcbkdeeknbbbnhcc"]
    /// One name, not a whole way: it is asked of every file.
    static func isWallet(_ name: some StringProtocol) -> Bool { name.range(of: "wallet", options: .caseInsensitive) != nil || name.utf8.count >= 32 && wallets.contains { name.contains($0) } }

    // MARK: Words

    /// A word of the person's work anywhere on the way there, and nothing is taken for the program's memory.
    private static let work = words("project document doc note notebook recording recorder record draft export import scene snippet macro playlist composition sketch design board character screenshot song score save savegame slot world template preset brush script wallet vault keystore backup recovery recover unsaved autosave outbox pending unsent upload journal diary invoice case customer order book album photo picture image video movie film clip timeline drawing canvas palette workspace request collection task todo card lesson exam plan recipe budget expense transaction habit workout font lut theme sound sample track avd vm machine disk")
    private static let memory = words("state session config configuration setting preference pref option account auth token cookie login telemetry metric analytics statsig sentry crash crashpad experiment feature flag cache cached storage index history message chat conversation thread postbox notification metadata update updater install installer log sync layout registry manifest queue usage stats counter device guard permission window launch version instance identity credential statistic report reporting counters migration kv")
    /// Tables a program keeps for itself, and those in which somebody's work lies.
    private static let innerTables = words("message chat conversation thread session cookie history visit url download kv key value config setting meta metadata migration cache cached cfurl sync log event queue telemetry metric analytics permission account auth token device state flag experiment dictionary bucket bounce popup job usage statistic stat report observer policy statsig favicon icon site segment origin domain database schema version backfill snapshot prompt turn install notification inbox operating")
    private static let workTables = words("note card document doc project drawing sketch song playlist snippet recording clip journal diary board canvas todo notebook scene timeline recipe book annotation highlight customer client invoice order product expense budget photo album habit workout password vault wallet deck invoice employee student patient case lesson")
    private static func words(_ s: String) -> Set<String> { Set(s.split(separator: " ").map(String.init)) }

    /// "chatSessions-v2" is chat, session, v.
    static func split(_ s: String) -> Set<String> {
        var out: Set<String> = [], now = "", wasSmall = false
        func close() {
            guard now.count > 1 else { now = ""; return }
            out.insert(now)
            if now.hasSuffix("ies") { out.insert(now.dropLast(3) + "y") }
            if now.hasSuffix("s"), !now.hasSuffix("ss") { out.insert(String(now.dropLast())) }
            now = ""
        }
        for c in s { if !c.isLetter { close(); wasSmall = false; continue }; if c.isUppercase, wasSmall { close() }; now += c.lowercased(); wasSmall = c.isLowercase }
        close(); return out
    }

    /// The folders on the way to it that the program named, without the one that is its place and bears its name.
    private static func way(_ path: String, home: String) -> ArraySlice<Substring> {
        let isHome = path.hasPrefix(home + "/"), p = (isHome ? path.dropFirst(home.count) : path[...]).split(separator: "/")
        let skip = !isHome ? 3 : p.first == "Library" ? 3 : [".config", ".cache"].contains(p.first) ? 2 : p.first == ".local" ? 3 : 1
        return p.dropFirst(skip).dropLast()
    }
    private static let endings: Set<String> = ["", "json", "jsonl", "plist", "xml", "ini", "cfg", "conf", "toml", "yaml", "yml", "dat", "data", "bin", "db", "sqlite", "sqlite3", "realm", "idx", "ldb", "pb", "lz4", "mozlz4", "jsonlz4", "cache", "little", "vscdb", "strings", "log", "txt", "sst", "etag"]

    /// What came with the talks of a program to talk with is theirs. What a courier keeps may be the only copy of a file on its way.
    static func reason(_ path: String, _ st: stat, home: String, _ owner: OriginContents.Owner) -> OriginContents.Reason? {
        if owner.isCourier { return nil }
        let talks = owner.talks
        var name = (path as NSString).lastPathComponent, isBeside = false
        for end in ["-wal", "-shm", "-journal", ".backup", ".bak", ".old"] where name.count > end.count && name.hasSuffix(end) { name = String(name.dropLast(end.count)); isBeside = end.hasPrefix("-") }
        let folder = (path as NSString).deletingLastPathComponent, ending = (name.lowercased() as NSString).pathExtension
        let own = split((name as NSString).deletingPathExtension), above = way(path, home: home).reduce(into: Set<String>()) { $0.formUnion(split(String($1))) }, all = own.union(above)
        // The names of the tables say more than the name of the file.
        let base = isBeside && FileManager.default.fileExists(atPath: folder + "/" + name) ? folder + "/" + name : path
        if let kind = Base.read(base) {
            guard all.isDisjoint(with: work) || kind == .inner && own.isDisjoint(with: work) && talks else { return nil }
            // Most of its tables are the program's: that is enough only when its name says so too.
            return kind == .inner || kind == .mostly && (talks || !all.isDisjoint(with: memory)) || talks && kind == .unknown ? .innerBase : nil
        }
        guard all.isDisjoint(with: work) else { return nil }
        if talks, HandMade.isMachines(name) || endings.contains(ending), !HandMade.isNamed(name) { return .innerState }
        guard endings.contains(ending), !HandMade.isNamed(name), !all.isDisjoint(with: memory) else { return nil }
        // A text is a record of the program only when it is called so.
        if ending == "txt", own.isDisjoint(with: ["log", "critlog", "telemetry", "crash", "report"]) { return nil }
        return .innerState
    }

    /// A database of many small files, whose names say nothing: the folders say for what it is.
    static func isMemory(_ folder: String, home: String, _ owner: OriginContents.Owner) -> Bool {
        if owner.isCourier { return false }
        let all = way(folder + "/x", home: home).reduce(into: Set<String>()) { $0.formUnion(split(String($1))) }
        return all.isDisjoint(with: work) && (owner.talks || !all.isDisjoint(with: memory))
    }

    /// Somebody builds something here, or it came whole from elsewhere: what the files in it are called says nothing about the program.
    static func isProject(_ names: Set<String>) -> Bool { !names.isDisjoint(with: projects) || names.contains { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".sln") || $0.hasSuffix(".csproj") || $0.hasSuffix(".uproject") } }
    /// The paper a tool builds from.
    static func hasManifest(_ names: Set<String>) -> Bool { !names.isDisjoint(with: ["package.json", "Cargo.toml", "go.mod", "pyproject.toml", "requirements.txt", "composer.json", "Gemfile", "Podfile", "Package.swift", "pubspec.yaml"]) }
    private static let projects: Set<String> = ["package.json", "Cargo.toml", "go.mod", "pyproject.toml", "requirements.txt", "setup.py", "Makefile", "CMakeLists.txt", "build.gradle", "build.gradle.kts", "Package.swift", "pom.xml", "composer.json", "Gemfile", "Podfile", "pubspec.yaml", "Dockerfile", "docker-compose.yml",
        "src", "SKILL.md", "AndroidManifest.xml", "index.html", ".gitignore", ".idea", ".vscode", ".editorconfig", "README.md", "README.txt", "Assets", "ProjectSettings"]
    /// An editor puts every version of a file aside that was saved in it. They are the person's own files, whatever they are called there.
    static func isVersions(_ folder: String, _ names: Set<String>) -> Bool {
        names.contains("entries.json") && FileManager.default.contents(atPath: folder + "/entries.json").map { $0.count < 1 << 22 && $0.range(of: Data("\"resource\"".utf8)) != nil } == true
    }

    // MARK: Databases

    enum Base {
        case inner, mostly, work, unknown
        /// Only the names of the tables are read, and nothing is written beside it. nil: no database of this kind, or one nobody but its program can read.
        static func read(_ path: String) -> Base? {
            guard let f = FileHandle(forReadingAtPath: path), let head = try? f.read(upToCount: 16) else { return nil }
            try? f.close()
            guard head.starts(with: Data("SQLite format 3\0".utf8)) else { return nil }
            if let own = tables(path), !own.isEmpty { return kind(of: own) }
            // Made a moment ago: all of it still stands in the file beside it, and only a copy of both can be read without writing there.
            var st = stat()
            guard stat(path + "-wal", &st) == 0, st.st_size > 0, st.st_size < 1 << 26, stat(path, &st) == 0, st.st_size < 1 << 26 else { return .unknown }
            let folder = FileManager.default.temporaryDirectory.appending(path: "base-" + UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: folder) }
            guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil,
                  (try? FileManager.default.copyItem(atPath: path, toPath: folder.path + "/x")) != nil, (try? FileManager.default.copyItem(atPath: path + "-wal", toPath: folder.path + "/x-wal")) != nil else { return .unknown }
            return tables(folder.path + "/x", isCopy: true).map(kind) ?? .unknown
        }
        private static func tables(_ path: String, isCopy: Bool = false) -> [String]? {
            guard let at = path.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "?#%").inverted.intersection(.urlPathAllowed)) else { return nil }
            var db: OpaquePointer?, all: OpaquePointer?
            defer { sqlite3_finalize(all); sqlite3_close(db) }
            guard sqlite3_open_v2("file:\(at)" + (isCopy ? "" : "?mode=ro&immutable=1"), &db, (isCopy ? SQLITE_OPEN_READWRITE : SQLITE_OPEN_READONLY) | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK,
                  sqlite3_prepare_v2(db, "SELECT name FROM sqlite_master WHERE type='table'", -1, &all, nil) == SQLITE_OK else { return nil }
            var tables: [String] = []
            while sqlite3_step(all) == SQLITE_ROW, tables.count < 400 { if let c = sqlite3_column_text(all, 0) { tables.append(String(cString: c)) } }
            return tables
        }
        static func kind(of tables: [String]) -> Base {
            // The parts of a search index, and what the database keeps about itself.
            let own = tables.filter { !$0.hasPrefix("sqlite_") && $0.wholeMatch(of: /.*_(fts\d?_)?(data|idx|content|docsize|segments|segdir|stat)/) == nil }
            let words = own.map(InnerData.split)
            if words.contains(where: { !$0.isDisjoint(with: workTables) }) { return .work }
            // The one table of an editor's state is called so in every program made of that editor.
            let count = zip(own, words).count { $0 == "ItemTable" || !$1.isDisjoint(with: innerTables) }
            return own.isEmpty ? .unknown : count == own.count ? .inner : count * 2 > own.count ? .mostly : .unknown
        }
    }

    // MARK: What was delivered

    private static let parts: Set<String> = ["", "js", "mjs", "cjs", "jsx", "ts", "tsx", "json", "map", "css", "scss", "sass", "less", "vue", "svelte", "html", "htm", "wasm", "node", "dylib", "asar", "md", "txt", "toml", "yml", "yaml", "plist", "strings", "scm", "svg", "png", "ico", "icns", "gif", "jpg", "jpeg", "webp", "woff", "woff2", "ttf", "otf", "lock", "xml", "xcu", "py", "pyc", "lua", "crx", "pak", "dat", "bin", "fingerprint", "tflite", "kef", "cur", "properties", "log"]
    /// Its paper says where everybody can take it from.
    static func isPublished(_ folder: String, _ names: Set<String>) -> Bool {
        for n in ["package.json", "manifest.json", "Info.json"] where names.contains(n) {
            if let j = FileManager.default.contents(atPath: folder + "/" + n).flatMap({ try? JSONSerialization.jsonObject(with: $0) }) as? [String: Any], ["ghRepo", "repository", "update_url"].contains(where: { ((j[$0] as? [String: Any])?["url"] ?? j[$0]) as? String != nil }) { return true }
        }
        return names.contains("extension.toml") && (try? String(contentsOfFile: folder + "/extension.toml", encoding: .utf8))?.contains(/(?m)^repository *= *"http/) == true
    }
    /// A part of the program, or one that was added to it: all of it came in one minute, with a paper that says what it is, and never changed since. Nobody writes anything that way.
    static func isDelivered(_ folder: String, _ names: Set<String>) -> Bool {
        guard !names.isDisjoint(with: ["package.json", "manifest.json", "Info.json", "extension.toml"]) else { return false }
        var st = stat()
        guard lstat(folder, &st) == 0 else { return false }
        return isOfParts(folder, by: Double(st.st_birthtimespec.tv_sec) + 60)
    }
    /// Nothing but what programs are made of. `by`: and all of it there by then.
    static func isOfParts(_ folder: String, by came: Double = .infinity) -> Bool {
        var queue = [folder], count = 0, st = stat()
        while let f = queue.popLast() {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: f)) ?? []
            for n in names where n != ".DS_Store" {
                if n == ".git" { return false }
                let p = f + "/" + n
                guard lstat(p, &st) == 0 else { return false }
                if Double(st.st_birthtimespec.tv_sec) > came { return false }
                // Another program inside of it is a part as a whole, and nobody keeps papers in one.
                if st.st_mode & S_IFMT == S_IFDIR { if n.hasSuffix(".app") || n.hasSuffix(".framework") { count += 1 } else { queue.append(p) }; continue }
                count += 1
                if Double(st.st_mtimespec.tv_sec) > came || !parts.contains((n.lowercased() as NSString).pathExtension) || OriginWitness.isSecret(p, n) { return false }
                if n.lowercased().hasSuffix(".log"), !Gallery.isPlainLog(p, among: names) { return false }
            }
        }
        return count > 1
    }

    // MARK: Guests

    /// What a program that stays has put into the folder of one that goes: the two talk with each other through it.
    /// It bears the name of the other one, or leads into it.
    static func isGuest(_ path: String, _ owner: OriginContents.Owner) -> Bool {
        let cut = path.lastIndex(of: "/") ?? path.startIndex, name = String(path[cut...].dropFirst()), isHost = path[..<cut].hasSuffix("/NativeMessagingHosts")
        // Asked of every file, and hardly one of them is called after a program.
        guard isHost || InnerName.tops.contains(String(name.lowercased().prefix { $0 != "." })) else { return false }
        if isHost, let d = FileManager.default.contents(atPath: path), let to = (try? JSONSerialization.jsonObject(with: d) as? [String: Any])?["path"] as? String, FileManager.default.fileExists(atPath: to) { return !owner.holds(to) }
        var id = name
        for end in [".json", ".plist", ".savedState", ".sock", ".log", ".db"] where id.hasSuffix(end) { id = String(id.dropLast(end.count)) }
        id = InnerName.core(id) { Surroundings.place(of: $0) != nil }
        guard InnerName.isInner(id), InnerName.tops.contains(String(id.prefix { $0 != "." })), !InnerName.isFile(id), !owner.isNamed(id) else { return false }
        return Surroundings.place(of: id).map { !$0.contains("/.Trash") && !$0.hasPrefix("/System/") && FileManager.default.fileExists(atPath: $0) && !owner.holds($0) } ?? false
    }
}
