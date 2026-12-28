import Darwin
import Foundation

/// A worktree that is gone, and all it takes to open it again.
public struct GoneWorktree: Sendable, Equatable, Codable, Identifiable {
    /// `keeping`: its files are being laid aside and nothing has been erased. Whoever finds that later puts everything back as it was.
    /// `opening`: git is opening it again.
    public enum State: String, Sendable, Codable { case keeping, gone, opening, back }
    public struct Kept: Sendable, Equatable, Codable {
        public let path: String, size: Int64
        /// Where a link pointed.
        let link: String?
    }
    public let id: UUID
    public let path: String, repository: String, branch: String?, head: String
    public let pull: Int?, stage: FinishedWork.Stage, way: FinishedWay
    /// What came back with it.
    public var size: Int64
    public var at: Date
    public var state = State.keeping
    /// The folder, moved out of its place, is still being erased.
    var isLeft = false
    /// Not all of its files could be put back yet.
    public internal(set) var owesFiles = false
    public internal(set) var files: [Kept] = []
    /// Large ones with the same contents in the main folder, by path.
    var same: [String] = []
    /// Submodules to be filled again. Not in records of older versions.
    var modules: [String]?
    /// Which folder it was, so that another one in its place is never taken for it.
    let mark: FileMark?

    public var name: String { FinishedWork.name(path, repository, branch) }
    /// Where the folder waits to be erased, beside its old place. A name nobody else would think of.
    var aside: URL { URL(filePath: path).deletingLastPathComponent().appending(path: ".cubeam-" + id.uuidString) }
    public var project: String { (repository as NSString).lastPathComponent }
    public func daysLeft(at now: Date = .now) -> Int { max(0, WorktreeShelf.days - Calendar30.days(from: at, to: now)) }
    #if DEBUG
    /// For pictures.
    public static func pretend(path: String, repository: String, size: Int64, at: Date, isBack: Bool) -> GoneWorktree {
        var g = GoneWorktree(id: UUID(), path: path, repository: repository, branch: nil, head: "", pull: nil, stage: .merged, way: .asked, size: size, at: at, mark: nil)
        g.state = isBack ? .back : .gone
        g.files = [.init(path: ".env", size: 100, link: nil)]
        return g
    }
    #endif
}

/// Days as a calendar counts them.
enum Calendar30 {
    static func days(from a: Date, to b: Date) -> Int {
        let c = Calendar.current
        return c.dateComponents([.day], from: c.startOfDay(for: a), to: c.startOfDay(for: b)).day ?? 0
    }
}

/// Small files of gone worktrees, `.env` and the like, and the way back. On this Mac only, for thirty days, and only the person may read them.
public struct WorktreeShelf: Sendable {
    public static let days = 30
    public let folder: URL
    public init(_ folder: URL) { self.folder = folder }
    public init(in w: Workspace, id: String) { folder = w.library.appending(path: "Application Support/\(id)/worktrees") }

