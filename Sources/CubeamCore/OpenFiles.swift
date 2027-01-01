import Darwin
import Foundation
import Synchronization

/// Files the person's own programs hold open at this moment. A build in progress keeps its cache open.
struct OpenFiles: Sendable {
    private(set) var paths: [String]
    /// Being written to, or programs at work.
    private let busy: [String]
    /// Open in a program of the person. macOS itself reads everywhere, to make things findable, and so does Cubeam.
    private let held: [String]

    static func now() -> OpenFiles {
        var pids = [pid_t](repeating: 0, count: 8192)
        let bytes = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var paths: [String] = [], busy: [String] = [], held: [String] = []
        let me = Bundle.main.executablePath
        for pid in pids.prefix(max(0, Int(bytes)) / MemoryLayout<pid_t>.size) where pid > 0 && !isNewborn(pid) {
            // A program keeps no open file for its own code, yet needs it to the end.
            var own = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4), name = ""
            if proc_pidpath(pid, &own, UInt32(own.count)) > 0 { name = String(cString: own); paths.append(name); busy.append(name) }
            let isPersons = name != me && !["/System/", "/usr/libexec/", "/usr/sbin/"].contains(where: name.hasPrefix) && !isOurs(pid)
            for fd in descriptors(of: pid) where fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) {
                var info = vnode_fdinfowithpath()
                let size = Int32(MemoryLayout<vnode_fdinfowithpath>.size)
                guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &info, size) == size else { continue }
                paths.append(withUnsafeBytes(of: &info.pvip.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) })
                if info.pfi.fi_openflags & UInt32(FWRITE) != 0 { busy.append(paths.last!) }
                if isPersons { held.append(paths.last!) }
            }
        }
        return OpenFiles(paths: paths, busy: busy, held: held)
    }

    /// A git of ours that is just being started. Until it becomes its own program it holds a copy of all we had open, also of what we have closed since.
    /// `O_CLOEXEC` does not keep it from that. What we still hold is seen with ourselves.
    private static func isNewborn(_ pid: pid_t) -> Bool {
        var facts = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        return proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &facts, size) == size && facts.pbi_ppid == UInt32(getpid()) && facts.pbi_flags & UInt32(PROC_FLAG_EXEC) == 0
    }

    /// The gits this very program has started, and what those have started.
    private static func isOurs(_ pid: pid_t) -> Bool {
        var one = pid, facts = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        for _ in 0..<6 where one > 1 {
            if one == getpid() { return true }
            guard proc_pidinfo(one, PROC_PIDTBSDINFO, 0, &facts, size) == size else { return false }
            one = pid_t(facts.pbi_ppid)
        }
        return false
    }

    /// A program may open more between the two questions. A list that filled its room is asked for again, or what did not fit would count as closed.
    fileprivate static func descriptors(of pid: pid_t) -> [proc_fdinfo] {
        let one = MemoryLayout<proc_fdinfo>.size
        var room = Int(proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)) / one
        guard room > 0 else { return [] }
        while true {
            room += 64
            var list = [proc_fdinfo](repeating: proc_fdinfo(), count: room)
            let got = max(0, Int(proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &list, Int32(room * one)))) / one
            if got < room { return Array(list.prefix(got)) }
            room *= 2
        }
    }

    private static let last = Mutex<(at: Date, files: OpenFiles)?>(nil)
    /// Not older than two seconds: asking every program anew for each of a thousand photos would take minutes.
    /// A file that was changed since is asked about anew: whoever writes it may have come just now.
    static func recent(for url: URL, within seconds: TimeInterval = 2) -> OpenFiles {
        var st = stat()
        if let known = last.withLock({ $0 }), abs(known.at.timeIntervalSinceNow) < seconds, lstat(url.path, &st) == 0,
           Double(st.st_ctimespec.tv_sec) + Double(st.st_ctimespec.tv_nsec) / 1e9 < known.at.timeIntervalSince1970 { return known.files }
        return anew()
    }
    /// Before a row of questions about many files: what was seen for somebody else a second ago may miss a program opened since.
    @discardableResult static func anew() -> OpenFiles {
        let at = Date(), files = now()
        // Two may look at the same time. What the earlier one saw does not replace what was seen after it.
        last.withLock { if $0.map({ $0.at < at }) ?? true { $0 = (at, files) } }
        return files
    }

    func touch(_ url: URL) -> Bool { Self.lead(paths, to: url) }
    /// A download, a recording, a virtual machine or an app at work. Whoever only looks at a film loses nothing when it moves.
    func workOn(_ url: URL) -> Bool { Self.lead(busy, to: url) }

    /// Read by a program of the person at this moment, if by nobody else.
    func hold(_ url: URL) -> Bool { Self.lead(held, to: url) }

    /// Asked twice: a program just being started holds what its parent had open for some thousandths of a second.
    static func isWorkedOn(_ url: URL) async -> Bool {
        guard now().workOn(url) else { return false }
        try? await Task.sleep(for: .milliseconds(100))
        return now().workOn(url)
    }

    private static func lead(_ paths: [String], to url: URL) -> Bool {
        let folder = SafetyGuard.canonical(url).path
        return paths.contains { $0 == folder || $0.hasPrefix(folder + "/") }
    }
}

/// Cubeam may clean one thing while it reads the rest of the Mac. A folder its own reader stands in looks as if somebody were using it, though the reader is through with it in a moment.
public enum OwnReading {
    static func isIn(_ places: [String]) -> Bool {
        let folders = places.map { SafetyGuard.canonical(URL(filePath: $0)).path }
        return OpenFiles.descriptors(of: getpid()).contains { fd in
            guard fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) else { return false }
            var info = vnode_fdinfowithpath()
            let size = Int32(MemoryLayout<vnode_fdinfowithpath>.size)
            guard proc_pidfdinfo(getpid(), fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &info, size) == size else { return false }
            let path = withUnsafeBytes(of: &info.pvip.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            return folders.contains { path == $0 || path.hasPrefix($0 + "/") }
        }
    }
    /// Waits until the reader has left, and tries again should it have come back just then. All the checks before a removal stay as they are.
    public static func passing<T: Sendable>(_ item: CleanItem, for most: Duration = .seconds(5), _ move: @Sendable () async throws -> T) async throws -> T {
        let end = ContinuousClock.now + most
        while true {
            while isIn(item.places), .now < end { try? await Task.sleep(for: .milliseconds(40)) }
            do { return try await move() } catch SafetyError.inUse where .now < end && isIn(item.places) {}
        }
    }
}
