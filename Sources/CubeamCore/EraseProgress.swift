import Darwin
import Foundation
import Synchronization

/// How far a clean-up or an erasing has come. Never runs ahead of the work: an item counts in full only once it is gone.
public struct EraseProgress: Sendable, Equatable {
    public let total: Int64
    public let count: Int
    public fileprivate(set) var finished = 0
    /// What is being moved or erased at the moment.
    public fileprivate(set) var name = ""
    /// Open apps that are closing before anything moves, and whether one of them takes its time.
    public fileprivate(set) var closing: [String] = [], isClosingLate = false
    fileprivate var before: Int64 = 0, size: Int64 = 0, current: Int64 = 0

    public var bytes: Int64 { min(total, before + min(size, current)) }
    public var isOver: Bool { finished >= count }
    public var done: Double {
        guard !isOver else { return 1 }
        // Things without a size still move it.
        return total > 0 ? Double(bytes) / Double(total) : Double(finished) / Double(max(1, count))
    }
}

/// Written by the work, read by the screen, and the way to ask for a stop. Moving to the Trash is counted by items, erasing by files as well.
public final class EraseMeter: @unchecked Sendable {
    private let lock = NSLock()
    private var state: EraseProgress
    private var isStopped = false
    private var guess: EraseGuess
    /// The newest snapshot of the disk and which disk that is. Without one no file is asked anything.
    private var snapshot: (newest: DiskSnapshot, device: dev_t)?
    private var kept: Int64 = 0

    public init(_ items: [CleanItem], at now: TimeInterval) {
        state = EraseProgress(total: items.reduce(0) { $0 + max(0, $1.size) }, count: items.count)
        guess = EraseGuess(at: now)
    }
    public convenience init(_ removed: [Removed], at now: TimeInterval) { self.init(removed.map(\.item), at: now) }

    public var progress: EraseProgress { lock.withLock { state } }
    /// The item under way is finished first: half of a folder left in the Trash would look as if it could be put back. Only a cache is left as it is, and marked (`Removed.Move.isCut`).
    /// What was over already is not stopped.
    public func stop() { lock.withLock { if state.finished < state.count { isStopped = true } } }
    public var wasStopped: Bool { lock.withLock { isStopped } }

    /// Asked by the screen a few times a second. Nil while it would be a guess.
    public func secondsLeft(at now: TimeInterval) -> Int? { lock.withLock { guess.secondsLeft(done: state.done, at: now) } }

    /// Nothing moves until these apps are closed.
    public func wait(for apps: [String], isLate: Bool = false) { lock.withLock { state.closing = apps; state.isClosingLate = isLate } }
    /// The time spent waiting says nothing about the time the work takes.
    public func goOn(at now: TimeInterval) { lock.withLock { state.closing = []; state.isClosingLate = false; guess = EraseGuess(at: now) } }

    public func begin(_ item: CleanItem) {
        lock.withLock { state.name = item.name; state.size = max(0, item.size); state.current = 0 }
    }
    /// Of the item under way.
    var current: Int64 { lock.withLock { state.current } }
    func add(_ bytes: Int64, kept: Int64 = 0) { lock.withLock { state.current += bytes; self.kept += kept } }

    /// Asked for before the erasing begins: what of it a snapshot of this disk will keep.
    public func watchSnapshots(at url: URL) {
        var st = stat()
        guard let newest = DiskSnapshot.all(at: url).first, lstat(url.path, &st) == 0 else { return }
        lock.withLock { snapshot = (newest, st.st_dev) }
    }
    var watched: dev_t? { lock.withLock { snapshot?.device } }
    /// nil when all of the room is free.
    public var held: HeldRoom? { lock.withLock { snapshot.flatMap { kept > 0 ? HeldRoom(bytes: kept, by: $0.newest) : nil } } }

    /// What could not be moved or erased is over too, or the line would never reach its end.
    public func end() {
        lock.withLock { state.before += state.size; state.size = 0; state.current = 0; state.finished += 1 }
    }
}

/// Time left, told only when it means something. A thousand small files take longer than one large one of the same size,
/// so early or restless estimates are kept back.
struct EraseGuess: Sendable {
    /// Below these there is too little to judge by, or nothing worth telling.
    static let warmUp = 4.0, least = 0.08, window = 3.0
    private let began: TimeInterval
    /// When the end was expected, as seen over the last seconds.
    private var ends: [(at: TimeInterval, end: TimeInterval)] = []
    init(at now: TimeInterval) { began = now }

    mutating func secondsLeft(done: Double, at now: TimeInterval) -> Int? {
        let passed = now - began
        guard done > 0, done < 1 else { return nil }
        let end = began + passed / done
        ends.append((now, end))
        ends.removeAll { $0.at < now - Self.window }
        guard passed >= Self.warmUp, done >= Self.least, let first = ends.first, now - first.at >= Self.window * 0.6 else { return nil }
        let all = ends.map(\.end), left = end - now
        guard all.max()! - all.min()! <= max(3, left * 0.3) else { return nil }
        // In steps of five seconds: a number that changes with every glance promises more than is known.
        return max(5, Int((left / 5).rounded(.up)) * 5)
    }
}

/// `removefile` does what Finder's emptying does and tells of every file on the way.
enum Eraser {
    /// The person has stopped it. `hasBegun`: some of it may have gone already.
    struct Stopped: Error { let hasBegun: Bool }

