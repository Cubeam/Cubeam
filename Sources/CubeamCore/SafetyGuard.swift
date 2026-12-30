import Foundation

public enum SafetyError: Error, Equatable, LocalizedError {
    case outsideAllowedArea, protectedPlace, missing, notAWorktree, changedSinceScan(Phrase), appIsRunning, notClosed, noPermission, noPassword, toolFailed, inUse, placeTaken, lockedPlace, fileLocked, halfErased
    case noRoom, readOnly, noTrash, macOSFailed(Int)

    public var errorDescription: String? {
        switch self {
        case .outsideAllowedArea: tr("Ruxsat etilgan joydan taşqarida")
        case .protectedPlace: tr("Himoyalangan joy")
        case .missing: tr("Topilmadi, allaqaçon öçirilgan")
        case .notAWorktree: tr("Bu loyiha nusxasi emas")
        case .changedSinceScan(let why): tr("Tekşiruvdan keyin özgargan: \(why)")
        case .appIsRunning: tr("Ilova oçiq. Avval uni yoping")
        case .notClosed: tr("Ilova yopilmadi, şuning uçun joyida qoldi")
        case .noPermission: tr("macOS ruxsat bermadi")
        case .noPassword: tr("Parol kiritilmadi")
        case .lockedPlace: tr("Himoyalangan joydan olingan. Finder orqali qaytariş kerak")
        case .fileLocked: tr("Qulflangan. Finderʼda qulfini oçiş kerak")
        case .halfErased: tr("Bir qismi öçirilgan. Kerak bölganda qayta yaratiladi")
        case .inUse: tr("Hozir işlatilmoqda. Keyinroq qayta urinib köring")
        case .placeTaken: tr("Örnida yangi fayl bor")
        case .toolFailed: tr("Tegişli dastur öçira olmadi")
        case .noRoom: tr("Diskda joy yetmadi")
        case .readOnly: tr("Diskka yoziş mumkin emas")
        case .noTrash: tr("Bu diskda Savat yöq")
        case .macOSFailed(let code): tr("macOS amalni bajara olmadi, xato \(code)")
        }
    }

    /// What an error of macOS comes to. Its own words are in another language and speak of file names, and "not allowed" is said only where it was that:
    /// whoever reads it goes to the settings, which helps nobody whose disk is full.
    public static func of(_ error: any Error) -> SafetyError {
        if let own = error as? SafetyError { return own }
        var next: NSError? = error as NSError, depth = 0
        while let e = next, depth < 5 {
            if let known = known(e) { return known }
            (next, depth) = (e.userInfo[NSUnderlyingErrorKey] as? NSError, depth + 1)
        }
        return .macOSFailed((error as NSError).code)
    }
    /// The same for a call that only leaves a number behind.
    static func of(errno code: Int32) -> SafetyError { of(NSError(domain: NSPOSIXErrorDomain, code: Int(code))) }
    /// The app's own words, or what the error of macOS comes to.
    public static func words(_ error: any Error) -> String { (isForeign(error) ? of(error) : error).localizedDescription }
    static func isForeign(_ error: any Error) -> Bool { [NSCocoaErrorDomain, NSPOSIXErrorDomain, NSOSStatusErrorDomain].contains((error as NSError).domain) }

    private static func known(_ e: NSError) -> SafetyError? {
        switch e.domain {
        case NSCocoaErrorDomain:
            switch CocoaError.Code(rawValue: e.code) {
            case .fileWriteNoPermission, .fileReadNoPermission: .noPermission
            case .fileWriteOutOfSpace: .noRoom
            case .fileWriteVolumeReadOnly: .readOnly
            case .fileNoSuchFile, .fileReadNoSuchFile: .missing
            case .fileLocking: .inUse
            case .featureUnsupported: .noTrash
            default: nil
            }
        case NSPOSIXErrorDomain:
            switch Int32(e.code) {
            case EACCES, EPERM: .noPermission
            case ENOSPC, EDQUOT: .noRoom
            case EROFS: .readOnly
            case ENOENT: .missing
            case EBUSY, ETXTBSY: .inUse
            default: nil
            }
        // Numbers that the Finder and the Trash have had since before macOS.
        case NSOSStatusErrorDomain:
            switch e.code {
            case -5000, -54, -61: .noPermission
            case -34: .noRoom
            case -44, -46: .readOnly
            case -43: .missing
            case -47: .inUse
            default: nil
            }
        default: nil
        }
    }
}

/// The single gate every removal passes, checked again at the moment of removal.
public struct SafetyGuard: Sendable {
    let workspace: Workspace
    public init(_ workspace: Workspace) { self.workspace = workspace }

