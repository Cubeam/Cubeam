import Foundation

/// Who works on a folder without standing in it. An agent opened in the project goes into a worktree by its path, and an app that holds many projects stands in none of them.
struct Elsewhere: Sendable {
    let home: URL
    /// A record nobody has written to for so long belongs to a talk that is over or was cut off.
    static let alive: TimeInterval = 900
    /// The agent may have gone on to another worktree since it named this one.
    static let recent: TimeInterval = 1800
    private static let tail: UInt64 = 2_000_000

    // MARK: Talks

    /// By the records Claude Code and Codex write themselves. Only where the folder is named and whether the last turn has ended is looked at.
    func talk(about folder: URL, of repository: URL, now: Date = .now) -> Presence {
        let full = Set([folder.path, SafetyGuard.canonical(folder).path]).map { Data($0.utf8) }
        // From the project one step is enough: `cd .claude/worktrees/login`.
        let short = folder.path.hasPrefix(repository.path + "/") ? [Data(folder.path.dropFirst(repository.path.count + 1).utf8)] : []
        var out = Presence.nobody
        for f in claudeRecords(folder, repository) + codexRecords() where out < .working && now.timeIntervalSince(f.changed) < Self.alive {
            let names = f.isCodex ? full : full + short
            guard let data = Self.end(of: f.url), names.contains(where: { Self.isNamed($0, in: data) }) || f.isCodex && Self.start(of: f.url).map({ d in names.contains { Self.isNamed($0, in: d) } }) == true else { continue }
            guard let isOver = f.isCodex ? Self.isCodexOver(data) : Self.isClaudeOver(data, about: names, isPart: f.isPart, now: now) else { continue }
            // The one that stands in the folder itself is known by its program.
            if !isOver { out = .working } else if !f.isOwn { out = max(out, .resting) }
        }
        return out
    }

    private struct Record { let url: URL, changed: Date; var isCodex = false, isPart = false, isOwn = false }

    private func claudeRecords(_ folder: URL, _ repository: URL) -> [Record] {
        let place = home.appending(path: ".claude/projects"), own = LastWord.key(folder), key = LastWord.key(repository)
        let all = ((try? FileManager.default.contentsOfDirectory(atPath: place.path)) ?? []).filter { $0 == own || $0 == key || $0.hasPrefix(key + "-") }
        return all.flatMap { name -> [Record] in
            Self.list(place.appending(path: name)).flatMap { u -> [Record] in
                if u.pathExtension == "jsonl" { return [Record(url: u, changed: Self.changed(u), isOwn: name == own)] }
                // Its helpers write each into a record of its own, while the talk itself is silent.
                return Self.list(u.appending(path: "subagents")).filter { $0.pathExtension == "jsonl" }.map { Record(url: $0, changed: Self.changed($0), isPart: true, isOwn: name == own) }
            }
        }
    }
    private func codexRecords() -> [Record] {
        let place = home.appending(path: ".codex/sessions")
        guard let walk = FileManager.default.enumerator(at: place, includingPropertiesForKeys: [.contentModificationDateKey]) else { return [] }
        return walk.compactMap { $0 as? URL }.filter { $0.pathExtension == "jsonl" }.map { Record(url: $0, changed: Self.changed($0), isCodex: true) }
    }

