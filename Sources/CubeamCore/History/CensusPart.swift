import Foundation

/// A reading of the disk that is not finished, as it lies on the disk between two goes. Holds the names of folders, so only its owner may open it.
struct CensusPart: Codable {
    /// What was true when the reading began. It is a picture of that moment, however many goes it takes.
    struct Head: Codable {
        var since: Date
        var began: Date
        var total: Int64
        var free: Int64
        var swap: Int64
        var places: Set<String>
        var fullAccess: Bool

        init(since: Date, began: Date, disk: DiskSpace, swap: Int64, places: Set<String>, fullAccess: Bool) {
            self.since = since; self.began = began; total = disk.total; free = disk.free; self.swap = swap; self.places = places; self.fullAccess = fullAccess
        }

        /// Another reading may have been written in the meantime, a folder with apps may have come, the clock may have been set.
        func fits(_ diary: DiskDiary, _ places: Set<String>, _ fullAccess: Bool, _ now: Date) -> Bool {
            let age = now.timeIntervalSince(began)
            return age >= 0 && age < DiskMapScanner.freshness && began > diary.lastRead ?? .distantPast && abs(diary.since(began).timeIntervalSince(since)) < 1
                && self.places == places && self.fullAccess == fullAccess
        }
    }
    var head: Head
    /// A million folders: each kind of fact lies in one piece.
    var names, parents, sizes, marks: Data
    var pending, closed, links, clones, fresh: Data
    /// Not in the parts of 0.25 and before.
    var unanswered: Data?

    static func load(_ file: URL) -> CensusPart? {
        // Some dozens of megabytes pass through here, on a thread that lets go of nothing by itself.
        autoreleasepool {
            guard let packed = try? Data(contentsOf: file) as NSData, let data = try? packed.decompressed(using: .lzfse) as Data else { return nil }
            return try? PropertyListDecoder().decode(CensusPart.self, from: data)
        }
    }
    func save(_ file: URL) throws {
        let coder = PropertyListEncoder(), fm = FileManager.default
        coder.outputFormat = .binary
        let fresh = file.appendingPathExtension("new")
        try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try autoreleasepool {
            let data = try (coder.encode(self) as NSData).compressed(using: .lzfse) as Data
            guard fm.createFile(atPath: fresh.path, contents: data, attributes: [.posixPermissions: 0o600]) else { throw CocoaError(.fileWriteUnknown) }
        }
        guard rename(fresh.path, file.path) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
}

extension Census {
    private struct KeptClone { var id: UInt64; var inode: UInt64; var bytes: Int64; var folder: Int32; var day: Int32; var isCopy: Int64 }

    /// Only between two runs, when nobody is reading.
    func part(_ head: CensusPart.Head) -> CensusPart {
        state.withLock { s in
            // A name can hold anything but a zero.
            var names = Data()
            for f in s.folders { names.append(contentsOf: f.name.utf8); names.append(0) }
            return CensusPart(head: head, names: names, parents: Data(plain: s.folders.map(\.parent)), sizes: Data(plain: s.folders.map(\.size)),
                              marks: Data(plain: s.folders.map { UInt8(($0.isRepository ? 1 : 0) | ($0.isHidden ? 2 : 0)) }),
                              pending: Data(plain: s.pending.map(\.index)), closed: Data(plain: s.closed), links: Data(plain: Array(s.links)),
                              clones: Data(plain: s.clones.map { KeptClone(id: $0, inode: $1.inode, bytes: $1.bytes, folder: $1.folder, day: $1.day, isCopy: $1.isCopy ? 1 : 0) }),
                              fresh: Data(plain: s.fresh), unanswered: Data(plain: s.unanswered))
        }
    }

    /// nil when the file makes no sense. Then the reading begins anew.
    convenience init?(_ part: CensusPart, skipping: Set<String>, meter: ProgressMeter, list: @escaping Lister = Census.lister) {
        let names = part.names.split(separator: 0, omittingEmptySubsequences: false).dropLast(), parents = [Int32](plain: part.parents), sizes = [Int64](plain: part.sizes), marks = [UInt8](plain: part.marks)
        let pending = [Int32](plain: part.pending), closed = [Int32](plain: part.closed), clones = [KeptClone](plain: part.clones), fresh = [Fresh](plain: part.fresh)
        let unanswered = [Int32](plain: part.unanswered ?? Data())
        guard !parents.isEmpty, names.count == parents.count, sizes.count == parents.count, marks.count == parents.count,
              parents.enumerated().allSatisfy({ $1 >= -1 && $1 < $0 }) else { return nil }
        let all = 0..<Int32(parents.count)
        guard pending.allSatisfy(all.contains), closed.allSatisfy(all.contains), unanswered.allSatisfy(all.contains), clones.allSatisfy({ all.contains($0.folder) }), fresh.allSatisfy({ all.contains($0.folder) }) else { return nil }

        var s = State()
        s.folders.reserveCapacity(parents.count)
        for (i, name) in names.enumerated() {
            s.folders.append(Folder(name: String(decoding: name, as: UTF8.self), parent: parents[i], size: sizes[i], isRepository: marks[i] & 1 != 0, isHidden: marks[i] & 2 != 0))
        }
        // The number of a volume may be another after a restart.
        var devices: [Int: dev_t] = [:]
        for i in s.folders.indices.prefix(while: { s.folders[$0].parent < 0 }) {
            var st = stat()
            if lstat(s.folders[i].name, &st) == 0 { devices[i] = st.st_dev }
        }
        for i in pending {
            var top = Int(i)
            while s.folders[top].parent >= 0 { top = Int(s.folders[top].parent) }
            if let device = devices[top] { s.pending.append(Job(index: i, path: s.path(Int(i)), device: device)) }
        }
        s.closed = closed
        s.unanswered = unanswered
        s.links = Set([UInt64](plain: part.links))
        s.clones = Dictionary(clones.map { ($0.id, Clone(inode: $0.inode, bytes: $0.bytes, folder: $0.folder, day: $0.day, isCopy: $0.isCopy != 0)) }, uniquingKeysWith: { $1 })
        s.fresh = fresh
        self.init(skipping: skipping, days: DayFinder(since: part.head.since, now: part.head.began), meter: meter, keepsFiles: false, began: part.head.began, list: list, state: s)
    }
}

private extension Data {
    init<T: BitwiseCopyable>(plain all: [T]) { self = all.withUnsafeBytes { Data($0) } }
}
private extension Array where Element: BitwiseCopyable {
    init(plain data: Data) {
        self = Array(unsafeUninitializedCapacity: data.count / MemoryLayout<Element>.stride) { buffer, count in
            count = data.count / MemoryLayout<Element>.stride
            _ = data.copyBytes(to: UnsafeMutableRawBufferPointer(buffer), from: data.startIndex..<data.startIndex + count * MemoryLayout<Element>.stride)
        }
    }
}
