import Darwin
import Foundation

/// The technical lines: how a list was read, how a clean-up ended, when the program began and ended and what Mac it was.
/// A person who writes "it did not find X", "no room came free" or "it was suddenly gone" tells of something that never failed with an error, so these say what the errors cannot.
extension Journal {
    // MARK: Lists

    /// Reads a list and writes down how that went: how much was found, how long it took, and what did not open on the way.
    public nonisolated(nonsending) static func reading<T: Sendable>(_ what: String, _ work: nonisolated(nonsending) () async throws -> T, sum: (T) -> (count: Int, size: Int64)?) async throws -> T {
        guard let here else { return try await work() }
        let unread = Unread(), began = ProcessInfo.processInfo.systemUptime
        do {
            let out = try await Unread.$now.withValue(unread, operation: work)
            here.read(what, sum(out), unread, since: began)
            return out
        } catch {
            here.read(what, nil, unread, since: began, isStop(error) ? "stopped" : "failed")
            throw error
        }
    }

    /// `began` by the clock that stands still while the Mac sleeps.
    public func read(_ what: String, _ found: (count: Int, size: Int64)?, _ unread: Unread, since began: TimeInterval, _ end: String? = nil) {
        var d = Deed(.scanned, kind: what, size: found?.size)
        d.count = found?.count
        d.places = unread.places.isEmpty ? nil : unread.places.map(short)
        d.details = [end, "\(Int((ProcessInfo.processInfo.systemUptime - began).rounded()))s"].compactMap(\.self) + unread.words + moment()
        write(d)
    }

    // MARK: Clean-ups

    /// One line for a whole clean-up, or for the erasing after it. The single things have lines of their own.
    /// `free`: before it began. macOS gives room back late, so the next lines tell of the free room too.
    public static func cleaned(_ section: String, asked: Int, size: Int64, moved: Int = 0, erased: Int = 0, failed: Int = 0, left: Int = 0, held: Int64 = 0, free: Int64?) {
        guard let here else { return }
        var d = Deed(.cleaned, kind: section, size: size)
        d.count = asked
        d.details = [("moved", moved), ("erased", erased), ("failed", failed), ("left", left)].filter { $0.1 > 0 }.map { "\($0.0) \($0.1)" } + (held > 0 ? ["snapshots hold \(mb(held))"] : []) + (free.map { ["free before \(mb($0))"] } ?? []) + here.moment()
        here.write(d)
    }
    /// What an app that has gone left behind, and why it had to stay.
    public static func left(_ name: String, app: String, _ all: [Staying]) {
        guard let here, !all.isEmpty else { return }
        var d = Deed(.left, name, kind: "application", size: all.reduce(0) { $0 + $1.size })
        (d.app, d.places, d.details) = (app, all.map { here.short($0.path) }, all.map { "\($0.why.rawValue) \(mb($0.size))" })
        here.write(d)
    }

    // MARK: The program itself

    /// This program has begun. Says first how the last one went that never said that it ends: ended by force, by macOS, or with the whole Mac.
    public func opened(_ state: [String]) { opened(state, now: .now, isAlive: Self.isAlive, booted: Kernel.booted()) }
    func opened(_ state: [String], now: Date, isAlive: (Int32) -> Bool, booted: Date?) {
        // The window writes down the crashes of the panel too.
        let mine = deeds(since: now.addingTimeInterval(-Double(Self.days) * 86_400)).filter { $0.act == .crashed ? $0.name == (part == .panel ? "CubeamMenu" : "Cubeam") : $0.part == part }
        var open: [String: Deed] = [:]
        for d in mine {
            guard let run = d.details?.first, run.hasPrefix("run ") else {
                if d.act == .crashed, let last = open.max(by: { $0.value.at < $1.value.at }) { open[last.key] = nil }
                continue
            }
            switch d.act {
            case .started: open[run] = d
            case .ended, .lost: open[run] = nil
            default: break
            }
        }
        for (run, d) in open.sorted(by: { $0.value.at < $1.value.at }) {
            guard let pid = Int32(run.dropFirst(4)), pid == getpid() || !isAlive(pid) else { continue }
            var lost = Deed(.lost, at: now)
            lost.details = [run, "began \(d.at.formatted(.iso8601))"] + (booted.map { $0 > d.at } == true ? ["Mac restarted since"] : [])
            if let last = mine.last(where: { $0.at > d.at && $0.act != .crashed }) { lost.details?.append("last line \(last.at.formatted(.iso8601))") }
            write(lost)
        }
        var d = Deed(.started, at: now)
        d.details = ["run \(getpid())"] + state
        write(d)
    }
    /// It ends as it should.
    public func closed() {
        var d = Deed(.ended)
        d.details = ["run \(getpid())", "most memory \(Self.mb(Self.memory.most))"] + moment()
        write(d)
    }
    /// A Cubeam under this number. The number itself may belong to another program by now.
    static func isAlive(_ pid: Int32) -> Bool {
        var path = [UInt8](repeating: 0, count: 4096)
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        return length > 0 && String(decoding: path.prefix(Int(length)), as: UTF8.self).contains("/Cubeam")
    }

    /// What Mac this is and what Cubeam may do on it: the same words in every language, no name and no number that belongs to this Mac alone.
    public static func state(access: FullAccess, home: URL) -> [String] {
        let v = ProcessInfo.processInfo.operatingSystemVersion, disk = DiskSpace.current(at: home)
        return ["macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)", Feedback.text("hw.model"), Feedback.text("machdep.cpu.brand_string")?.filter { !"()".contains($0) }, "\(ProcessInfo.processInfo.physicalMemory >> 30)GB memory",
                disk.map { "free \(mb($0.free)) of \(mb($0.total))" }, "full access \(access)", "language \(Language.current.rawValue)"].compactMap(\.self)
    }
    /// The free room and the memory this program holds, at this moment.
    func moment() -> [String] {
        [DiskSpace.current(at: folder.appending(path: "../../../..").standardizedFileURL).map { "free \(Self.mb($0.free))" }, "memory \(Self.mb(Self.memory.now))"].compactMap(\.self)
    }
    static func mb(_ b: Int64) -> String { "\(b / 1_000_000)MB" }
    static var memory: (now: Int64, most: Int64) {
        var r = rusage_info_v4()
        let ok = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0) } }
        return ok == 0 ? (Int64(clamping: r.ri_phys_footprint), Int64(clamping: r.ri_lifetime_max_phys_footprint)) : (0, 0)
    }
    /// From the home folder on, as the places of a deed are.
    private func short(_ path: String) -> String {
        guard let home = folder.path.range(of: "/Library/Application Support/", options: .backwards).map({ String(folder.path[..<$0.lowerBound]) }), path == home || path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    // MARK: Forgetting at once

    private static let mark = "cleared"
    /// The person wants none of it kept. Reports of macOS from before this moment are not read again either.
    public func clear() {
        for f in files() { unlink(folder.appending(path: f.name).path) }
        let file = folder.appending(path: Self.mark).path
        unlink(file)
        close(open(file, O_WRONLY | O_CREAT | O_CLOEXEC | O_NOFOLLOW, 0o600))
    }
    var cleared: Date? {
        var st = stat()
        guard lstat(folder.appending(path: Self.mark).path, &st) == 0 else { return nil }
        return Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec))
    }
}
