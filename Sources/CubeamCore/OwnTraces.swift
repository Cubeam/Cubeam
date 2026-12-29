import Foundation

/// Everything Cubeam itself has put on this Mac, for whoever wants it gone without a trace, and what stays because it is the person's own.
public struct OwnTraces: Sendable, Equatable {
    public struct Place: Sendable, Equatable {
        public let url: URL, size: Int64
        public init(url: URL, size: Int64) { self.url = url; self.size = size }
    }
    public struct Frozen: Sendable, Equatable {
        public let folder: URL, count: Int, size: Int64
        public init(folder: URL, count: Int, size: Int64) { self.folder = folder; self.count = count; self.size = size }
    }
    public var app: Place?
    /// Settings, histories, lists and caches.
    public var data: [Place] = []
    /// Keys of the assistant. They lie in the Keychain, which has no Trash.
    public var keys: [AIProvider] = []
    /// Worktrees that only Cubeam can open again.
    public var returnable = 0
    /// Frozen projects. They open without Cubeam as well.
    public var frozen: [Frozen] = []
    /// What Cubeam moved to the Trash and nobody has erased yet.
    public var waiting: Int64 = 0
    /// Anonymous data was sent from here, and what was sent is kept.
    public var hasShared = false
    public init() {}

    public var dataSize: Int64 { data.reduce(0) { $0 + $1.size } }
}

// MARK: Where they are

extension OwnTraces {
    /// The identifier this copy has and the one it had up to 0.23.0 (`OldName`). A trial copy finds only what a trial copy has left.
    static func ids(of id: String) -> [String] {
        let families = [OwnID.family, OldName.family]
        guard let family = families.first(where: { id.hasPrefix($0) }) else { return [] }
        let name = id.dropFirst(family.count)
        guard !name.isEmpty, name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") }), !name.hasPrefix("."), !name.contains("..") else { return [] }
        return [id] + families.filter { $0 != family }.map { $0 + name }
    }
    /// Without one whose app still stands beside this one: an old copy goes on needing its things.
    public static func leaving(_ id: String, _ app: URL?, in w: Workspace) -> [String] {
        let others = Set(AppScanner.bundles(in: w).filter { $0.0.path != app?.path }.map { $0.1 })
        return ids(of: id).filter { $0 == id || !others.contains($0) }
    }

    /// All the places the app or macOS keeps something of it under its identifier, whether anything is there or not. Nothing else is ever touched.
    static func places(of ids: [String], in w: Workspace) -> [URL] {
        let library = w.library
        func some(_ folder: String, _ isOurs: (String) -> Bool) -> [URL] {
            ((try? FileManager.default.contentsOfDirectory(atPath: library.appending(path: folder).path)) ?? []).filter(isOurs).sorted().map { library.appending(path: "\(folder)/\($0)") }
        }
        let names = ids.flatMap { [$0, $0 + ".menu"] }
        var all = names.flatMap { n in
            ["Application Support/\(n)", "Caches/\(n)", "Caches/\(n).sparkle", "HTTPStorages/\(n)", "HTTPStorages/\(n).binarycookies", "WebKit/\(n)", "Saved Application State/\(n).savedState", "Preferences/\(n).plist"]
                .map { library.appending(path: $0) }
        }
        all += some("Preferences/ByHost") { file in names.contains { file.hasPrefix($0 + ".") && file.hasSuffix(".plist") && UUID(uuidString: String(file.dropFirst($0.count + 1).dropLast(6))) != nil } }
        // What macOS wrote down when the app crashed. The first line says whose it is.
        for folder in ["Logs/DiagnosticReports", "Logs/DiagnosticReports/Retired"] {
            all += some(folder) { $0.hasSuffix(".ips") }.filter { crashed($0).map(names.contains) == true }
        }
        // A note that it has crashed before, under the name of the program.
        let programs = (ids.contains(OwnID.app) ? ["Cubeam", "CubeamMenu"] : []) + (ids.contains { $0 == OldName.id(before: OwnID.app) } ? [OldName.app, OldName.app + "Menu"] : [])
        all += some("Application Support/CrashReporter") { file in programs.contains { file.hasPrefix($0 + "_") && file.hasSuffix(".plist") && UUID(uuidString: String(file.dropFirst($0.count + 1).dropLast(6))) != nil } }
        // Compiled drawings, and the place between a protected folder and the Trash: in folders of macOS that only the real Mac has.
        if let caches = w.system(_CS_DARWIN_USER_CACHE_DIR) { all += names.map { caches.appending(path: $0) } }
        if let passing = w.system(_CS_DARWIN_USER_TEMP_DIR) { all += names.flatMap { [passing.appending(path: $0), passing.appending(path: $0 + ".moving")] } }
        return all
    }
    private static func crashed(_ report: URL) -> String? {
        guard let file = try? FileHandle(forReadingFrom: report) else { return nil }
        defer { try? file.close() }
        guard let start = try? file.read(upToCount: 4096), let line = start.split(separator: 10).first else { return nil }
        return (try? JSONSerialization.jsonObject(with: line) as? [String: Any])?["bundleID"] as? String
    }

