import Foundation

/// Keeps what was read about whose files are whose, on this Mac only, so that each time only what changed since is read.
public actor OriginKeeper {
    public static let shared = OriginKeeper()
    private var readings: [URL: Task<OriginFacts, any Error>] = [:]

    public static func file(in w: Workspace, id: String) -> URL { w.library.appending(path: "Application Support/\(id)/origin/facts") }

    /// Whoever asks while it is being read waits for the same reading. It goes on when they leave, so that next time it is there.
    public func facts(in w: Workspace, file: URL?, fullAccess: Bool = true, isWaitedFor: Bool = true, note: @escaping @Sendable (String) -> Void = { _ in }) async throws -> OriginFacts {
        let key = file ?? w.home
        if let now = readings[key] { return try await now.value }
        let task = Task.detached(priority: isWaitedFor ? .userInitiated : .utility) {
            let old = file.flatMap(Self.load), new = try await OriginReader(w, isLive: w.trashOverride == nil, isWaitedFor: isWaitedFor, fullAccess: fullAccess, note: note).read(after: old)
            if let file { Self.save(new, to: file) }
            return new.facts
        }
        readings[key] = task
        defer { readings[key] = nil }
        return try await task.value
    }

    static func load(_ file: URL) -> OriginMemory? {
        guard let packed = try? Data(contentsOf: file) as NSData, let data = try? packed.decompressed(using: .lzfse) as Data else { return nil }
        return try? JSONDecoder().decode(OriginMemory.self, from: data)
    }
    /// It names every program on this Mac, so nobody else on it may read it.
    static func save(_ m: OriginMemory, to file: URL) {
        let fm = FileManager.default, folder = file.deletingLastPathComponent()
        guard let data = try? JSONEncoder().encode(m), let packed = try? (data as NSData).compressed(using: .lzfse) else { return }
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        guard (try? packed.write(to: file, options: .atomic)) != nil else { return }
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}
