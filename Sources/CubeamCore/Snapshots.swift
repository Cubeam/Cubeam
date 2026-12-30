import Darwin
import Foundation

/// The disk as it was at one moment, kept by macOS for Time Machine or by a backup program. What is erased while one holds it gives no room back until that one goes.
/// macOS tells an ordinary program its name and its time and never its size, so no size of it is shown anywhere: only what this app has itself seen stay behind (`HeldRoom`).
public struct DiskSnapshot: Sendable, Equatable {
    public let name: String
    public let made: Date
    public init(name: String, made: Date) { self.name = name; self.made = made }

    /// macOS takes its own away again. Whether another program does nobody can promise.
    public var isByMacOS: Bool { name.hasPrefix("com.apple.") }
    /// Those of Time Machine stay for about a day.
    public var isDaily: Bool { name.hasPrefix("com.apple.TimeMachine.") }

    /// All on the disk that holds this place, the newest first. Only reads: making or deleting one is not for this app.
    public static func all(at url: URL) -> [DiskSnapshot] {
        typealias List = @convention(c) (Int32, UnsafeMutableRawPointer, UnsafeMutableRawPointer, Int, UInt32) -> Int32
        // Declared in sys/snapshot.h, which Swift does not see.
        guard let found = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "fs_snapshot_list"), let root = root(of: url) else { return [] }
        let list = unsafeBitCast(found, to: List.self), fd = open(root, O_RDONLY | O_DIRECTORY)
        guard fd >= 0 else { return [] }
        defer { close(fd) }
        var wanted = attrlist()
        wanted.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        wanted.commonattr = attrgroup_t(truncatingIfNeeded: ATTR_CMN_RETURNED_ATTRS) | attrgroup_t(ATTR_CMN_NAME) | attrgroup_t(ATTR_CMN_CRTIME)
        let capacity = 64 * 1024, buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 16)
        defer { buffer.deallocate() }
        var out: [DiskSnapshot] = []
        while true {
            let count = list(fd, &wanted, buffer, capacity, 0)
            guard count > 0 else { break }
            var entry = UnsafeRawPointer(buffer)
            for _ in 0..<count {
                let length = Int(entry.loadUnaligned(as: UInt32.self)), returned = entry.loadUnaligned(fromByteOffset: 4, as: attribute_set_t.self).commonattr
                defer { entry += length }
                let at = entry + 4 + MemoryLayout<attribute_set_t>.size
                guard returned & attrgroup_t(ATTR_CMN_NAME) != 0, returned & attrgroup_t(ATTR_CMN_CRTIME) != 0 else { continue }
                let name = at.loadUnaligned(as: attrreference_t.self), made = at.loadUnaligned(fromByteOffset: MemoryLayout<attrreference_t>.size, as: timespec.self)
                out.append(DiskSnapshot(name: String(cString: (at + Int(name.attr_dataoffset)).assumingMemoryBound(to: CChar.self)), made: Date(timeIntervalSince1970: Double(made.tv_sec))))
            }
        }
        return out.sorted { $0.made > $1.made }
    }

    private static func root(of url: URL) -> String? {
        var fs = statfs()
        guard statfs(url.path, &fs) == 0 else { return nil }
        return withUnsafeBytes(of: &fs.f_mntonname) { String(cString: $0.baseAddress!.assumingMemoryBound(to: CChar.self)) }
    }

    /// Of a file that is about to go, the bytes a snapshot keeps. macOS says how much erasing it would give back (`ATTR_CMNEXT_PRIVATESIZE`), and here the difference is only counted
    /// where nothing but a snapshot can be the reason: no other name, no clone that still lives, not packed by macOS, which it always calls nothing.
    static func kept(_ path: String, _ st: stat) -> Int64 {
        guard st.st_nlink == 1, st.st_blocks > 0, st.st_flags & UInt32(UF_COMPRESSED) == 0 else { return 0 }
        var list = attrlist()
        list.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        list.forkattr = attrgroup_t(ATTR_CMNEXT_PRIVATESIZE) | attrgroup_t(ATTR_CMNEXT_CLONE_REFCNT)
        return withUnsafeTemporaryAllocation(byteCount: 16, alignment: 8) { b in
            guard getattrlist(path, &list, b.baseAddress!, 16, UInt32(FSOPT_ATTR_CMN_EXTENDED | FSOPT_NOFOLLOW)) == 0, b.baseAddress!.loadUnaligned(as: UInt32.self) == 16,
                  b.baseAddress!.loadUnaligned(fromByteOffset: 12, as: UInt32.self) == 1 else { return 0 }
            return max(0, Int64(st.st_blocks) * 512 - b.baseAddress!.loadUnaligned(fromByteOffset: 4, as: Int64.self))
        }
    }
}

/// What this app has erased and a snapshot keeps all the same, proven file by file.
public struct HeldRoom: Sendable, Equatable {
    public var bytes: Int64
    /// The newest one at that moment. A file that was still there then is in this one too, whichever older one keeps it: while it stands, the room is surely not free.
    public let by: DiskSnapshot
    public init(bytes: Int64, by: DiskSnapshot) { self.bytes = bytes; self.by = by }
}
extension [HeldRoom] {
    public var bytes: Int64 { reduce(0) { $0 + $1.bytes } }
    public var isByMacOS: Bool { allSatisfy(\.by.isByMacOS) }
    /// Once a snapshot has gone, nothing is proven any more by it.
    public func still(in all: [DiskSnapshot]) -> [HeldRoom] { filter { all.contains($0.by) } }
}

extension DiskSpace {
    /// The free room as Finder tells it: together with what macOS could still give back by itself, its snapshots and files that are in iCloud too. nil when macOS does not say.
    /// It adds that up anew each time, which takes some hundredths of a second, so it is not for the figures that are read every other second.
    public static func inFinder(at url: URL) -> Int64? {
        #if DEBUG
        if PretendDisk.now != nil { return nil }
        #endif
        // Made anew: a URL remembers what it was told before.
        let all = (try? URL(filePath: url.path).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage
        return all.flatMap { $0 > 0 ? $0 : nil }
    }
}
