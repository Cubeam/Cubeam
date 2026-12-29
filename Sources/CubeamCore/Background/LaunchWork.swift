import Foundation

/// Takes launch files away and puts them back. The scripts they start are never touched.
/// It is done by the main program, like all that goes to the Trash, and what lies there is written down so that it can come back after this program has ended.
public struct LaunchWork: Sendable {
    /// What became of it, for whoever asked.
    public struct Answer: Codable, Sendable, Equatable {
        /// By the place of the file.
        public var done: [String] = []
        public var failed: [String: String] = [:]
        /// Back in its place, and macOS starts it only at the next login.
        public var sleeping: [String] = []
        public init() {}
    }
    private struct Line: Codable { let item: CleanItem, from: String, to: String, mark: FileMark? }

    private let workspace: Workspace, remover: Remover, file: URL
    public init(_ w: Workspace, id: String) {
        workspace = w
        remover = Remover(w, git: nil, runningApps: { [] })
        file = w.library.appending(path: "Application Support/\(id)/launchers.json")
    }

    /// Each by itself: one that does not go does not hold back the others.
    public func takeAway(_ items: [CleanItem]) async -> Answer {
        var answer = Answer(), gone = waiting
        for item in items {
            guard case .launcher = item.kind else { continue }
            do {
                let r = try await remover.moveToTrash(item)
                gone.removeAll { $0.item.id == item.id }
                gone.append(r)
                keep(gone)
                answer.done.append(item.url.path)
            } catch { answer.failed[item.url.path] = SafetyError.words(error) }
        }
        return answer
    }

    /// Back to its place, and macOS starts it as before if it did when it was taken away.
    public func putBack(_ paths: [String]) -> Answer {
        var answer = Answer(), left = waiting
        for path in paths {
            guard let r = left.last(where: { $0.item.url.path == path }) else { answer.failed[path] = SafetyError.words(SafetyError.missing); continue }
            do {
                try remover.putBack(r)
                left.removeAll { $0.item.url.path == path }
                keep(left)
                answer.done.append(path)
                guard case .launcher(let proof) = r.item.kind, proof.wasLoaded else { continue }
                // It ran before, so macOS had no doubt about the file. A mark set on the way through the Trash would keep it from starting ever again.
                removexattr(path, "com.apple.quarantine", XATTR_NOFOLLOW)
                if !workspace.launchd.take(r.item.url) { answer.sleeping.append(path) }
            } catch { answer.failed[path] = SafetyError.words(error) }
        }
        return answer
    }

    /// Taken away here, and still in the Trash.
    var waiting: [Removed] {
        guard let data = try? Data(contentsOf: file), let lines = try? JSONDecoder().decode([Line].self, from: data) else { return [] }
        return lines.map { Removed(item: $0.item, moves: [.init(from: URL(filePath: $0.from), to: URL(filePath: $0.to), mark: $0.mark)]) }.filter { !$0.isGone }
    }
    private func keep(_ all: [Removed]) {
        guard !all.isEmpty else { try? FileManager.default.removeItem(at: file); return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(all.flatMap { r in r.moves.map { Line(item: r.item, from: $0.from.path, to: $0.to.path, mark: $0.mark) } }).write(to: file, options: .atomic)
    }
}

extension Remover {
    /// macOS lets go of it first, or it would go on running without a file. When the file then does not move, macOS takes it in again.
    func rest(_ item: CleanItem, _ proof: LaunchProof) throws -> LaunchProof {
        guard let data = try? Data(contentsOf: item.url), LaunchFile.print(of: data) == proof.print, let now = LaunchFile(item.url), now.label == proof.label
        else { throw SafetyError.changedSinceScan("fayl özgargan") }
        var proof = proof
        proof.wasLoaded = workspace.launchd.holds(proof.label)
        if proof.wasLoaded, !workspace.launchd.letGo(proof.label) {
            // It has been told to end and may still do so a moment later, and then nothing would start it before the next login.
            // Its file stays, so macOS has to have it again. Until the old one has ended it answers that it has it still.
            for _ in 0..<20 {
                if workspace.launchd.take(item.url) { break }
                usleep(500_000)
            }
            throw SafetyError.inUse
        }
        return proof
    }
}

extension SafetyGuard {
    /// Only a plain file of the person's own right in ~/Library/LaunchAgents, and none of macOS or of Cubeam.
    func check(_ url: URL, _ st: stat, launching proof: LaunchProof) throws {
        guard url.deletingLastPathComponent().path == Workspace.real(LaunchFile.folder(in: workspace)).path, url.pathExtension == "plist" else { throw SafetyError.outsideAllowedArea }
        guard st.st_mode & S_IFMT == S_IFREG, st.st_nlink == 1, st.st_uid == getuid(), !proof.label.isEmpty, !proof.label.contains("/"),
              !proof.label.lowercased().hasPrefix("com.apple."), !OwnID.isOwn(proof.label) else { throw SafetyError.protectedPlace }
    }
}
