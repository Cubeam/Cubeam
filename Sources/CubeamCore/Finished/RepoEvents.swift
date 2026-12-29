import CoreServices
import Foundation

/// Hears from macOS when git writes something in one of these projects: a commit, a push, a worktree made or taken away. Nothing is read and no time is spent until then.
public final class RepoEvents: @unchecked Sendable {
    /// A commit or a worktree that came or went; or something that went to the server or came from it.
    public enum Kind: Sendable { case local, server }
    private let told: @Sendable ([String: Kind]) -> Void
    private let repositories: [String]
    private var stream: FSEventStreamRef?

    /// `told` gets the projects in which something happened, a few seconds later and all at once.
    public init(_ repositories: [String], told: @escaping @Sendable ([String: Kind]) -> Void) {
        self.told = told
        self.repositories = repositories
        let folders = repositories.map { $0 + "/.git" }.filter { FileManager.default.fileExists(atPath: $0) }
        guard !folders.isEmpty else { return }
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let hear: FSEventStreamCallback = { _, info, count, paths, _, _ in
            guard let info, let list = Unmanaged<CFArray>.fromOpaque(paths).takeUnretainedValue() as? [String] else { return }
            Unmanaged<RepoEvents>.fromOpaque(info).takeUnretainedValue().hear(list.prefix(count))
        }
        guard let s = FSEventStreamCreate(nil, hear, &context, folders as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 3,
                                          FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents)) else { return }
        FSEventStreamSetDispatchQueue(s, DispatchQueue(label: "repositories", qos: .utility))
        FSEventStreamStart(s)
        stream = s
    }
    deinit { stop() }
    public func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream); FSEventStreamInvalidate(stream); FSEventStreamRelease(stream)
        self.stream = nil
    }

    private func hear(_ paths: some Sequence<String>) {
        var hit: [String: Kind] = [:]
        for p in paths {
            guard let kind = Self.kind(p), let r = repositories.first(where: { p.hasPrefix($0 + "/.git") }) else { continue }
            if hit[r] != .server { hit[r] = kind }
        }
        if !hit.isEmpty { told(hit) }
    }
    /// Objects come and go by the thousand, and every `git status` writes an index: they say nothing. What moves a branch or a worktree does.
    static func kind(_ path: String) -> Kind? {
        guard let r = path.range(of: "/.git"), !path.hasSuffix(".lock") else { return nil }
        let inside = path[r.upperBound...]
        if inside.isEmpty || inside == "/" { return .local }
        if ["/refs/remotes", "/logs/refs/remotes", "/packed-refs"].contains(where: { inside.hasPrefix($0) }) { return .server }
        let parts = inside.split(separator: "/")
        // The folder of a worktree itself, or the note of where it stands.
        guard parts.first == "worktrees" else { return nil }
        return parts.count == 2 || parts.dropFirst(2).elementsEqual(["HEAD"]) || parts.dropFirst(2).elementsEqual(["logs", "HEAD"]) ? .local : nil
    }
}