    /// Everything but the keys and what waits in the Trash, which the app itself knows. Reads whole folders, so not on the main thread.
    public static func look(_ id: String, app: URL, in w: Workspace) -> OwnTraces {
        var t = OwnTraces()
        func place(_ url: URL) -> Place? { Remover.isGone(url) ? nil : Place(url: url, size: (try? TreeWalker.measure(url).size) ?? 0) }
        t.app = place(app)
        t.data = places(of: leaving(id, app, in: w), in: w).compactMap(place)
        t.returnable = WorktreeShelf(in: w, id: id).all().filter { $0.state == .gone }.count
        t.frozen = Dictionary(grouping: Freezer(w).list()) { $0.folder.deletingLastPathComponent().path }.sorted { $0.key < $1.key }
            .map { Frozen(folder: URL(filePath: $0.key), count: $0.value.count, size: $0.value.reduce(0) { $0 + $1.archiveSize }) }
        t.hasShared = ShareKeeper(ShareKeeper.file(in: w, id: id), terms: 0).load().sentAt != nil
        return t
    }

    // MARK: Taking them away

    /// Programs of ours that are at work beside this one: a clean-up of the panel, the daily look, the diary.
    public static func others(in app: URL) -> [pid_t] {
        let base = Workspace.real(app).path + "/"
        return Programs.now().all.filter { $0.name.hasPrefix(base) }.map(\.pid)
    }
    /// Only what reads is asked to stop, the diary and a check of the panel: what they read goes in any case. Anything else finishes its work, and `tell` hears what that is,
    /// by the words each was started with. Gives back what was still there when it took too long.
    public static func waitForOthers(in app: URL, limit: Double, onlyReads: @Sendable ([String]) -> Bool, tell: @MainActor @Sendable ([[String]]) -> Void = { _ in }) async -> [[String]] {
        let end = Date.now.addingTimeInterval(limit)
        for pid in others(in: app) where onlyReads(ProcessTable.words(of: pid)) { kill(pid, SIGTERM) }
        while true {
            let left = others(in: app).map { ProcessTable.words(of: $0) }
            guard !left.isEmpty, Date.now < end else { return left }
            // One that is ending at this moment has no words any more.
            await tell(left.filter { !$0.isEmpty && !onlyReads($0) })
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    /// Once the app itself has gone: what it kept follows it to the Trash. Gives back what could not go.
    public static func clear(_ id: String, app: URL, in w: Workspace) async -> [URL] {
        var left: [URL] = []
        for url in places(of: leaving(id, app, in: w), in: w) where !Remover.isGone(url) {
            do { _ = try await Remover(w, git: nil, runningApps: { [] }).moveOwn(url, of: id) } catch { left.append(url) }
        }
        // The folder of the freezer when nothing is frozen. `rmdir` takes only what is empty.
        for freezer in w.freezers where ((try? FileManager.default.contentsOfDirectory(atPath: freezer.path)) ?? ["?"]).allSatisfy({ $0 == ".DS_Store" }) {
            unlink(freezer.path + "/.DS_Store")
            rmdir(freezer.path)
        }
        return left
    }
    /// The settings: macOS holds them in memory as well, and would write them down again.
    public static func forgetSettings(_ id: String, app: URL, in w: Workspace) {
        for name in leaving(id, app, in: w).flatMap({ [$0, $0 + ".menu"] }) { UserDefaults.standard.removePersistentDomain(forName: name) }
    }
    /// Its lines in System Settings, the access to the whole disk among them. macOS takes the word only for an app it knows: right after the move to the Trash it still does, some moments later no more.
    public static func forgetPermissions(_ id: String, app: URL, in w: Workspace) {
        for name in leaving(id, app, in: w).flatMap({ [$0, $0 + ".menu"] }) { _ = Shell.run("/usr/bin/tccutil", ["reset", "All", name], limit: 10) }
    }
}

extension Workspace {
    /// The folders macOS keeps for this person outside the home folder. nil for a pretend Mac.
    func system(_ which: Int32) -> URL? {
        guard home.path == Self.real(FileManager.default.homeDirectoryForCurrentUser).path else { return nil }
        var path = [CChar](repeating: 0, count: Int(PATH_MAX))
        guard confstr(which, &path, path.count) > 0 else { return nil }
        return Self.real(URL(filePath: ProcessTable.string(path)))
    }
}
