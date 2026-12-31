import Foundation

/// A background service that lies inside the app itself (`SMAppService`). macOS lets only the app sign it off, so Cubeam does not stop it:
/// it may run on out of the Trash after its app has gone, and then the person is told so.
enum InnerService {
    /// Whether the app keeps one at the places macOS knows.
    static func isHeld(by app: URL) -> Bool {
        [("LaunchDaemons", "plist"), ("LaunchAgents", "plist"), ("LoginItems", "app")].contains { folder, kind in
            ((try? FileManager.default.contentsOfDirectory(atPath: app.appending(path: "Contents/Library/\(folder)").path)) ?? []).contains { ($0 as NSString).pathExtension.lowercased() == kind }
        }
    }

    /// Whether anything still runs out of an app that has moved. A service may end a moment after its app, so it is given that moment.
    /// `programs`: where every program of the Mac runs from. macOS tells the place a program has now, not the one it was started from.
    static func runs(in app: URL, patience: Duration = .seconds(3), programs: @Sendable () -> [String] = programs) async -> Bool {
        guard isHeld(by: app) else { return false }
        let inside = SafetyGuard.canonical(app).path + "/", end = ContinuousClock.now + patience
        while programs().contains(where: { $0.hasPrefix(inside) }) {
            if ContinuousClock.now >= end || Task.isCancelled { return true }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return false
    }

    /// Also those of the administrator: where they run from is no secret.
    @Sendable static func programs() -> [String] {
        var pids = [pid_t](repeating: 0, count: 8192)
        let bytes = proc_listpids(UInt32(PROC_ALL_PIDS), 0, &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        return pids.prefix(max(0, Int(bytes)) / MemoryLayout<pid_t>.size).compactMap { pid in
            var own = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
            return pid > 0 && proc_pidpath(pid, &own, UInt32(own.count)) > 0 ? String(cString: own) : nil
        }
    }
}
