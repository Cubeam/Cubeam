import Darwin
import Foundation
import Synchronization

/// What comes back when several folders go at once. A block that copies share comes back only with the last of them (APFS clones, hard links),
/// so the sum of the single sizes says too little, and the size Finder shows says too much.
public struct TogetherSize: Sendable, Equatable, Codable {
    /// One link or clone of a file, seen in one of the folders.
    fileprivate struct Shared: Sendable { var bytes: Int64, all: Int, seen: [String: Int] = [:] }
    /// By folder: what comes back when it alone goes.
    public private(set) var own: [String: Int64] = [:]
    /// Comes back only when all of these go, and by that sum.
    private var groups: [Set<String>: Int64] = [:]

    public init() {}
    public init(own: [String: Int64], together: Int64 = 0) { self.own = own; if together > 0 { groups[Set(own.keys)] = together } }

    /// All that comes back when exactly these go.
    public func freed(_ folders: some Sequence<String>) -> Int64 { let going = Set(folders); return going.reduce(0) { $0 + (own[$1] ?? 0) } + shared(going) }
    /// The part of it that no single one of them would bring.
    public func shared(_ folders: some Sequence<String>) -> Int64 { let going = Set(folders); return groups.reduce(0) { $0 + ($1.key.isSubset(of: going) ? $1.value : 0) } }

    public static func measure(_ folders: [URL]) async throws -> TogetherSize {
        let reads = try await concurrentMap(folders, limit: 2) { url in (url.path, try read(url)) }
        var out = TogetherSize(), links: [UInt64: Shared] = [:], clones: [UInt64: Shared] = [:]
        for (path, r) in reads {
            out.own[path, default: 0] += r.own
            for (id, s) in r.links { links[id, default: Shared(bytes: s.bytes, all: s.all)].seen[path] = s.count }
            for (id, s) in r.clones { clones[id, default: Shared(bytes: s.bytes, all: s.all)].seen[path] = s.count }
        }
        for s in Array(links.values) + Array(clones.values) where s.all > 0 && s.seen.values.reduce(0, +) >= s.all {
            let who = Set(s.seen.keys)
            if who.count == 1 { out.own[who.first!, default: 0] += s.bytes } else { out.groups[who, default: 0] += s.bytes }
        }
        return out
    }

    private struct Read: Sendable { struct Part { var bytes: Int64, all: Int, count: Int }; var own: Int64 = 0, links: [UInt64: Part] = [:], clones: [UInt64: Part] = [:] }
    private static func read(_ url: URL) throws -> Read {
        var st = stat(), out = Read(), left = [url.path], steps = 0
        guard lstat(url.path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR else { return out }
        let capacity = 128 * 1024, buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 16)
        defer { buffer.deallocate() }
        while let folder = left.popLast() {
            steps += 1
            if steps & 0x3F == 0 { try Task.checkCancellation() }
            _ = BulkMeasure.list(folder, st.st_dev, buffer, capacity) { e in
                if e.type == VDIR.rawValue { return left.append(folder + "/" + e.name) }
                if e.links > 1 { out.links[e.inode, default: .init(bytes: e.bytes + e.shared, all: Int(e.links), count: 0)].count += 1; return }
                out.own += e.bytes
                guard e.shared > 0 else { return }
                if out.clones[e.clone] == nil { out.clones[e.clone] = .init(bytes: e.shared, all: Clones.references(folder + "/" + e.name) ?? 0, count: 0) }
                out.clones[e.clone]!.count += 1
            }
        }
        return out
    }
}