    /// nil when it does not work on this folder.
    static func isClaudeOver(_ data: Data, about names: [Data], isPart: Bool = false, now: Date = .now) -> Bool? {
        struct Line: Decodable { struct Message: Decodable { let stop_reason: String? }; let type: String?, isSidechain: Bool?, cwd: String?, timestamp: String?, message: Message? }
        var isOver: Bool?, isMeant = false
        for line in data.split(separator: 10).reversed() {
            if isOver != nil, isMeant { break }
            let names = names.filter { line.range(of: $0) != nil }
            guard isOver == nil || !names.isEmpty, let l = try? JSONDecoder().decode(Line.self, from: Data(line)), l.type == "assistant" || l.type == "user", isPart || l.isSidechain != true else { continue }
            if isOver == nil { isOver = l.type == "assistant" && ["end_turn", "stop_sequence"].contains(l.message?.stop_reason ?? "") }
            // What a command has printed may name every worktree there is. What the agent itself names, or where it stands, is its work.
            guard l.type == "assistant" || names.contains(where: { n in l.cwd.map { Data($0.utf8).starts(with: n) } == true }), names.contains(where: { isNamed($0, in: line) }) else { continue }
            guard let at = l.timestamp.flatMap({ try? Date($0, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) }), now.timeIntervalSince(at) < recent else { break }
            isMeant = true
        }
        return isMeant ? isOver ?? false : nil
    }
    /// `login` is not meant where `login-2` is named.
    private static func isNamed(_ name: Data, in line: Data) -> Bool {
        var from = line.startIndex
        while let r = line.range(of: name, in: from..<line.endIndex) {
            guard r.upperBound < line.endIndex else { return true }
            let next = line[r.upperBound], c = Character(UnicodeScalar(next))
            if next < 128, !c.isLetter, !c.isNumber, !"-_.".contains(c) { return true }
            from = r.upperBound
        }
        return false
    }
    static func isCodexOver(_ data: Data) -> Bool {
        struct Line: Decodable { struct Load: Decodable { let type: String? }; let type: String?, payload: Load? }
        for line in data.split(separator: 10).reversed() {
            guard let l = try? JSONDecoder().decode(Line.self, from: Data(line)), l.type == "event_msg", let what = l.payload?.type else { continue }
            if ["task_complete", "turn_complete", "turn_aborted"].contains(what) { return true }
            if ["task_started", "turn_started"].contains(what) { return false }
        }
        return false
    }

    private static func list(_ folder: URL) -> [URL] { (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] }
    private static func changed(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast }
    private static func end(of u: URL) -> Data? {
        guard let file = try? FileHandle(forReadingFrom: u) else { return nil }
        defer { try? file.close() }
        let size = (try? file.seekToEnd()) ?? 0
        try? file.seek(toOffset: size > tail ? size - tail : 0)
        return try? file.readToEnd()
    }
    /// Codex says in the first line in which folder a talk was opened.
    private static func start(of u: URL) -> Data? {
        guard let file = try? FileHandle(forReadingFrom: u) else { return nil }
        defer { try? file.close() }
        return try? file.read(upToCount: 4096)
    }

    // MARK: Editors and containers

    /// VS Code, Cursor and their kin keep one small file open for every window, and beside it stands which folder the window shows.
    static func isInEditor(_ folder: URL, _ open: [String]) -> Bool {
        struct Window: Decodable { let folder: String? }
        let real = SafetyGuard.canonical(folder).path
        return Set(open.filter { $0.contains("/User/workspaceStorage/") }.map { ($0 as NSString).deletingLastPathComponent }).contains { place in
            guard let data = try? Data(contentsOf: URL(filePath: place + "/workspace.json")), let w = try? JSONDecoder().decode(Window.self, from: data),
                  let shown = w.folder.flatMap(URL.init(string:)), shown.isFileURL else { return false }
            let path = SafetyGuard.canonical(shown).path
            return path == real || path.hasPrefix(real + "/")
        }
    }

    /// A container that was started from this folder or sees it. It keeps no file open while it waits. nil when Docker is there and says nothing.
    static func isInContainer(_ folder: URL, docker: URL?, wait: TimeInterval = 10) -> Bool? {
        guard let docker, FileManager.default.isExecutableFile(atPath: docker.path) else { return false }
        let began = ContinuousClock.now, data: Data
        do { data = try Command.run(docker, ["ps", "--no-trunc", "--format", "{{.Mounts}},{{.Label \"com.docker.compose.project.working_dir\"}}"], timeout: wait) }
        // Where it does not run at all, it says so itself and at once.
        catch is Command.Failure where ContinuousClock.now - began < .seconds(wait * 0.9) { return false }
        catch { return nil }
        let real = SafetyGuard.canonical(folder).path
        return String(decoding: data, as: UTF8.self).split(whereSeparator: { $0 == "\n" || $0 == "," }).contains { one in
            // Docker Desktop writes the way as its own machine sees it.
            let path = one.hasPrefix("/host_mnt/") ? one.dropFirst(9) : one
            return path == real || path.hasPrefix(real + "/")
        }
    }
}
