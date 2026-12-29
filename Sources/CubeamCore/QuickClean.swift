import Foundation

/// The clean-up of the menu bar. The main window leaves a list of what is surely safe, the panel moves exactly that to the Trash with one press,
/// and there it waits for a second one: back to its place, or erased. Everything goes through the same `Remover` as in the main window.
public struct QuickClean: Sendable {
    /// One line of what the main program tells the panel while it works, and the last one says how it ended.
    public struct Step: Codable, Sendable, Equatable {
        public var done: Int64, total: Int64
        /// Nothing more comes after this one.
        public var isOver = false
        /// How many things could not be done. Those that a stop has spared are not among them.
        public var failed = 0
        /// Why most of them could not: macOS did not allow it, or else in words.
        public var isForbidden = false, why = ""
        /// All that lies in the Trash because of the panel, also from earlier: this much an erasing takes and this much comes back.
        public var waits: Int64 = 0
        public init(done: Int64, total: Int64, isOver: Bool = false, failed: Int = 0, waits: Int64 = 0) { self.done = done; self.total = total; self.isOver = isOver; self.failed = failed; self.waits = waits }
    }
    private struct Order: Codable { var version: String, at: Date, items: [CleanItem] }
    private struct Line: Codable {
        struct Move: Codable { let from: String, to: String, mark: FileMark? }
        let item: CleanItem, moves: [Move]
    }

    private let workspace: Workspace, remover: Remover, folder: URL, version: String
    /// Hears what was erased for good and what could not be moved.
    public var ended: @Sendable (_ freed: [CleanItem], _ failed: [RemovalFailure]) -> Void = { _, _ in }
    /// `version`: a list belongs to one version of the app, like every list that is kept.
    public init(_ w: Workspace, id: String, version: String, git: Git?, runningApps: @escaping @Sendable () -> Set<String>) {
        workspace = w
        self.version = version
        remover = Remover(w, git: git, runningApps: runningApps)
        folder = Self.folder(in: w, id: id)
    }
    private static func folder(in w: Workspace, id: String) -> URL { w.library.appending(path: "Application Support/\(id)") }
    private var orderFile: URL { folder.appending(path: "quick.json") }
    private var trashFile: URL { folder.appending(path: "quick-trash.json") }

    /// What one press may move without a look at the list: surely safe, by way of the Trash, and without closing an app or asking for a password.
    public static func fits(_ i: CleanItem) -> Bool {
        guard i.verdict == .safe, !i.asksPassword, i.appID == nil, i.size > 0 else { return false }
        return switch i.kind {
        case .junk, .worktree, .buildCache, .developer, .simulator, .agent, .pieces: true
        // Its own program deletes it at once, the frozen have a way of their own, and files of the person are never sure.
        case .tool, .project, .thawed, .largeFile, .copy, .application, .trace, .launcher: false
        }
    }

    /// Something the panel could have moved, and it is not in its place any more.
    public static func hasGone(_ i: CleanItem) -> Bool { fits(i) && i.places.allSatisfy { Remover.isGone(URL(filePath: $0)) } }

    // MARK: One at a time

    /// The panel, a second menu bar and the main window may all want to write down what waits in the Trash, and the last one would drop what the others wrote.
    /// The lock goes with the process that holds it.
    public final class Turn: Sendable {
        private let fd: Int32
        fileprivate init?(_ file: URL) {
            fd = open(file.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
            guard fd >= 0 else { return nil }
            while flock(fd, LOCK_EX) != 0 { guard errno == EINTR else { close(fd); return nil } }
        }
        public func end() { flock(fd, LOCK_UN); close(fd) }
    }
    /// Waits until the others are done, so never on the main thread.
    public static func turn(in w: Workspace, id: String) -> Turn? {
        let folder = folder(in: w, id: id)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return Turn(folder.appending(path: "quick.lock"))
    }

    // MARK: The list

    public func leave(_ items: [CleanItem], at: Date) { write(Order(version: version, at: at, items: items.filter(Self.fits)), to: orderFile) }
    /// Empty when there is none, or when it is from another version or too old.
    public var items: [CleanItem] { order?.items ?? [] }
    public var hasList: Bool { order != nil }
    private var order: Order? {
        guard let o: Order = read(orderFile), o.version == version, o.at.timeIntervalSinceNow > -14 * 86_400 else { return nil }
        return o
    }

    // MARK: The Trash

