import Foundation

/// The clean-up of the menu bar. The main window or a reading for the panel leaves a list of what is surely safe, and one press in the panel cleans what is ticked there:
/// what its own program fills again is erased at once, the rest waits in the Trash to be put back or erased. Everything goes through the same `Remover` as in the main window.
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
        /// What is under way, and at the end the first that stayed.
        public var name = ""
        /// What is still to come in each section, by `QuickList.Place`. Those that are through stay with a nought.
        public var left: [String: Int64] = [:]
        /// How many things it was about, how much of them went to the Trash only, and how much room the disk really has more than before.
        public var count = 0, moved: Int64 = 0, freed: Int64 = 0
        /// Why less came free than was erased, in words.
        public var held = ""
        /// The free room before the work.
        public var before: Int64 = 0
        /// All that lies in the Trash because of the panel, also from earlier: this much an erasing takes and this much comes back.
        public var waits: Int64 = 0
        /// The list is not the one the panel has shown, so nothing was touched.
        public var isOther = false
        public init(done: Int64, total: Int64, isOver: Bool = false, failed: Int = 0, waits: Int64 = 0) { self.done = done; self.total = total; self.isOver = isOver; self.failed = failed; self.waits = waits }
    }
    private struct Order: Codable {
        var version: String, at: Date, items: [CleanItem]
        /// Those of them the person has unticked, in the window or in the panel.
        var off: Set<String> = []
    }
    private struct Line: Codable {
        struct Move: Codable { let from: String, to: String, mark: FileMark?; var cut: Bool? }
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

    /// What the panel may take: surely safe, by way of the Trash, and without closing an app or asking for a password.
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
        fileprivate init?(_ file: URL, waits: Bool = true) {
            fd = open(file.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
            guard fd >= 0 else { return nil }
            while flock(fd, LOCK_EX | (waits ? 0 : LOCK_NB)) != 0 { guard errno == EINTR else { close(fd); return nil } }
        }
        public func end() { flock(fd, LOCK_UN); close(fd) }
    }
    /// Waits until the others are done, so never on the main thread.
    public static func turn(in w: Workspace, id: String) -> Turn? {
        let folder = folder(in: w, id: id)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return Turn(folder.appending(path: "quick.lock"))
    }
    /// The whole Mac is read by one at a time, the window or the panel, or both would only be slower. The other waits, and then has the lists already.
    public static func readingTurn(in w: Workspace, id: String) async throws -> Turn? {
        let folder = folder(in: w, id: id), file = folder.appending(path: "reading.lock")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Without a place for the lock there is nobody to wait for.
        guard FileManager.default.fileExists(atPath: file.path) || FileManager.default.createFile(atPath: file.path, contents: nil) else { return nil }
        while true {
            if let turn = Turn(file, waits: false) { return turn }
            try await Task.sleep(for: .milliseconds(200))
        }
    }

    // MARK: The list

    /// `off`: those the person has unticked. They stand in the panel too, without a tick.
    public func leave(_ items: [CleanItem], off: Set<String> = [], at: Date) {
        let all = CleanItem.once(items.filter(Self.fits))
        write(Order(version: version, at: at, items: all, off: off.intersection(all.map(\.id))), to: orderFile)
    }
    /// Empty when there is none, or when it is from another version or too old.
    public var items: [CleanItem] { order?.items ?? [] }
    public var off: Set<String> { order?.off ?? [] }
    /// The ticks of the panel, by `QuickList.key`, taken over into the list. Says which things are ticked now, those for the Trash first: whatever happens on the way, they can be brought back.
    public func chosen(_ ticks: [String: Bool]) -> [CleanItem] {
        guard var order else { return [] }
        for i in order.items { if let on = QuickList.key(i).flatMap({ ticks[$0] }) { if on { order.off.remove(i.id) } else { order.off.insert(i.id) } } }
        write(order, to: orderFile)
        let all = order.items.filter { !order.off.contains($0.id) }
        return all.filter { !$0.comesBack } + all.filter(\.comesBack)
    }
    /// How far a clean-up of these things is, for the rows of the panel. They go in this order.
    public static func step(_ all: [CleanItem], _ p: EraseProgress) -> Step {
        var s = Step(done: p.bytes, total: p.total)
        s.name = p.name
        s.count = p.count
        for (n, i) in all.enumerated() { if let place = QuickList.Place.of(i)?.rawValue { s.left[place, default: 0] += n < p.finished ? 0 : i.size } }
        return s
    }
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
        return lines.map { l in Removed(item: l.item, moves: l.moves.map { .init(from: URL(filePath: $0.from), to: URL(filePath: $0.to), mark: $0.mark, isCut: $0.cut ?? false) }) }.filter(\.isThere)
    }
    private func keep(_ all: [Removed]) {
        guard !all.isEmpty else { try? FileManager.default.removeItem(at: trashFile); return }
        write(all.map { r in Line(item: r.item, moves: r.moves.map { .init(from: $0.from.path, to: $0.to.path, mark: $0.mark, cut: $0.isCut ? true : nil) }) }, to: trashFile)
    }

    // MARK: The work

    /// One press. The meter, made of the same things, tells how far it is and can stop it after the thing under way.
    public func clean(_ all: [CleanItem], _ meter: EraseMeter) async -> Step {
        guard let order else { return Step(done: 0, total: 0, isOver: true, waits: Self.sum(waiting)) }
        let home = workspace.home, before = DiskSpace.current(at: home)?.free
        var trashed = waiting, erased: [CleanItem] = [], gone: Set<String> = [], failures: [RemovalFailure] = []
        var end = Step(done: 0, total: all.reduce(0) { $0 + $1.size }, isOver: true), partly: Int64 = 0
        if all.contains(where: \.comesBack) { meter.watchSnapshots(at: home) }
        for item in all where !meter.wasStopped {
            meter.begin(item)
            defer { meter.end() }
            end.count += 1
            // Made anew by a list of another day, perhaps, but nothing here goes unless it still fits.
            guard Self.fits(item) else { gone.insert(item.id); continue }
            do {
                let r = try await remover.moveToTrash(item)
                gone.insert(item.id)
                end.done += item.size
                guard !r.moves.isEmpty else { continue }
                // Whatever happens to this program, the way back is written down.
                trashed.append(r)
                keep(trashed)
                // No page with a result stands open here, so git need not wait for one.
                remover.settle(r)
                // What is no cache after all, or would not go, waits in the Trash like the rest.
                do {
                    if item.comesBack, try remover.eraseAtOnce(r, meter) { trashed.removeLast(); erased.append(item) } else { end.moved += item.size }
                } catch let stop as Remover.Stopped {
                    trashed[trashed.count - 1] = stop.left
                    end.moved += stop.left.item.size
                    partly += stop.erased
                } catch { end.moved += item.size }
                keep(trashed)
            } catch SafetyError.missing { gone.insert(item.id) } catch {
                let failure = RemovalFailure(item: item, error)
                failures.append(failure)
                // It has changed since the list was read, so it is not tried again before another look.
                if !failure.canRetry { gone.insert(item.id) }
            }
        }
        write(Order(version: order.version, at: order.at, items: order.items.filter { !gone.contains($0.id) }, off: order.off.subtracting(gone)), to: orderFile)
        ended(erased, failures)
        end.waits = Self.sum(trashed)
        end.failed = failures.count
        end.name = failures.first?.item.fullName ?? ""
        let why = failures.map(\.reason)
        end.why = Dictionary(why.map { ($0, 1) }, uniquingKeysWith: +).max { ($0.value, $1.key) < ($1.value, $0.key) }?.key ?? ""
        end.isForbidden = !why.isEmpty && why.allSatisfy { $0 == end.why } && end.why == SafetyError.noPermission.localizedDescription
        end.before = before ?? 0
        end.freed = await room(for: Self.size(erased) + partly - (meter.held?.bytes ?? 0), since: before)
        Journal.cleaned("panel", asked: all.count, size: Self.size(all), moved: end.count - erased.count - failures.count, erased: erased.count, failed: failures.count, left: all.count - end.count, held: meter.held?.bytes ?? 0, free: before)
        return end
    }
    private static func sum(_ all: [Removed]) -> Int64 { size(all.map(\.item)) }
    private static func size(_ all: [CleanItem]) -> Int64 { all.reduce(0) { $0 + $1.size } }

    /// What the disk has really got back, as far as macOS tells within a few seconds.
    private func room(for bytes: Int64, since before: Int64?) async -> Int64 {
        guard bytes > 0, let before else { return max(0, bytes) }
        var now = before
        for _ in 1...12 {
            try? await Task.sleep(for: .milliseconds(300))
            now = DiskSpace.current(at: workspace.home)?.free ?? now
            if now - before >= bytes / 10 * 9 { break }
        }
        // Other programs write meanwhile, so nearly all of it is all of it.
        return now - before >= bytes / 10 * 9 ? bytes : max(0, now - before)
    }

    /// Everything the panel has moved, back to its place and back on the list.
    public func putBack() -> Step {
        let all = waiting, total = Self.sum(all)
        var left: [Removed] = [], back: [CleanItem] = [], came = Remover.CameBackAll(), why = ""
        // The last one first, as in the main window: a folder made anew for one must not stand in the way of another.
        for r in all.reversed() { do { came.add(r, try remover.putBack(r)); back.append(r.item) } catch { left.insert(r, at: 0); if error as? SafetyError == .halfErased { why = error.localizedDescription } } }
        left += came.left
        keep(left)
        if !back.isEmpty { write(Order(version: version, at: order?.at ?? .now, items: items + back.reversed(), off: off), to: orderFile) }
        var end = Step(done: Self.size(back), total: total, isOver: true, failed: all.count - back.count, waits: Self.sum(left))
        end.count = back.count
        // What did not come back of those that did.
        end.why = came.words?.text ?? why
        return end
    }

    /// For good.
    public func erase(_ meter: EraseMeter) async -> Step {
        let all = waiting, total = Self.sum(all), home = workspace.home, before = DiskSpace.current(at: home)?.free
        var left: [Removed] = [], failed = 0, freed: [CleanItem] = [], partly: Int64 = 0
        meter.watchSnapshots(at: home)
        for r in all {
            guard !meter.wasStopped else { left.append(r); continue }
            meter.begin(r.item)
            do { try remover.erase(r, meter, stops: true); freed.append(r.item) } catch let stop as Remover.Stopped { left.append(stop.left); partly += stop.erased } catch { left.append(r); failed += 1 }
            meter.end()
        }
        keep(left)
        ended(freed, [])
        var end = Step(done: Self.size(freed) + partly, total: total, isOver: true, failed: failed, waits: Self.sum(left))
        end.count = freed.count
        end.before = before ?? 0
        end.freed = await room(for: end.done - (meter.held?.bytes ?? 0), since: before)
        Journal.cleaned("panel", asked: all.count, size: total, erased: freed.count, failed: failed, left: left.count - failed, held: meter.held?.bytes ?? 0, free: before)
        return end
    }

    private func read<T: Decodable>(_ file: URL) -> T? { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    private func write(_ v: some Encodable, to file: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(v).write(to: file, options: .atomic)
    }
}
