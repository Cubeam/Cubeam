import Foundation
import Testing
@testable import CubeamCore

/// One folder for everything a run of the tests writes, and nothing of it stays afterwards.
/// A run that is stopped or crashes cannot tidy up behind itself, and two gigabytes stayed each time: the next run does it for it.
enum Scratch {
    private static let start = "cubeam-sinov-"
    private static let folder: URL = {
        let fm = FileManager.default, all = fm.temporaryDirectory, own = all.appending(path: start + "\(getpid())")
        for name in (try? fm.contentsOfDirectory(atPath: all.path)) ?? [] where name.hasPrefix(start) {
            // Another run may be at work at this moment, in another copy of the project.
            guard let pid = pid_t(name.dropFirst(start.count)), pid == getpid() || kill(pid, 0) != 0 && errno == ESRCH else { continue }
            clear(all.appending(path: name))
        }
        try? fm.createDirectory(at: own, withIntermediateDirectories: true)
        // Takes only what is empty.
        atexit { rmdir(Scratch.folder.path) }
        return own
    }()

    /// A place nobody has used yet. Nothing is there.
    static func place(_ name: String = "") -> URL { folder.appending(path: name + UUID().uuidString) }

    /// Tests close folders and lock files, and one of these is enough to keep all the rest where it is.
    static func clear(_ url: URL) {
        let fm = FileManager.default
        if (try? fm.removeItem(at: url)) != nil || Remover.isGone(url) { return }
        unlock(url)
        try? fm.removeItem(at: url)
    }
    /// Never goes where a link leads.
    static func unlock(_ url: URL) {
        for args in [["/usr/bin/chflags", "-R", "nouchg,noschg", url.path], ["/bin/chmod", "-R", "-N", url.path], ["/bin/chmod", "-R", "u+rwX", url.path]] {
            _ = try? Command.run(URL(filePath: args[0]), Array(args.dropFirst()), timeout: 60)
        }
    }
}

@Suite struct ScratchTests {
    private func lay(linkedTo outside: URL) throws -> URL {
        let s = try Sandbox(), closed = try s.file("closed/a").deletingLastPathComponent(), locked = try s.file("locked")
        try s.fm.createSymbolicLink(at: s.root.appending(path: "link"), withDestinationURL: outside)
        chmod(closed.path, 0o555); chflags(locked.path, UInt32(UF_IMMUTABLE))
        return s.root
    }
    @Test func nothingOfASandboxStays() throws {
        let outside = Scratch.place(), kept = outside.appending(path: "a"), fm = FileManager.default
        defer { Scratch.clear(outside) }
        try fm.createDirectory(at: outside, withIntermediateDirectories: true); try Data("a".utf8).write(to: kept)
        chmod(kept.path, 0o400)
        let root = try lay(linkedTo: outside)
        #expect(Remover.isGone(root))
        // What a link in it led to is as it was.
        var st = stat()
        #expect(lstat(kept.path, &st) == 0 && st.st_mode & 0o777 == 0o400)
    }
}