    /// Real location of the item itself: links in parent folders are resolved, the last component is not.
    static func canonical(_ url: URL) -> URL {
        Workspace.real(url.deletingLastPathComponent()).appending(path: url.lastPathComponent)
    }

    static func isInside(_ url: URL, _ folder: URL) -> Bool {
        let base = Workspace.real(folder).path
        return url.path.hasPrefix(base.hasSuffix("/") ? base : base + "/")
    }

    public func check(_ item: CleanItem) throws {
        if case .tool(let job) = item.kind {
            guard item.verdict != .blocked, job.isValid else { throw SafetyError.protectedPlace }
            return
        }
        if case .pieces(let pieces) = item.kind {
            guard item.verdict != .blocked, !pieces.parts.isEmpty else { throw SafetyError.protectedPlace }
            for p in pieces.parts {
                let url = URL(filePath: p.path)
                guard !p.path.contains("/../"), AgentScanner.allows(url, pieces.sort, in: workspace) else { throw SafetyError.outsideAllowedArea }
                var st = stat()
                // One that is gone already is left out later. A link never goes.
                if lstat(p.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFLNK { throw SafetyError.protectedPlace }
            }
            return
        }
        if case .trace(let trace) = item.kind {
            guard item.verdict != .blocked, !trace.parts.isEmpty else { throw SafetyError.protectedPlace }
            for p in trace.parts { try check(p, of: trace) }
            return
        }
        let name = item.url.lastPathComponent
        guard !name.isEmpty, name != ".", name != "..", name != "/" else { throw SafetyError.protectedPlace }
        let url = Self.canonical(item.url)
        var st = stat()
        guard lstat(url.path, &st) == 0 else { throw SafetyError.missing }
        guard item.verdict != .blocked else { throw SafetyError.protectedPlace }

        let home = workspace.home, freezers = Workspace.freezerNames.map { Workspace.real(home.appending(path: $0)) }
        // What lies in the freezer is the only copy of somebody's work. One kind may go: a copy whose project is back.
        if case .thawed = item.kind {
            guard freezers.contains(where: { url.deletingLastPathComponent().path == $0.path }), !name.hasPrefix(".") else { throw SafetyError.outsideAllowedArea }
            guard (st.st_mode & S_IFMT) == S_IFDIR else { throw SafetyError.protectedPlace }
            return
        }
        guard freezers.allSatisfy({ url.path != $0.path && !Self.isInside(url, $0) && !Self.isInside($0, url) }) else { throw SafetyError.protectedPlace }
        switch item.kind {
        case .junk:
            guard JunkScanner.roots(in: workspace).contains(where: { Self.isInside(url, $0.url) })
            else { throw SafetyError.outsideAllowedArea }
        case .largeFile:
            guard Self.isInside(url, home) else { throw SafetyError.outsideAllowedArea }
            // The one thing in Library that is the person's own and stands in this list: a whole copy of their phone.
            if PhoneBackups.isOne(url, in: workspace) { return }
            let relative = url.path.dropFirst(home.path.count + 1).split(separator: "/")
            guard relative.first != "Library", !relative.contains(where: { $0.hasPrefix(".") })
            else { throw SafetyError.protectedPlace }
            // A single file, a bundle that Finder shows as one file, or the folder a tool builds into. Never any other folder.
            if (st.st_mode & S_IFMT) == S_IFDIR, !LargeFileScanner.isBundle(url), !ToolParts.isBuildFolder(url) { throw SafetyError.protectedPlace }
            // Nor a part of an SDK, also when it was found in another way or before it was known for one.
            if ToolParts.holds(url, home: home) { throw SafetyError.protectedPlace }
        case .copy(let twin):
            guard EverydayFiles.isOrdinary(url.path, home: home) else { throw SafetyError.outsideAllowedArea }
            // A second name of one file is not a second copy.
            guard (st.st_mode & S_IFMT) == S_IFREG, st.st_nlink == 1, !twin.others.isEmpty else { throw SafetyError.protectedPlace }
        case .application(let id):
            guard workspace.applicationFolders.contains(where: { Self.isInside(url, $0) }), url.pathExtension == "app"
            else { throw SafetyError.outsideAllowedArea }
            guard !id.hasPrefix("com.apple.") else { throw SafetyError.protectedPlace }
        case .worktree:
            guard Self.isInside(url, home) else { throw SafetyError.outsideAllowedArea }
            guard Self.isLinkedWorktree(url) else { throw SafetyError.notAWorktree }
        case .buildCache(let worktree):
            guard Self.isInside(url, home), Self.isInside(url, worktree) else { throw SafetyError.outsideAllowedArea }
            guard Self.isLinkedWorktree(worktree) else { throw SafetyError.notAWorktree }
            guard (st.st_mode & S_IFMT) == S_IFDIR, WorktreeScanner.isCacheFolder(url, listed: true) else { throw SafetyError.protectedPlace }
        case .developer:
            guard Self.isInside(url, home), DeveloperScanner.place(of: url, in: workspace) != nil else { throw SafetyError.outsideAllowedArea }
            guard (st.st_mode & S_IFMT) != S_IFLNK else { throw SafetyError.protectedPlace }
        case .simulator(let id):
            guard UUID(uuidString: id) != nil, name == id,
                  url.deletingLastPathComponent().path == Workspace.real(DeveloperScanner.simulatorFolder(in: workspace)).path
            else { throw SafetyError.outsideAllowedArea }
            guard (st.st_mode & S_IFMT) == S_IFDIR else { throw SafetyError.protectedPlace }
        case .agent:
            guard AgentScanner.spot(of: url, in: workspace) != nil else { throw SafetyError.outsideAllowedArea }
            guard (st.st_mode & S_IFMT) != S_IFLNK else { throw SafetyError.protectedPlace }
        case .project:
            guard Self.isInside(url, home) else { throw SafetyError.outsideAllowedArea }
            let relative = url.path.dropFirst(home.path.count + 1).split(separator: "/").map(String.init)
            guard relative.first != "Library", !relative.contains(where: { $0.hasPrefix(".") }), relative.count > 1 || !ProjectScanner.ordinary.contains(relative[0]),
                  (st.st_mode & S_IFMT) == S_IFDIR, url.path == item.url.path else { throw SafetyError.protectedPlace }
        case .launcher(let proof): try check(url, st, launching: proof)
        case .tool, .pieces, .trace, .thawed: break
        }
    }

    /// One place a program left something in. One that is gone already is left out later.
    private func check(_ part: Trace.Part, of trace: Trace) throws {
        let given = URL(filePath: part.path), name = given.lastPathComponent, url = Self.canonical(given)
        guard !name.isEmpty, name != ".", name != "/", !given.pathComponents.contains("..") else { throw SafetyError.protectedPlace }
        guard !trace.bundleID.lowercased().hasPrefix("com.apple."), OriginPlaces.holds(url, in: workspace) else { throw SafetyError.outsideAllowedArea }
        let freezers = Workspace.freezerNames.map { Workspace.real(workspace.home.appending(path: $0)) }
        guard freezers.allSatisfy({ url.path != $0.path && !Self.isInside(url, $0) && !Self.isInside($0, url) }) else { throw SafetyError.protectedPlace }
        var st = stat()
        // A link never goes.
        if lstat(url.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFLNK { throw SafetyError.protectedPlace }
    }

    /// Cubeam itself or a place it keeps its own things in, for whoever takes it off the Mac. Exactly these (`OwnTraces.places`), and nothing the person made is among them.
    func check(own given: URL, of id: String) throws {
        let ids = OwnTraces.ids(of: id), url = Self.canonical(given)
        guard !ids.isEmpty, !given.pathComponents.contains("..") else { throw SafetyError.protectedPlace }
        var st = stat()
        guard lstat(url.path, &st) == 0 else { throw SafetyError.missing }
        guard (st.st_mode & S_IFMT) != S_IFLNK else { throw SafetyError.protectedPlace }
        // First the places: "uz.cubeam.app" is a folder of data, and ends like an app.
        if OwnTraces.places(of: ids, in: workspace).contains(where: { Self.canonical($0).path == url.path }) { return }
        guard url.pathExtension == "app", (st.st_mode & S_IFMT) == S_IFDIR, let its = AppScanner.bundleID(url) else { throw SafetyError.outsideAllowedArea }
        guard its == id else { throw SafetyError.protectedPlace }
    }

    /// An empty folder a program had made. The folders that are everybody's stay, empty or not.
    func allowsTidying(_ folder: URL) -> Bool {
        let url = Self.canonical(folder)
        var st = stat()
        return OriginPlaces.holds(url, in: workspace) && lstat(url.path, &st) == 0 && st.st_mode & S_IFMT == S_IFDIR && st.st_uid == getuid()
    }

    /// A linked worktree has a `.git` *file*. A main repository has a folder and is never touched.
    private static func isLinkedWorktree(_ url: URL) -> Bool {
        var g = stat()
        return lstat(url.appending(path: ".git").path, &g) == 0 && (g.st_mode & S_IFMT) == S_IFREG
    }
}
