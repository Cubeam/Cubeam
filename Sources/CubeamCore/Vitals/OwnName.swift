import Darwin
import Foundation

/// Runs a program so that macOS asks what *it* may do, not what the program that started it may do.
/// Without that, the menu bar would be judged by its own rights, and Full Disk Access is given to Cubeam.app only.
public enum OwnName {
    /// What it printed, or nil when it failed or took longer than `limit` seconds.
    public static func run(_ program: String, _ words: [String], limit: Double = 30) -> String? {
        guard let (child, out) = start(program, words) else { return nil }
        defer { close(out) }
        var data = Data()
        hear(out, of: child, limit: limit) { data.append(contentsOf: $0) }
        return end(of: child) ? String(decoding: data, as: UTF8.self) : nil
    }

    /// The same for long work: every line is handed on as soon as it is printed, the last one even without an end of line.
    /// `began` gets the number that a word to stop is sent to. After `limit` seconds that word is sent in any case. False when it failed.
    public static func follow(_ program: String, _ words: [String], limit: Double? = nil, began: (pid_t) -> Void = { _ in }, line: (String) -> Void) -> Bool {
        guard let (child, out) = start(program, words) else { return false }
        defer { close(out) }
        began(child)
        var rest = Data()
        hear(out, of: child, limit: limit) { some in
            rest.append(contentsOf: some)
            while let i = rest.firstIndex(of: 10) {
                line(String(decoding: rest[rest.startIndex..<i], as: UTF8.self))
                rest = Data(rest[(i + 1)...])
            }
        }
        if !rest.isEmpty { line(String(decoding: rest, as: UTF8.self)) }
        return end(of: child)
    }

    /// Everything it prints until it is done. The time is kept right here: a timer on a queue would come late when all the threads are busy.
    private static func hear(_ out: Int32, of child: pid_t, limit: Double?, _ take: (ArraySlice<UInt8>) -> Void) {
        var some = [UInt8](repeating: 0, count: 4096), late = limit.map { Date.now.addingTimeInterval($0) }
        while true {
            if let end = late {
                var p = pollfd(fd: out, events: Int16(POLLIN), revents: 0)
                let n = poll(&p, 1, Int32(max(0, min(end.timeIntervalSinceNow, 86_400)) * 1000) + 1)
                if n < 0, errno == EINTR { continue }
                if n == 0 || end < .now { kill(child, SIGTERM); late = nil; continue }
            }
            let n = read(out, &some, some.count)
            if n < 0, errno == EINTR { continue }
            guard n > 0 else { return }
            take(some[..<n])
        }
    }

    private static func end(of child: pid_t) -> Bool {
        var status: Int32 = 0
        while waitpid(child, &status, 0) == -1, errno == EINTR {}
        return status == 0
    }

    private static func start(_ program: String, _ words: [String]) -> (pid_t, Int32)? {
        var pipes: [Int32] = [0, 0]
        guard pipe(&pipes) == 0 else { return nil }
        var actions: posix_spawn_file_actions_t?, attributes: posix_spawnattr_t?
        posix_spawn_file_actions_init(&actions)
        posix_spawnattr_init(&attributes)
        defer { posix_spawn_file_actions_destroy(&actions); posix_spawnattr_destroy(&attributes) }
        posix_spawn_file_actions_adddup2(&actions, pipes[1], 1)
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
        // A thread of Dispatch holds signals back, and the child would inherit that: a word to stop (SIGTERM) would never reach it.
        var none = sigset_t(), plain = sigset_t()
        sigemptyset(&none); sigemptyset(&plain)
        for s in [SIGTERM, SIGINT, SIGHUP, SIGPIPE] { sigaddset(&plain, s) }
        posix_spawnattr_setsigmask(&attributes, &none)
        posix_spawnattr_setsigdefault(&attributes, &plain)
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF))
        // Not in any public header. Without it the program still runs, only with fewer rights.
        if let f = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_spawnattrs_setdisclaim") {
            _ = unsafeBitCast(f, to: (@convention(c) (UnsafeMutablePointer<posix_spawnattr_t?>, Int32) -> Int32).self)(&attributes, 1)
        }
        var arguments: [UnsafeMutablePointer<CChar>?] = ([program] + words).map { strdup($0) } + [nil]
        defer { arguments.forEach { free($0) } }
        var pid = pid_t(0)
        let ok = posix_spawn(&pid, program, &actions, &attributes, &arguments, environ)
        close(pipes[1])
        guard ok == 0 else { close(pipes[0]); return nil }
        return (pid, pipes[0])
    }
}