    /// Moved there by the panel, and still there.
    public var waiting: [Removed] { Self.waiting(trashFile) }
    public static func waiting(in w: Workspace, id: String) -> [Removed] { waiting(folder(in: w, id: id).appending(path: "quick-trash.json")) }
    private static func waiting(_ file: URL) -> [Removed] {
        guard let data = try? Data(contentsOf: file), let lines = try? JSONDecoder().decode([Line].self, from: data) else { return [] }
        return lines.map { l in Removed(item: l.item, moves: l.moves.map { .init(from: URL(filePath: $0.from), to: URL(filePath: $0.to), mark: $0.mark) }) }.filter(\.isThere)
    }
    private func keep(_ all: [Removed]) {
        guard !all.isEmpty else { try? FileManager.default.removeItem(at: trashFile); return }
        write(all.map { r in Line(item: r.item, moves: r.moves.map { .init(from: $0.from.path, to: $0.to.path, mark: $0.mark) }) }, to: trashFile)
    }

    // MARK: The work

    /// The meter tells how far it is and can stop it after the thing under way.
    public func move(_ meter: EraseMeter) async -> Step {
        guard let order else { return Step(done: 0, total: 0, isOver: true, waits: Self.sum(waiting)) }
        let all = CleanItem.inOrder(CleanItem.once(order.items))
        var moved = waiting, done: Int64 = 0, gone: Set<String> = [], failed: [String] = [], failures: [RemovalFailure] = []
        for item in all where !meter.wasStopped {
            meter.begin(item)
            defer { meter.end() }
            // Made anew by a list of another day, perhaps, but nothing here goes unless it still fits.
            guard Self.fits(item) else { gone.insert(item.id); continue }
            do {
                let r = try await remover.moveToTrash(item)
                gone.insert(item.id)
                done += item.size
                // Whatever happens to this program, the way back is written down.
                if !r.moves.isEmpty { moved.append(r); keep(moved) }
            } catch SafetyError.missing { gone.insert(item.id) } catch {
                let failure = RemovalFailure(item: item, error)
                failed.append(failure.reason)
                failures.append(failure)
                // It has changed since the list was read, so it is not tried again before another look.
                if !failure.canRetry { gone.insert(item.id) }
            }
        }
        write(Order(version: order.version, at: order.at, items: order.items.filter { !gone.contains($0.id) }), to: orderFile)
        ended([], failures)
        var end = Step(done: done, total: order.items.reduce(0) { $0 + $1.size }, isOver: true, failed: failed.count, waits: Self.sum(moved))
        end.why = Dictionary(failed.map { ($0, 1) }, uniquingKeysWith: +).max { ($0.value, $1.key) < ($1.value, $0.key) }?.key ?? ""
        end.isForbidden = !failed.isEmpty && failed.allSatisfy { $0 == end.why } && end.why == SafetyError.noPermission.localizedDescription
        return end
    }
    private static func sum(_ all: [Removed]) -> Int64 { all.reduce(0) { $0 + $1.item.size } }

    /// Everything the panel has moved, back to its place and back on the list.
    public func putBack() -> Step {
        let all = waiting, total = Self.sum(all)
        var left: [Removed] = [], back: [CleanItem] = []
        // The last one first, as in the main window: a folder made anew for one must not stand in the way of another.
        for r in all.reversed() { do { try remover.putBack(r); back.append(r.item) } catch { left.insert(r, at: 0) } }
        keep(left)
        if !back.isEmpty { write(Order(version: version, at: order?.at ?? .now, items: items + back.reversed()), to: orderFile) }
        return Step(done: back.reduce(0) { $0 + $1.size }, total: total, isOver: true, failed: left.count, waits: Self.sum(left))
    }

    /// For good. `done` is what the disk has really got back, as far as macOS tells within a few seconds.
    public func erase(_ meter: EraseMeter) async -> Step {
        let all = waiting, total = Self.sum(all), home = workspace.home, before = DiskSpace.current(at: home)?.free
        var bytes: Int64 = 0, left: [Removed] = [], failed = 0, freed: [CleanItem] = []
        meter.watchSnapshots(at: home)
        for r in all {
            guard !meter.wasStopped else { left.append(r); continue }
            meter.begin(r.item)
            do { try remover.erase(r, meter); bytes += r.item.size; freed.append(r.item) } catch { left.append(r); failed += 1 }
            meter.end()
        }
        keep(left)
        ended(freed, [])
        bytes -= min(bytes, meter.held?.bytes ?? 0)
        guard bytes > 0, let before else { return Step(done: bytes, total: total, isOver: true, failed: failed, waits: Self.sum(left)) }
        var now = before
        for _ in 1...12 {
            try? await Task.sleep(for: .milliseconds(300))
            now = DiskSpace.current(at: home)?.free ?? now
            if now - before >= bytes / 10 * 9 { break }
        }
        // Other programs write meanwhile, so nearly all of it is all of it.
        return Step(done: now - before >= bytes / 10 * 9 ? bytes : max(0, now - before), total: total, isOver: true, failed: failed, waits: Self.sum(left))
    }

    private func read<T: Decodable>(_ file: URL) -> T? { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    private func write(_ v: some Encodable, to file: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(v).write(to: file, options: .atomic)
    }
}
