import CoreServices
import Foundation

/// Notes who had a new file open at the moment it came to be. A program that wrote something keeps it open for a while,
/// so a look right after the birth tells the maker for certain; later nothing on the disk would.
/// Only looks, and only at places whose owner is not known yet.
public final class OriginBirths: @unchecked Sendable {
    /// Which programs had something open in a place when it was born there, and how many times that was seen.
    public typealias Seen = [String: [String: Int]]
    private let queue = DispatchQueue(label: "origin.births", qos: .utility), roots: [String], places: [String]
    private var known: Set<String>, seen: Seen = [:], stream: FSEventStreamRef?
    /// What the watching cost: things born, and how often all programs were looked through for them.
    public private(set) var births = 0, looks = 0

    /// `known`: places that need no watching, for their owner is certain.
    public convenience init(_ workspace: Workspace, isLive: Bool, known: Set<String>) {
        self.init(roots: [workspace.home.path] + (isLive ? ["/Library", "/Users/Shared"] : []), places: OriginPlaces.all(in: workspace, isLive: isLive).map(\.url.path), known: known)
    }
    init(roots: [String], places: [String], known: Set<String>) { self.roots = roots; self.places = Array(Set(places)); self.known = known }
    deinit { if let stream { FSEventStreamStop(stream); FSEventStreamInvalidate(stream); FSEventStreamRelease(stream) } }

    public func start() {
        queue.sync {
            guard stream == nil else { return }
            var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
            let hear: FSEventStreamCallback = { _, info, count, paths, flags, _ in
                let list = paths.assumingMemoryBound(to: UnsafePointer<CChar>.self)
                let new = (0..<count).filter { Int(flags[$0]) & (kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRenamed) != 0 }.map { String(cString: list[$0]) }
                Unmanaged<OriginBirths>.fromOpaque(info!).takeUnretainedValue().born(new)
            }
            guard let s = FSEventStreamCreate(nil, hear, &context, roots as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3, FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer)) else { return }
            // The person's own folders are none of our business, and a build there makes thousands of files.
            let own = ((try? FileManager.default.contentsOfDirectory(atPath: roots[0])) ?? []).filter { !$0.hasPrefix(".") && $0 != "Library" }.map { roots[0] + "/" + $0 }
            _ = FSEventStreamSetExclusionPaths(s, own.sorted { Self.size($0) > Self.size($1) }.prefix(8).map { $0 } as CFArray)
            FSEventStreamSetDispatchQueue(s, queue); FSEventStreamStart(s); stream = s
        }
    }
    /// What was seen since the last time it was asked.
    public func take() -> Seen { queue.sync { defer { seen = [:] }; return seen } }
    public func know(_ more: Set<String>) { queue.async { self.known = more } }

    /// Links to a folder: how many folders lie in it, without reading it.
    private static func size(_ path: String) -> UInt16 { var st = stat(); return lstat(path, &st) == 0 ? UInt16(st.st_nlink) : 0 }

    /// The place a file lies in: the child of a folder in which programs keep their things.
    func place(of path: String) -> String? {
        var best: String?
        for p in places where path.hasPrefix(p + "/") && p.count + 1 > (best.map { ($0 as NSString).deletingLastPathComponent.count + 1 } ?? 0) {
            let rest = path.dropFirst(p.count + 1).prefix { $0 != "/" }
            // In the home folder only what is hidden belongs to programs.
            if p == roots[0], !rest.hasPrefix(".") { continue }
            best = p + "/" + rest
        }
        return best
    }

    private func born(_ paths: [String]) {
        var new: [String: String] = [:], st = stat(); let now = Double(time(nil))
        for p in paths where new.count < 200 {
            guard let place = place(of: p), !known.contains(place), !(place as NSString).lastPathComponent.hasPrefix("com.apple."), lstat(p, &st) == 0, now - Double(st.st_birthtimespec.tv_sec) < 5 else { continue }
            new[p] = place
        }
        births += new.count
        // Often seen by the same program already: one more time says nothing new.
        guard new.values.contains(where: { (seen[$0]?.values.max() ?? 0) < 5 }) else { return }
        looks += 1
        for (program, files) in OpenPrograms.holding(Set(new.keys)) { for place in Set(files.compactMap { new[$0] }) { seen[place, default: [:]][program, default: 0] += 1 } }
    }
}