    /// A folder of a hundred thousand small files takes one core a long time while the others look on. So its subfolders are shared out among a few threads,
    /// as many as read folders at once: on the M1 Pro that is twice as quick, and more of them only wait for each other.
    /// `stops`: with the next file when the meter is stopped, whatever is left then.
    static func remove(_ url: URL, _ meter: EraseMeter?, stops: Bool = false) throws {
        let isStopped: @Sendable () -> Bool = { stops && meter?.wasStopped == true }
        if isStopped() { throw Stopped(hasBegun: false) }
        let parts = parts(of: url)
        if parts.count > 1 {
            let left = Mutex(parts), helpers = DispatchGroup()
            @Sendable func work() { while !isStopped(), let next = left.withLock({ $0.popLast() }) { _ = erase(next, meter, stops: stops) } }
            for _ in 1..<min(Readers.most, parts.count) { _ = Readers.help(.userInitiated, helpers, work) }
            work()
            helpers.wait()
        }
        // What lies above the parts, and whatever would not go: only this last one says whether all of it has gone.
        let error = erase(url.path, meter, stops: stops)
        // `removefile` calls a stop no error.
        if isStopped(), !Remover.isGone(url) { throw Stopped(hasBegun: true) }
        if error != 0 { throw POSIXError(POSIXErrorCode(rawValue: error) ?? .EIO) }
    }

    /// Folders inside it that hold nothing of each other, enough of them to keep every thread busy to the end. Never through a link, never on another disk.
    static func parts(of url: URL) -> [String] {
        var st = stat()
        guard lstat(url.path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR else { return [] }
        let device = st.st_dev
        var open = [url.path], next = 0, closed: [String] = []
        // One level after the other, so that the parts are as large as they can be.
        while next < open.count, open.count - next + closed.count < 64, next < 256 {
            let folder = open[next]
            next += 1
            let inside = folders(in: folder, device)
            if inside.isEmpty, folder != url.path { closed.append(folder) } else { open += inside }
        }
        return closed + open[next...]
    }

    private static func folders(in folder: String, _ device: dev_t) -> [String] {
        guard let list = opendir(folder) else { return [] }
        defer { closedir(list) }
        var out: [String] = []
        while let e = readdir(list) {
            guard e.pointee.d_type == DT_DIR || e.pointee.d_type == DT_UNKNOWN else { continue }
            let name = withUnsafePointer(to: &e.pointee.d_name) { $0.withMemoryRebound(to: CChar.self, capacity: Int(e.pointee.d_namlen) + 1) { String(cString: $0) } }
            guard name != ".", name != ".." else { continue }
            let path = folder + "/" + name
            var st = stat()
            if lstat(path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR, st.st_dev == device { out.append(path) }
        }
        return out
    }

    /// 0, or what macOS says went wrong.
    private static func erase(_ path: String, _ meter: EraseMeter?, stops: Bool) -> Int32 {
        let state = removefile_state_alloc()
        defer { removefile_state_free(state) }
        guard let meter else { return removefile(path, state, removefile_flags_t(REMOVEFILE_RECURSIVE)) == 0 ? 0 : errno }
        let box = Box(meter, stops: stops), context = Unmanaged.passUnretained(box).toOpaque()
        let ask: removefile_callback_t = { _, path, context in
            guard let path, let context else { return Int32(REMOVEFILE_PROCEED) }
            let box = Unmanaged<Box>.fromOpaque(context).takeUnretainedValue()
            if box.stops, box.meter.wasStopped { return Int32(REMOVEFILE_STOP) }
            var st = stat()
            // Another name of the file elsewhere keeps its space.
            let isFile = lstat(path, &st) == 0 && (st.st_mode & S_IFMT) == S_IFREG && st.st_nlink == 1
            box.size = isFile ? Int64(st.st_blocks) * 512 : 0
            box.kept = isFile && box.watched == st.st_dev ? DiskSnapshot.kept(String(cString: path), st) : 0
            return Int32(REMOVEFILE_PROCEED)
        }
        let tell: removefile_callback_t = { _, _, context in
            guard let context else { return Int32(REMOVEFILE_PROCEED) }
            let box = Unmanaged<Box>.fromOpaque(context).takeUnretainedValue()
            if box.size > 0 { box.meter.add(box.size, kept: box.kept); box.size = 0 }
            return Int32(REMOVEFILE_PROCEED)
        }
        removefile_state_set(state, UInt32(REMOVEFILE_STATE_CONFIRM_CALLBACK), unsafeBitCast(ask, to: UnsafeRawPointer.self))
        removefile_state_set(state, UInt32(REMOVEFILE_STATE_CONFIRM_CONTEXT), context)
        removefile_state_set(state, UInt32(REMOVEFILE_STATE_STATUS_CALLBACK), unsafeBitCast(tell, to: UnsafeRawPointer.self))
        removefile_state_set(state, UInt32(REMOVEFILE_STATE_STATUS_CONTEXT), context)
        return withExtendedLifetime(box) { removefile(path, state, removefile_flags_t(REMOVEFILE_RECURSIVE)) == 0 ? 0 : errno }
    }
    private final class Box { let meter: EraseMeter, watched: dev_t?, stops: Bool; var size: Int64 = 0, kept: Int64 = 0; init(_ m: EraseMeter, stops: Bool) { meter = m; watched = m.watched; self.stops = stops } }
}
