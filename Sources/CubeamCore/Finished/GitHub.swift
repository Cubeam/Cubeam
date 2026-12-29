import Foundation

/// A pull request as GitHub tells of it.
public struct Pull: Sendable, Equatable, Codable {
    public enum State: String, Sendable, Codable { case open, draft, merged, closed }
    public let number: Int, state: State
    /// The commit and the branch it was opened from.
    public let head: String, branch: String
    public init(number: Int, state: State, head: String, branch: String) { self.number = number; self.state = state; self.head = head; self.branch = branch }
}

/// GitHub's own program, `gh`, with the sign-in the person has given it. Cubeam only asks and never changes anything there.
/// Git alone cannot say that a branch was merged when its commits were squashed into one.
public struct GitHub: Sendable {
    public enum Link: Sendable, Equatable { case ready, signedOut, missing }

    let executable: URL
    let home: URL
    init(executable: URL, home: URL) { self.executable = executable; self.home = home }

    /// nil when it is not installed. A pretend Mac has a pretend one, so that no test asks the real GitHub.
    public static func locate(in w: Workspace) -> GitHub? {
        let places = w.trashOverride.map { [$0.deletingLastPathComponent().path + "/bin/gh"] }
            ?? ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/opt/local/bin/gh", w.home.path + "/.local/bin/gh", w.home.path + "/bin/gh", w.home.path + "/.nix-profile/bin/gh", "/run/current-system/sw/bin/gh"]
        return places.first(where: FileManager.default.isExecutableFile).map { GitHub(executable: URL(filePath: $0), home: w.home) }
    }
    public static func link(in w: Workspace) -> Link {
        guard let g = locate(in: w) else { return .missing }
        // Looks only at what is kept on this Mac. `auth status` would take a lost connection for a lost sign-in.
        return Command.succeeds(g.executable, ["auth", "token"], environment: g.environment, timeout: 15) ? .ready : .signedOut
    }

    private var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") && !$0.key.hasPrefix("GH_") }
        env["HOME"] = home.path
        // It calls git itself, and an app started by macOS knows only the system's folders.
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        for (k, v) in ["GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1", "NO_COLOR": "1", "GIT_TERMINAL_PROMPT": "0", "LC_ALL": "C"] { env[k] = v }
        return env
    }

    /// The last hundred of a project, and one question more for each branch that went to the server and is not among them.
    /// Throws when GitHub did not answer: not knowing is never the same as "there is none".
    func pulls(of branches: Set<String>, sent: Set<String>, heads: Set<String> = [], nameless: Set<String> = [], in repository: URL, git: Git) throws -> [Pull] {
        guard !branches.isEmpty || !nameless.isEmpty else { return [] }
        let place = try self.place(of: repository, git: git)
        var found = !nameless.isEmpty || branches.count > 2 || !branches.isSubset(of: sent) ? try ask(["--limit", "100"], place, repository) : []
        for b in branches.intersection(sent).subtracting(found.map(\.branch)).sorted().prefix(40) { found += try ask(["--head", b, "--limit", "10"], place, repository) }
        return found.filter { branches.contains($0.branch) || heads.contains($0.head) }
    }

    /// Every commit of one pull request. Nothing when GitHub did not answer.
    func commits(of number: Int, in repository: URL, git: Git) -> Set<String> {
        struct Answer: Decodable { struct Commit: Decodable { let oid: String }; let commits: [Commit] }
        guard let place = try? place(of: repository, git: git),
              let data = try? Command.run(executable, ["pr", "view", "\(number)", "--json", "commits"] + place, environment: environment, folder: repository, timeout: 40),
              let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return [] }
        return Set(answer.commits.map(\.oid))
    }

    /// Which project on GitHub to ask about. A fork's pull requests stand in the project it was made from, and `gh` finds that by itself when there is only one remote or a default was chosen.
    private func place(of repository: URL, git: Git) throws -> [String] {
        let lines = ((try? git.run(["config", "--get-regexp", "^remote\\..*\\.(url|gh-resolved)$"], in: repository)) ?? "").split(separator: "\n").map { $0.split(separator: " ", maxSplits: 1).map(String.init) }.filter { $0.count == 2 }
        guard !lines.isEmpty else { throw SafetyError.toolFailed }
        if lines.contains(where: { $0[0].hasSuffix(".gh-resolved") }) { return [] }
        let remotes = Dictionary(lines.map { (String($0[0].dropFirst(7).dropLast(4)), $0[1]) }, uniquingKeysWith: { a, _ in a })
        guard remotes.count > 1, let url = remotes["upstream"] ?? remotes["origin"] ?? remotes.values.first, let name = Self.name(of: url) else { return [] }
        return ["--repo", Self.realHost(name, of: url)]
    }
    /// Whoever has two accounts gives each a host name of its own in the settings of ssh. `gh` sees through that only where it looks for the project itself.
    private static func realHost(_ name: String, of address: String) -> String {
        let parts = name.split(separator: "/").map(String.init)
        guard parts.count == 3, parts[0] != "github.com", !address.hasPrefix("http"), !parts[0].hasPrefix("-"),
              let said = try? Command.run(URL(filePath: "/usr/bin/ssh"), ["-G", parts[0]], timeout: 5),
              let host = String(decoding: said, as: UTF8.self).split(separator: "\n").first(where: { $0.hasPrefix("hostname ") })?.dropFirst(9) else { return name }
        return ([host == "ssh.github.com" ? "github.com" : String(host)] + parts[1...]).joined(separator: "/")
    }
    /// "github.com/owner/project" out of any way to write its address. nil for a folder on this Mac.
    static func name(of address: String) -> String? {
        var s = address
        if let r = s.range(of: "://") { s = String(s[r.upperBound...]) } else if !s.contains("@") { return nil }
        if let at = s.firstIndex(of: "@") { s = String(s[s.index(after: at)...]) }
        s = s.replacingOccurrences(of: ":", with: "/")
        if s.hasSuffix(".git") { s = String(s.dropLast(4)) }
        let parts = s.split(separator: "/").map(String.init).filter { Int($0) == nil }
        return parts.count == 3 ? parts.joined(separator: "/") : nil
    }

    private func ask(_ words: [String], _ place: [String], _ repository: URL) throws -> [Pull] {
        struct Line: Decodable { let number: Int, state: String, isDraft: Bool?, headRefName: String, headRefOid: String }
        let data = try Command.run(executable, ["pr", "list", "--state", "all", "--json", "number,state,isDraft,headRefName,headRefOid"] + words + place,
                                   environment: environment, folder: repository, timeout: 40)
        return try JSONDecoder().decode([Line].self, from: data).compactMap { l in
            // Whoever opens a draft says that the work goes on.
            Pull.State(rawValue: l.state.lowercased()).map { Pull(number: l.number, state: $0 == .open && l.isDraft == true ? .draft : $0, head: l.headRefOid, branch: l.headRefName) }
        }
    }
}
