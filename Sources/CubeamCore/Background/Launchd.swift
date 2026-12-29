import Foundation

/// The part of macOS that starts things by their launch files, spoken to with its own tool and only for this person.
/// Nothing here is ever switched off by name (`launchctl disable`): that leaves a record in macOS nobody can take away again.
public struct Launchd: Sendable {
    struct Job: Sendable, Equatable {
        /// nil while it does not run.
        var pid: pid_t?
        /// How the last run ended: 0 when well, below zero when it was stopped from outside.
        var status: Int
    }
    var jobs: @Sendable () -> [String: Job]
    /// Those the person has switched off by name.
    var off: @Sendable () -> Set<String>
    var holds: @Sendable (_ label: String) -> Bool
    /// Stops it and forgets the file until the next login. True when macOS has let go of it.
    var letGo: @Sendable (_ label: String) -> Bool
    var take: @Sendable (_ file: URL) -> Bool

    /// Knows nothing and does nothing.
    static let none = Launchd(jobs: { [:] }, off: { [] }, holds: { _ in false }, letGo: { _ in false }, take: { _ in false })

    private static let tool = "/bin/launchctl"
    static let live = Launchd(
        jobs: { table(in: Shell.run(tool, ["list"], limit: 5) ?? "") },
        off: { names(in: Shell.run(tool, ["print-disabled", "gui/\(getuid())"], limit: 5) ?? "") },
        holds: { Shell.run(tool, ["list", $0], limit: 5) != nil },
        letGo: { label in
            _ = Shell.run(tool, ["bootout", "gui/\(getuid())/\(label)"], limit: 25)
            // It answers at once and goes on waiting for the program to end.
            for _ in 0..<80 {
                if Shell.run(tool, ["list", label], limit: 5) == nil { return true }
                usleep(250_000)
            }
            return false
        },
        take: { Shell.run(tool, ["bootstrap", "gui/\(getuid())", $0.path], limit: 25) != nil })

    /// Of a pretend Mac: one small file for each that is loaded, with its number and how it ended.
    static func pretend(in root: URL) -> Launchd {
        let folder = root.appending(path: "launchd")
        @Sendable func file(_ label: String) -> URL { folder.appending(path: label) }
        return Launchd(
            jobs: {
                var out: [String: Job] = [:]
                for f in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                    let w = ((try? String(contentsOf: f, encoding: .utf8)) ?? "").split(separator: " ")
                    out[f.lastPathComponent] = Job(pid: w.first.flatMap { pid_t($0) }, status: w.last.flatMap { Int($0) } ?? 0)
                }
                return out
            },
            off: { [] },
            holds: { FileManager.default.fileExists(atPath: file($0).path) },
            letGo: { (try? FileManager.default.removeItem(at: file($0))) != nil || !FileManager.default.fileExists(atPath: file($0).path) },
            take: { url in
                guard let f = LaunchFile(url) else { return false }
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                return (try? Data("- 0".utf8).write(to: file(f.label))) != nil
            })
    }

    /// Lines such as `612	0	uz.sayt.front`, and `-` in the place of the number of one that does not run.
    static func table(in list: String) -> [String: Job] {
        var out: [String: Job] = [:]
        for line in list.split(separator: "\n") {
            let w = line.split(separator: "\t")
            guard w.count == 3, let status = Int(w[1]) else { continue }
            out[String(w[2])] = Job(pid: pid_t(w[0]), status: status)
        }
        return out
    }
    /// Lines such as `"uz.sayt.front" => disabled`. Older ones say `true`.
    static func names(in text: String) -> Set<String> {
        Set(text.split(separator: "\n").compactMap { line in
            let p = line.split(separator: "\"")
            return p.count == 3 && ["disabled", "true"].contains(where: p[2].hasSuffix) ? String(p[1]) : nil
        })
    }
}

/// Which of those macOS starts keep ending with an error. One look says little: it may be the first run after a mend.
struct FailureWatch {
    static let least = 3, span: TimeInterval = 600
    private struct Seen { var status: Int, since: Date, times = 1, pid: pid_t?, isAtWork = false }
    private var seen: [String: Seen] = [:]

    mutating func look(_ jobs: [String: Launchd.Job], at now: Date = .now) {
        for (label, job) in jobs where !label.hasPrefix("com.apple.") && !label.hasPrefix("application.") {
            guard Self.isError(job.status) else { seen[label] = nil; continue }
            guard var s = seen[label], s.status == job.status else { seen[label] = Seen(status: job.status, since: now, pid: job.pid); continue }
            s.times += 1
            // The same run at two looks: it holds, whatever became of the one before.
            s.isAtWork = job.pid != nil && job.pid == s.pid
            s.pid = job.pid
            seen[label] = s
        }
        seen = seen.filter { jobs[$0.key] != nil }
    }
    /// The number it ends with.
    func failure(of label: String, at now: Date = .now) -> Int? {
        guard let s = seen[label], !s.isAtWork, s.times >= Self.least, now.timeIntervalSince(s.since) >= Self.span else { return nil }
        return s.status
    }
    /// Stopped from outside is no error: by a signal, or by one a shell has passed on.
    static func isError(_ status: Int) -> Bool { status > 0 && ![130, 137, 143].contains(status) }
}
