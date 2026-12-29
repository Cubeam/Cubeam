import Darwin
import Foundation

/// Who is inside a folder at this moment.
public enum Presence: Int, Sendable, Codable, Comparable {
    case nobody
    /// A window of an editor shows it, or a program reads in it. Nobody can tell whether anybody works there.
    case open
    /// An agent that has said its last word and waits for the person, or a terminal nothing runs in.
    case resting
    case working
    public static func < (a: Presence, b: Presence) -> Bool { a.rawValue < b.rawValue }
}

/// The programs of this person and the folder each stands in.
struct Programs: Sendable {
    struct One: Sendable { var pid: pid_t, parent: pid_t, folder: String, began: TimeInterval, name: String, isAgent = false }
    let all: [One]

    static let agents: Set<String> = ["claude", "codex", "cursor-agent", "grok", "windsurf", "gemini", "opencode"]
    private static let shells: Set<String> = ["zsh", "bash", "sh", "fish", "login", "tmux", "screen", "nu"]

    static func now() -> Programs {
        var pids = [pid_t](repeating: 0, count: 8192)
        let bytes = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        return Programs(all: pids.prefix(max(0, Int(bytes)) / MemoryLayout<pid_t>.size).compactMap { pid in
            var at = proc_vnodepathinfo(), facts = proc_bsdinfo()
            let a = Int32(MemoryLayout<proc_vnodepathinfo>.size), f = Int32(MemoryLayout<proc_bsdinfo>.size)
            guard pid > 0, pid != getpid(), proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &at, a) == a, proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &facts, f) == f else { return nil }
            let folder = withUnsafeBytes(of: &at.pvi_cdir.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            var own = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
            let path = proc_pidpath(pid, &own, UInt32(own.count)) > 0 ? String(decoding: own.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self) : ""
            return One(pid: pid, parent: pid_t(facts.pbi_ppid), folder: folder, began: Double(facts.pbi_start_tvsec), name: path)
        })
    }

    /// Those that stand in the folder or below it. Only they are asked by which words they were started: that is the slow question.
    func inside(_ url: URL) -> [One] {
        let real = SafetyGuard.canonical(url).path
        return all.filter { $0.folder == real || $0.folder.hasPrefix(real + "/") }.map { var p = $0; p.isAgent = Self.isAgent(p); return p }
    }

    private static func isAgent(_ p: One) -> Bool {
        let last = (p.name as NSString).lastPathComponent
        // Claude's own installer names the program after its version.
        if agents.contains(last) || p.name.contains("/claude/versions/") { return true }
        guard ["node", "bun", "deno"].contains(last) || last.hasPrefix("python") else { return false }
        return words(of: p.pid).prefix(3).contains { w in agents.contains((w as NSString).lastPathComponent) || ["/claude-code/", "/@openai/codex/", "/gemini-cli/", "/cursor-agent/"].contains(where: w.contains) }
    }
    private static func words(of pid: pid_t) -> [String] {
        var ask = [CTL_KERN, KERN_PROCARGS2, pid], size = 0
        guard sysctl(&ask, 3, nil, &size, nil, 0) == 0, size > 4 else { return [] }
        var b = [UInt8](repeating: 0, count: size)
        guard sysctl(&ask, 3, &b, &size, nil, 0) == 0, size > 4 else { return [] }
        // How many there are, the program itself, zeros, and then the words.
        return b[4..<size].split(separator: 0).dropFirst().prefix(3).map { String(decoding: $0, as: UTF8.self) }
    }

    /// `isOver`: the conversation held in this folder has come to its end, as far as can be told. nil when there is nothing to tell it by.
    static func presence(_ inside: [One], isOver: Bool?, quiet: TimeInterval) -> Presence {
        guard !inside.isEmpty else { return .nobody }
        let agents = inside.filter(\.isAgent), ids = Set(inside.map(\.pid))
        let rest = inside.filter { p in
            if p.isAgent { return false }
            // What an agent brings with it starts together with it. What it started later is its work: a build, a test, a server.
            var up = p.parent, steps = 0
            while steps < 6, up > 1 {
                if let a = agents.first(where: { $0.pid == up }) { return p.began - a.began > 30 }
                guard let next = inside.first(where: { $0.pid == up }) else { break }
                up = next.parent; steps += 1
            }
            // A terminal is at rest while nothing but agents runs in it.
            guard shells.contains((p.name as NSString).lastPathComponent) else { return true }
            return inside.contains { $0.parent == p.pid && !$0.isAgent && ids.contains($0.pid) }
        }
        if !rest.isEmpty { return .working }
        if agents.isEmpty { return .resting }
        // A record that ends otherwise may still be an answer being written, though not for a quarter of an hour.
        return isOver == true || quiet >= (isOver == nil ? 120 : 900) ? .resting : .working
    }
}

/// Whether the talk with Claude in a folder waits for the person. Read from the last lines of its record, never from what was said.
enum LastWord {
    /// The name under which Claude keeps what was said in a folder.
    static func key(_ folder: URL) -> String { String(folder.path.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" }) }
    static func isOver(in folder: URL, home: URL) -> Bool? {
        let place = home.appending(path: ".claude/projects/\(key(folder))")
        let all = ((try? FileManager.default.contentsOfDirectory(at: place, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).filter { $0.pathExtension == "jsonl" }
        func changed(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast }
        guard let last = all.max(by: { changed($0) < changed($1) }), let file = try? FileHandle(forReadingFrom: last) else { return nil }
        defer { try? file.close() }
        let size = (try? file.seekToEnd()) ?? 0
        try? file.seek(toOffset: size > 262_144 ? size - 262_144 : 0)
        guard let data = try? file.readToEnd() else { return nil }
        return isOver(data)
    }
    static func isOver(_ data: Data) -> Bool? {
        struct Line: Decodable { struct Message: Decodable { let stop_reason: String? }; let type: String?, isSidechain: Bool?, message: Message? }
        for line in data.split(separator: 10).reversed() {
            guard let l = try? JSONDecoder().decode(Line.self, from: Data(line)), l.isSidechain != true else { continue }
            if l.type == "assistant" { return ["end_turn", "stop_sequence"].contains(l.message?.stop_reason ?? "") }
            if l.type == "user" { return false }
        }
        return nil
    }
}
