import Darwin
import Foundation

public enum TreeWalker {
    public struct Entry {
        public let path: String
        public let name: String
        public let level: Int
        public let isDirectory: Bool
        public let isRegularFile: Bool
        public let allocated: Int64
        public let modified: Date
        public let accessed: Date
        let inode: UInt64
        let links: UInt16
    }
    public enum Step { case go, skipChildren, stop }

    /// Stops cloud-only files from being downloaded just because we looked at them.
    public static func forbidCloudDownloads() {
        _ = setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS,
                           IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
    }

    /// Walks without following links or leaving the volume. Unreadable folders are skipped.
    public static func walk(_ root: URL, visit: (Entry) -> Step) throws {
        guard let cPath = strdup(root.path) else { return }
        defer { free(cPath) }
        var argv: [UnsafeMutablePointer<CChar>?] = [cPath, nil]
        guard let stream = fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return }
        let unread = Unread.now
        defer { fts_close(stream) }
        var count = 0
        while let node = fts_read(stream) {
            count += 1
            if count & 0xFF == 0 { try Task.checkCancellation() }
            let info = Int32(node.pointee.fts_info)
            switch info {
            case FTS_DNR, FTS_ERR: unread?.note(String(cString: node.pointee.fts_path), node.pointee.fts_errno); continue
            case FTS_DP, FTS_NS, FTS_DC: continue
            default: break
            }
            guard let st = node.pointee.fts_statp?.pointee else { continue }
            let path = String(cString: node.pointee.fts_path)
            let entry = Entry(
                path: path, name: (path as NSString).lastPathComponent,
                level: Int(node.pointee.fts_level),
                isDirectory: info == FTS_D, isRegularFile: info == FTS_F,
                allocated: Int64(st.st_blocks) * 512,
                modified: Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec)),
                accessed: Date(timeIntervalSince1970: Double(st.st_atimespec.tv_sec)),
                inode: st.st_ino, links: st.st_nlink)
            switch visit(entry) {
            case .go: break
            case .skipChildren: if info == FTS_D { fts_set(stream, node, FTS_SKIP) }
            case .stop: return
            }
        }
    }

    public struct Measure: Sendable {
        public var size: Int64 = 0
        public var newest: Date = .distantPast
        /// Bytes that clones somewhere have as well.
        public var shared: Int64 = 0
        /// Folders below the root that hold their own `.git`.
        public var nestedRepositories: [String] = []
    }

    /// Bytes that come back when this one file goes. Clones made by APFS share the rest.
    static func reclaimable(_ path: String, allocated: Int64) -> Int64 {
        guard let own = Clones.look(path), own.mayShare else { return allocated }
        return min(allocated, own.bytes)
    }

    /// Reclaimable space on disk: hard links count once, blocks shared with clones do not count.
    /// Deleting every clone together frees more than this, never less.
    public static func measure(_ root: URL) throws -> Measure {
        var st = stat()
        guard lstat(root.path, &st) == 0 else { return Measure() }
        guard (st.st_mode & S_IFMT) == S_IFDIR else {
            return Measure(size: reclaimable(root.path, allocated: Int64(st.st_blocks) * 512), newest: Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec)))
        }
        return try BulkMeasure(root: root.path, device: st.st_dev).run()
    }
}

extension TreeWalker {
    /// What comes back when all of these go together, for each of them. Blocks that only they share with one another come back once: they are counted with the last one that has them.
    /// Chrome makes a clone of itself at every start and leaves it behind, so on its own each of them weighs nothing.
    static func measure(together roots: [URL]) throws -> [Int64] {
        struct Family { var files = 0, bytes: Int64 = 0, last = 0, path = "" }
        var out = [Int64](repeating: 0, count: roots.count), families: [UInt64: Family] = [:], seen: Set<UInt64> = []
        let capacity = 128 * 1024, buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 16)
        defer { buffer.deallocate() }
        for (n, root) in roots.enumerated() {
            var st = stat()
            guard lstat(root.path, &st) == 0 else { continue }
            guard st.st_mode & S_IFMT == S_IFDIR else {
                guard seen.insert(st.st_ino).inserted else { continue }
                let all = Int64(st.st_blocks) * 512, own = Clones.look(root.path), mine = own.map { $0.mayShare ? min(all, $0.bytes) : all } ?? all
                out[n] += mine
                if let own, all > mine { families[own.clone, default: Family()].files += 1; families[own.clone]!.bytes = all - mine; families[own.clone]!.last = n; families[own.clone]!.path = root.path }
                continue
            }
            var queue = [root.path]
            while let folder = queue.popLast() {
                try Task.checkCancellation()
                _ = BulkMeasure.list(folder, st.st_dev, buffer, capacity) { e in
                    if e.type == VDIR.rawValue { return queue.append(folder + "/" + e.name) }
                    guard seen.insert(e.inode).inserted else { return }
                    out[n] += e.bytes
                    guard e.shared > 0 else { return }
                    var f = families[e.clone] ?? Family(); f.files += 1; f.bytes = max(f.bytes, e.shared); f.last = n; f.path = folder + "/" + e.name; families[e.clone] = f
                }
            }
        }
        // One more somewhere else keeps the blocks, and then nothing comes back.
        for f in families.values { if let all = Clones.references(f.path), all <= f.files { out[f.last] += f.bytes } }
        return out
    }
}

/// Runs blocking work over `items` a few at a time, keeping input order.
/// What macOS lends for one of them is given back with it: the threads that do this have no end of their own, and it would pile up over all of them.
func concurrentMap<T: Sendable, R: Sendable>(_ items: [T], limit: Int = 4, priority: TaskPriority = .utility,
                                            _ work: @escaping @Sendable (T) throws -> R) async throws -> [R] {
    try await withThrowingTaskGroup(of: (Int, R).self) { group in
        var out = [R?](repeating: nil, count: items.count)
        var next = 0
        func add() {
            guard next < items.count else { return }
            let i = next, item = items[i]
            next += 1
            group.addTask(priority: priority) { try Task.checkCancellation(); return (i, try autoreleasepool { try work(item) }) }
        }
        for _ in 0..<limit { add() }
        while let (i, r) = try await group.next() { out[i] = r; add() }
        return out.compactMap { $0 }
    }
}

/// Thread-safe running total that reports at most ~20 times a second.
final class ProgressMeter: @unchecked Sendable {
    private let lock = NSLock()
    private var state = ScanProgress(path: "", bytesFound: 0, itemsFound: 0)
    private var last = Date.distantPast
    private let handler: ProgressHandler
    init(_ handler: @escaping ProgressHandler) { self.handler = handler }

    func note(path: String, bytes: Int64 = 0, items: Int = 0) {
        lock.lock()
        state.path = path
        state.bytesFound += bytes
        state.itemsFound += items
        let now = Date(), due = now.timeIntervalSince(last) > 0.05 || items > 0
        if due { last = now }
        let snapshot = state
        lock.unlock()
        if due { handler(snapshot) }
    }
}
