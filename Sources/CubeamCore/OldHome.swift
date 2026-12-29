import Foundation

/// What the app kept under its old identifier, and how it comes along (`MoveIn` in the app decides when).
public enum OldHome {
    /// These speak about the old program and where it stood. Without them the new one registers itself with macOS as if it had been moved.
    static let stays: Set<String> = ["bar.place", "bar.version", "watch.place", "access.asked", "access.hidden"]

    /// macOS names a place in the menu bar after the item.
    public static func settings(_ old: [String: Any]) -> [String: Any] {
        Dictionary(old.filter { !stays.contains($0.key) }.map { key, value in
            (key.hasPrefix("NSStatusItem ") && key.hasSuffix(" " + OldName.app) ? key.dropLast(OldName.app.count) + "Cubeam" : key, value)
        }, uniquingKeysWith: { a, _ in a })
    }

    /// A rename, so nothing is copied and a program that still writes there keeps its lock. If the new folder is there already, what lies in the old one wins:
    /// it holds months, the new one minutes. Can be done again after it was cut short.
    public static func bring(_ old: URL, to new: URL) throws {
        var from = stat(), to = stat()
        guard lstat(old.path, &from) == 0 else { return }
        let isFolder = { (s: stat) in s.st_mode & S_IFMT == S_IFDIR }
        if lstat(new.path, &to) == 0, isFolder(from), isFolder(to) {
            for name in try FileManager.default.contentsOfDirectory(atPath: old.path) { try bring(old.appending(path: name), to: new.appending(path: name)) }
            rmdir(old.path)
        } else if rename(old.path, new.path) != 0 {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSUnderlyingErrorKey: POSIXError(.init(rawValue: errno) ?? .EIO), NSFilePathErrorKey: old.path])
        }
    }

    /// Never over an app that already has the right name. The one it had when that did not work.
    public static func rightName(_ app: URL) -> URL {
        guard app.lastPathComponent == OldName.app + ".app" else { return app }
        let new = app.deletingLastPathComponent().appending(path: "Cubeam.app")
        return renamex_np(app.path, new.path, UInt32(RENAME_EXCL)) == 0 ? new : app
    }
}
