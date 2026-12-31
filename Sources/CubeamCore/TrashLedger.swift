import Darwin
import Foundation

/// Which file it is, whatever its name: another one that took the same name in the Trash has another mark.
public struct FileMark: Sendable, Equatable, Hashable, Codable {
    let node: UInt64, born: Int64

    public init?(_ url: URL) {
        var st = stat()
        guard lstat(url.path, &st) == 0 else { return nil }
        node = UInt64(st.st_ino)
        born = Int64(st.st_birthtimespec.tv_sec) * 1_000_000_000 + Int64(st.st_birthtimespec.tv_nsec)
    }
}

/// One file as it is at this moment. Another one in its place, or one that was written to since, has another stamp. Whoever only reads it changes nothing.
struct FileStamp: Sendable, Equatable, Codable {
    let mark: FileMark, size: Int64, modified: Int64

    init?(_ url: URL) {
        var st = stat()
        guard let mark = FileMark(url), lstat(url.path, &st) == 0 else { return nil }
        self.mark = mark
        size = st.st_size
        modified = Int64(st.st_mtimespec.tv_sec) * 1_000_000_000 + Int64(st.st_mtimespec.tv_nsec)
    }
}

/// What this app has put into the Trash and nobody has erased yet, remembered until the Trash is emptied, even after the app was closed.
public enum TrashLedger {
    private struct Line: Codable {
        struct Move: Codable {
            let from: String, to: String, mark: FileMark
            /// Not in lists of versions up to 0.27.0.
            var cut: Bool?
        }
        let name: String, size: Int64, simulator: String?, moves: [Move]
        /// Not in lists of versions up to 0.23.0.
        var reason: String?, byHand: Bool?
    }

    private static func folder(in w: Workspace, id: String) -> URL { w.library.appending(path: "Application Support/\(id)") }
    public static func file(in w: Workspace, id: String) -> URL { folder(in: w, id: id).appending(path: "trash.json") }

    /// What one clean-up has moved so far, a line after each thing. The list above is written when a clean-up is over, and one that was cut off has no end:
    /// without these lines nobody would know any more that its things lie in the Trash. Each clean-up has a file of its own, for two may go on at once.
    public struct Notes: Sendable {
        fileprivate static let start = "trash-", ending = ".jsonl"
        private let file: URL
        public init(in w: Workspace, id: String) { file = folder(in: w, id: id).appending(path: Self.start + UUID().uuidString + Self.ending) }

        public func add(_ removed: Removed) {
            guard let line = TrashLedger.line(removed), let data = try? JSONEncoder().encode(line) else { return }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let fd = open(file.path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0o600)
            guard fd >= 0 else { return }
            defer { close(fd) }
            _ = (data + Data("\n".utf8)).withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
        }
        /// Only when the list has them.
        public func end() { try? FileManager.default.removeItem(at: file) }
    }

    /// The list, and with it whatever clean-ups that were cut off have left. From now on it is all in the list.
    public static func load(in w: Workspace, id: String) -> [Removed] {
        let file = file(in: w, id: id), known = load(file), folder = folder(in: w, id: id)
        let cut = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasPrefix(Notes.start) && $0.hasSuffix(Notes.ending) }.sorted().map { folder.appending(path: $0) }
        guard !cut.isEmpty else { return known }
        // The last line may be half written.
        let lines = cut.flatMap { ((try? Data(contentsOf: $0)) ?? Data()).split(separator: UInt8(ascii: "\n")).compactMap { try? JSONDecoder().decode(Line.self, from: Data($0)) } }
        let all = merged(known + removed(lines))
        save(all, to: file)
        // Not written, for the disk is full perhaps: the next start tries again.
        if all.isEmpty || load(file).count == all.count { for f in cut { try? FileManager.default.removeItem(at: f) } }
        return all
    }

    /// A frozen project is not kept here: before its folder is erased the frozen copy has to be read through, and that is the freezer's work.
    public static func holds(_ removed: Removed) -> Bool {
        if case .project = removed.item.kind { return false }
        return !removed.moves.isEmpty && removed.moves.allSatisfy { $0.mark != nil }
    }

    /// The same folder may have been cleaned more than once: one line for it, with all that lies in the Trash of it.
    public static func merged(_ removed: [Removed]) -> [Removed] {
        var out: [Removed] = [], place: [String: Int] = [:]
        for r in removed {
            guard let i = place[r.item.id] else { place[r.item.id] = out.count; out.append(r); continue }
            let new = r.moves.filter { !out[i].moves.contains($0) }
            guard !new.isEmpty else { continue }
            var item = out[i].item
            item.size += r.item.size
            out[i] = Removed(item: item, moves: out[i].moves + new, why: .init(reason: out[i].why.reason ?? r.why.reason, isByHand: out[i].why.isByHand || r.why.isByHand))
        }
        return out
    }

    /// What can be erased now, without what has gone from the Trash since.
    public static func load(_ file: URL) -> [Removed] {
        guard let data = try? Data(contentsOf: file), let lines = try? JSONDecoder().decode([Line].self, from: data) else { return [] }
        return merged(removed(lines))
    }
    private static func removed(_ lines: [Line]) -> [Removed] {
        lines.map { line in
            let moves = line.moves.map { Removed.Move(from: URL(filePath: $0.from), to: URL(filePath: $0.to), mark: $0.mark, isCut: $0.cut ?? false) }
            let item = CleanItem(url: moves.first?.from ?? URL(filePath: "/"), kind: line.simulator.map { .simulator(id: $0) } ?? .junk, name: line.name, group: "", size: line.size, verdict: .review)
            return Removed(item: item, moves: moves, why: .init(reason: line.reason.flatMap(Reason.init), isByHand: line.byHand ?? false))
        }.filter { holds($0) && !$0.isGone }
    }
    private static func line(_ r: Removed) -> Line? {
        guard holds(r) else { return nil }
        return Line(name: r.item.name, size: r.item.size, simulator: { if case .simulator(let id) = r.item.kind { id } else { nil } }(),
                    moves: r.moves.compactMap { m in m.mark.map { .init(from: m.from.path, to: m.to.path, mark: $0, cut: m.isCut ? true : nil) } }, reason: r.why.reason?.rawValue, byHand: r.why.isByHand)
    }

    public static func save(_ removed: [Removed], to file: URL) {
        let lines = removed.compactMap(line)
        guard !lines.isEmpty else { try? FileManager.default.removeItem(at: file); return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(lines).write(to: file, options: .atomic)
    }
}
