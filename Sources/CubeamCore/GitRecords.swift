import Darwin
import Foundation

/// What git had written down about a worktree that now lies in the Trash: its branch, its index, its own history of steps.
/// Left in the repository it would keep the branch and the place taken, so that nobody could open either anew. Thrown away, the folder comes back and git does not know it.
/// So it lies here as long as the worktree lies in the Trash, and goes back into the repository with it.
struct GitRecords: Sendable {
    struct Note: Codable, Equatable {
        let path: String, repository: String, name: String, head: String, branch: String?
        /// Where the worktree lies in the Trash, and which folder that is.
        let trashed: String, mark: FileMark
    }
    let folder: URL
    init(in w: Workspace) {
        let id = Bundle.main.bundleIdentifier ?? OwnID.app, menu = ".menu"
        // The menu bar puts away and brings back the same ones.
        folder = w.library.appending(path: "Application Support/\(id.hasSuffix(menu) ? String(id.dropLast(menu.count)) : id)/git-records")
    }

    private func place(_ m: FileMark) -> URL { folder.appending(path: "\(m.node)-\(m.born)") }
    private func record(_ m: FileMark) -> URL { place(m).appending(path: "record") }
    func note(_ m: FileMark) -> Note? {
        (try? Data(contentsOf: place(m).appending(path: "note.json"))).flatMap { try? JSONDecoder().decode(Note.self, from: $0) }.flatMap { $0.mark == m ? $0 : nil }
    }
    private static func real(_ path: String) -> String { SafetyGuard.canonical(URL(filePath: path)).path }
    private static func common(_ repository: URL, _ git: Git) -> URL? {
        (try? git.run(["rev-parse", "--path-format=absolute", "--git-common-dir"], in: repository)).map { URL(filePath: $0.trimmingCharacters(in: .newlines)) }
    }

    /// Out of the repository and in here. false: git goes on knowing the worktree as before.
    func take(_ move: Removed.Move, of repository: URL, _ git: Git) -> Bool {
        guard let mark = move.mark, Remover.isGone(move.from), let common = Self.common(repository, git),
              // Somebody has locked it so that git never forgets it.
              let listed = try? git.linkedWorktrees(of: repository).first(where: { Self.real($0.path) == Self.real(move.from.path) }), !listed.locked, !listed.head.isEmpty else { return false }
        let fm = FileManager.default, all = common.appending(path: "worktrees")
        guard let name = (try? fm.contentsOfDirectory(atPath: all.path))?.first(where: { name in
            let own = all.appending(path: name, directoryHint: .isDirectory)
            guard let link = try? String(contentsOf: own.appending(path: "gitdir"), encoding: .utf8) else { return false }
            return Self.real(URL(filePath: link.trimmingCharacters(in: .newlines), relativeTo: own).deletingLastPathComponent().path) == Self.real(listed.path)
        }) else { return false }
        do {
            try fm.createDirectory(at: place(mark), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try JSONEncoder().encode(Note(path: move.from.path, repository: repository.path, name: name, head: listed.head, branch: listed.branch, trashed: move.to.path, mark: mark))
                .write(to: place(mark).appending(path: "note.json"), options: .atomic)
            try fm.moveItem(at: all.appending(path: name), to: record(mark))
        } catch { drop(mark); return false }
        // Git itself takes this folder away with the last of them. Only an empty one goes.
        rmdir(all.path)
        return true
    }

    /// The worktree stands in its place again. nil when nothing was kept for it, false when git could not be told.
    func bring(_ mark: FileMark, to url: URL, _ git: Git?) -> Bool? {
        guard let note = note(mark) else { return nil }
        defer { drop(mark) }
        let fm = FileManager.default, repository = URL(filePath: note.repository)
        guard let git, let common = Self.common(repository, git), let list = try? git.run(["worktree", "list", "--porcelain", "-z"], in: repository) else { return false }
        let lines = list.split(separator: "\0")
        guard !lines.contains(where: { $0.hasPrefix("worktree ") && Self.real(String($0.dropFirst(9))) == Self.real(url.path) }),
              (try? git.run(["cat-file", "-e", note.head + "^{commit}"], in: repository)) != nil else { return false }
        // Another worktree may have taken the name meanwhile.
        let all = common.appending(path: "worktrees")
        var name = note.name, n = 1
        while !Remover.isGone(all.appending(path: name)) { name = note.name + String(n); n += 1 }
        let own = all.appending(path: name)
        do {
            try fm.createDirectory(at: all, withIntermediateDirectories: true)
            try fm.moveItem(at: record(mark), to: own)
            if name != note.name { try Data("gitdir: \(own.path)\n".utf8).write(to: url.appending(path: ".git")) }
        } catch { return false }
        // The branch may be open elsewhere by now, or gone, or have gone on. Then the commit alone is opened: with the branch the files here would look like changes nobody has made.
        if let b = note.branch {
            let tip = (try? git.run(["rev-parse", "-q", "--verify", "refs/heads/" + b], in: repository))?.trimmingCharacters(in: .newlines)
            if tip != note.head || lines.contains("branch refs/heads/" + b) { _ = try? git.run(["update-ref", "--no-deref", "HEAD", note.head], in: url) }
        }
        return (try? git.run(["rev-parse", "HEAD"], in: url))?.trimmingCharacters(in: .newlines) == note.head
    }

    /// Only ever a folder in here, named by two numbers.
    @discardableResult func drop(_ mark: FileMark) -> Bool { (try? FileManager.default.removeItem(at: place(mark))) != nil }

    /// Those whose worktree has left the Trash without Cubeam: emptied in Finder, or put back there.
    func tidy(_ git: Git?) {
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            guard let data = try? Data(contentsOf: folder.appending(path: name + "/note.json")), let note = try? JSONDecoder().decode(Note.self, from: data), place(note.mark).lastPathComponent == name else { continue }
            let there = URL(filePath: note.trashed), before = URL(filePath: note.path)
            if FileMark(before) == note.mark { _ = bring(note.mark, to: before, git); continue }
            // Without the access to the disk the Trash cannot be read, and that says nothing.
            if Remover.isGone(there) || FileMark(there).map({ $0 != note.mark }) == true { drop(note.mark) }
        }
    }
}

extension Remover {
    /// At every start: git's records of worktrees that are not in the Trash any more.
    public func tidyRecords() { GitRecords(in: workspace).tidy(git) }
}
