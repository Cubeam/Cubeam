import Darwin
import Foundation

/// Read-mostly git access. Never runs the repository's hooks or file monitor.
public struct Git: Sendable {
    public let executable: URL

    /// nil when git is not installed. Avoids Apple's stub, which would open an install dialog.
    public static func locate() -> Git? {
        for p in ["/opt/homebrew/bin/git", "/usr/local/bin/git", "/Library/Developer/CommandLineTools/usr/bin/git",
                  "/Applications/Xcode.app/Contents/Developer/usr/bin/git"]
        where FileManager.default.isExecutableFile(atPath: p) { return Git(executable: URL(filePath: p)) }
        return nil
    }

    @discardableResult
    func run(_ arguments: [String], in folder: URL, timeout: TimeInterval = 60) throws -> String {
        String(decoding: try data(arguments, in: folder, timeout: timeout), as: UTF8.self)
    }
    /// The same, for contents that need not be text.
    func data(_ arguments: [String], in folder: URL, timeout: TimeInterval = 60) throws -> Data {
        var env = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
        env["GIT_OPTIONAL_LOCKS"] = "0"
        env["GIT_TERMINAL_PROMPT"] = "0"
        env["LC_ALL"] = "C"
        // A project with large files needs `git-lfs` beside git, and an app started by macOS knows only the system's folders.
        env["PATH"] = (env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin") + ":/opt/homebrew/bin:/usr/local/bin"
        return try Command.run(executable, ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-C", folder.path] + arguments,
                               environment: env, timeout: timeout)
    }

    struct Listed { var path: String; var branch: String?; var locked: Bool; var head = "" }

    /// Linked worktrees only; the main checkout, always first, is dropped.
    func linkedWorktrees(of repository: URL) throws -> [Listed] {
        let text = try run(["worktree", "list", "--porcelain", "-z"], in: repository)
        return text.components(separatedBy: "\0\0").dropFirst().compactMap { block in
            var w = Listed(path: "", branch: nil, locked: false)
            for line in block.split(separator: "\0") {
                if line.hasPrefix("worktree ") { w.path = String(line.dropFirst(9)) }
                if line.hasPrefix("HEAD ") { w.head = String(line.dropFirst(5)) }
                if line.hasPrefix("branch refs/heads/") { w.branch = String(line.dropFirst(18)) }
                if line == "locked" || line.hasPrefix("locked ") { w.locked = true }
            }
            return w.path.isEmpty ? nil : w
        }
    }

    func count(_ arguments: [String], in folder: URL) throws -> Int {
        Int(try run(["rev-list", "--count"] + arguments, in: folder).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    // MARK: Changes `git status` does not mention

    /// Files a filter leaves something out of on their way into a commit: the results in a notebook, a key in a settings file. For git they are clean, and what was left out is only here.
    func editsAFilterHides(_ folder: URL) throws -> Int {
        let set = (try? run(["config", "--get-regexp", "--name-only", "^filter\\..*\\.(clean|process)$"], in: folder)) ?? ""
        // Git LFS brings back every byte.
        let names = Set(set.split(separator: "\n").map { $0.dropFirst(7).split(separator: ".").dropLast().joined(separator: ".") }).subtracting(["lfs"])
        guard !names.isEmpty else { return 0 }
        var some: [(path: String, id: String)] = [], edits = 0
        // Only those with a filter at all, and then only those with one of these.
        for line in try run(["ls-files", "-s", "-z", "--", ".", ":(exclude,attr:!filter)"], in: folder).split(separator: "\0") where line.hasPrefix("100") {
            guard let tab = line.firstIndex(of: "\t") else { continue }
            some.append((String(line[line.index(after: tab)...]), String(line[..<tab].split(separator: " ")[1])))
        }
        for start in stride(from: 0, to: some.count, by: 200) {
            let part = some[start..<min(start + 200, some.count)]
            let said = try run(["check-attr", "-z", "filter", "--"] + part.map(\.path), in: folder).split(separator: "\0", omittingEmptySubsequences: false)
            let mine = Set(stride(from: 0, to: said.count - 2, by: 3).filter { names.contains(String(said[$0 + 2])) }.map { String(said[$0]) })
            var st = stat()
            let here = part.filter { mine.contains($0.path) && lstat(folder.appending(path: $0.path).path, &st) == 0 && st.st_mode & S_IFMT == S_IFREG }
            guard !here.isEmpty else { continue }
            // What lies there just as it was committed needs no second look. Everything else is compared with what git would write there.
            let ids = try run(["hash-object", "--no-filters", "--"] + here.map(\.path), in: folder).split(separator: "\n").map(String.init)
            for (i, file) in here.enumerated() where ids.count != here.count || ids[i] != file.id {
                if try data(["cat-file", "--filters", "HEAD:" + file.path], in: folder) != Data(contentsOf: folder.appending(path: file.path)) { edits += 1 }
                // Enough to know that it stays.
                if edits >= 20 { return edits }
            }
        }
        return edits
    }

    /// Files marked `skip-worktree` or `assume-unchanged` whose contents are not those of the commit. `git status` never mentions them.
    func editsItWasToldToHide(_ folder: URL) throws -> Int {
        var marked: [(path: String, id: String)] = [], edits = 0
        for line in try run(["ls-files", "-v", "-s", "-z"], in: folder).split(separator: "\0") {
            guard let tag = line.first, tag == "S" || tag.isLowercase, let tab = line.firstIndex(of: "\t") else { continue }
            let facts = line[..<tab].split(separator: " "), path = String(line[line.index(after: tab)...])
            // One that was left out of a sparse checkout is not there at all.
            let place = folder.appending(path: path).path
            var st = stat()
            guard facts.count == 4, lstat(place, &st) == 0 else { continue }
            switch (facts[1].prefix(3), st.st_mode & S_IFMT) {
            case ("100", S_IFREG): marked.append((path, String(facts[2])))
            case ("120", S_IFLNK): if try run(["cat-file", "-p", String(facts[2])], in: folder) != FileManager.default.destinationOfSymbolicLink(atPath: place) { edits += 1 }
            // A submodule is a project of its own and is asked by itself.
            case ("160", S_IFDIR): break
            // Something else stands where git put it.
            default: edits += 1
            }
        }
        for start in stride(from: 0, to: marked.count, by: 200) {
            let some = marked[start..<min(start + 200, marked.count)]
            let ids = try run(["hash-object", "--"] + some.map(\.path), in: folder).split(separator: "\n").map(String.init)
            edits += ids.count == some.count ? zip(some, ids).count { $0.id != $1 } : some.count
        }
        return edits
    }
}