    /// One at a time, over all programs of ours: each word of the menu bar starts another one. nil when somebody else is at it and `waits` is false.
    func alone<T>(waits: Bool = true, _ work: () throws -> T) throws -> T? {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let lock = open(folder.appending(path: "lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard lock >= 0 else { throw SafetyError.of(errno: errno) }
        // A program being started at this moment has a copy of it for an instant, so closing alone would not free it.
        defer { flock(lock, LOCK_UN); close(lock) }
        while flock(lock, waits ? LOCK_EX : LOCK_EX | LOCK_NB) != 0 {
            if errno == EWOULDBLOCK { return nil }
            guard errno == EINTR else { throw SafetyError.of(errno: errno) }
        }
        return try work()
    }

    private func place(_ id: UUID) -> URL { folder.appending(path: id.uuidString) }
    private func files(_ id: UUID) -> URL { place(id).appending(path: "files") }

    /// Newest first.
    public func all() -> [GoneWorktree] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.compactMap(UUID.init).compactMap(load).sorted { $0.at > $1.at }
    }
    public func load(_ id: UUID) -> GoneWorktree? {
        (try? Data(contentsOf: place(id).appending(path: "record.json"))).flatMap { try? JSONDecoder().decode(GoneWorktree.self, from: $0) }
    }
    func save(_ g: GoneWorktree) throws {
        try FileManager.default.createDirectory(at: place(g.id), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        chmod(folder.path, 0o700)
        // Secrets of projects have no business in a backup made by us.
        var values = URLResourceValues(), top = folder
        values.isExcludedFromBackup = true
        try? top.setResourceValues(values)
        try JSONEncoder().encode(g).write(to: place(g.id).appending(path: "record.json"), options: .atomic)
    }

    /// Lays the small files aside and reads each of them back. Throws, and keeps nothing, when a single one did not arrive whole.
    func keep(_ work: FinishedWork, _ own: OwnFiles, way: FinishedWay, now: Date = .now) throws -> GoneWorktree {
        var g = GoneWorktree(id: UUID(), path: work.path, repository: work.repository, branch: work.branch, head: work.head, pull: work.pull?.number, stage: work.stage ?? .sent, way: way,
                             size: work.size ?? 0, at: now, mark: FileMark(work.url))
        g.same = own.same
        g.modules = own.modules
        do {
            try save(g)
            for f in own.small {
                let from = work.url.appending(path: f.path), to = files(g.id).appending(path: f.path)
                try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                var st = stat()
                guard lstat(from.path, &st) == 0 else { throw SafetyError.changedSinceScan("Yana özgarmoqda") }
                switch st.st_mode & S_IFMT {
                case S_IFLNK: g.files.append(.init(path: f.path, size: 0, link: try FileManager.default.destinationOfSymbolicLink(atPath: from.path)))
                case S_IFREG:
                    try Self.copy(from, to)
                    guard FileManager.default.contentsEqual(atPath: from.path, andPath: to.path) else { throw SafetyError.changedSinceScan("Yana özgarmoqda") }
                    g.files.append(.init(path: f.path, size: Int64(st.st_size), link: nil))
                // A socket or a pipe is only a meeting place of running programs.
                default: break
                }
            }
            try save(g)
            return g
        } catch { drop(g.id); throw error }
    }

    /// Shares its blocks with the first where the disk can do that, with all its rights and dates.
    private static func copy(_ from: URL, _ to: URL) throws {
        guard copyfile(from.path, to.path, nil, copyfile_flags_t(COPYFILE_ALL | COPYFILE_CLONE | COPYFILE_NOFOLLOW)) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }

    /// Puts them where they were. A file that is there already stays as it is.
    func putFiles(of g: GoneWorktree) throws {
        let fm = FileManager.default, root = URL(filePath: g.path)
        func free(_ path: String) throws -> URL? {
            let to = root.appending(path: path)
            guard !path.split(separator: "/").contains(".."), SafetyGuard.isInside(to, root), Remover.isGone(to) else { return nil }
            try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
            return to
        }
        // One that fails does not hold back the others.
        var trouble: Error?
        for f in g.files {
            do {
                guard let to = try free(f.path) else { continue }
                if let link = f.link { try fm.createSymbolicLink(atPath: to.path, withDestinationPath: link) } else { try Self.copy(files(g.id).appending(path: f.path), to) }
            } catch { trouble = trouble ?? error }
        }
        for path in g.same {
            let from = URL(filePath: g.repository).appending(path: path)
            do { if fm.fileExists(atPath: from.path), let to = try free(path) { try Self.copy(from, to) } } catch { trouble = trouble ?? error }
        }
        if let trouble { throw trouble }
    }

    // MARK: Forgetting

    /// Everything of one record. Only ever a folder of this shelf, named by a number of its own.
    public func drop(_ id: UUID) { try? FileManager.default.removeItem(at: place(id)) }
    /// After thirty days nobody can go back any more, and those that did have no need to.
    public func forgetOld(now: Date = .now) {
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        _ = try? alone(waits: false) {
            for g in all() where g.state != .keeping && g.state != .opening && !g.isLeft && Calendar30.days(from: g.at, to: now) >= Self.days { drop(g.id) }
        }
    }
    /// The kept files go now. The worktrees can still be opened again, without them.
    public func forgetFiles() {
        _ = try? alone {
            for var g in all() where g.state != .keeping {
                try? FileManager.default.removeItem(at: files(g.id))
                (g.files, g.owesFiles) = ([], false)
                try? save(g)
            }
        }
    }
    /// What came back with it is known only when all of them were measured together.
    func note(_ id: UUID, size: Int64) {
        _ = try? alone { if var g = load(id) { g.size = size; try save(g) } }
    }
    public var keptBytes: Int64 { all().reduce(0) { $0 + $1.files.reduce(0) { $0 + $1.size } } }
}
