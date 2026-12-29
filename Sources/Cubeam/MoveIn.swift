import AppKit
import CubeamCore

/// Up to 0.23.0 the app had another identifier. macOS takes one with a new identifier for a new app, so it fetches its own things itself.
/// First start: settings and records, then its right file name, and it starts afresh, because macOS reads some settings only once.
/// Second start: what macOS lets nobody but the old identifier touch, done by the little program in `Contents/Helpers` (`Sources/MoveInHelper`).
@MainActor enum MoveIn {
    private static let key = "moved", when = "moved.at"
    private enum Step { static let brought = 1, lastTry = 3, doneIn0240 = 9, done = 10 }

    /// Before a single setting is read.
    static func begin() {
        let app = Bundle.main.bundleURL, words = CommandLine.arguments.dropFirst()
        // From the install window nothing can be registered or renamed, and the installed one may be the one that is used.
        guard app.pathExtension == "app", !BarControl.isHelper, !words.contains(where: { $0.hasPrefix("--") }), !InstallWindow.isTemporary(app),
              let id = Bundle.main.bundleIdentifier, let old = OldName.id(before: id) else { return }
        let d = UserDefaults.standard, step = d.integer(forKey: key)
        switch step {
        case 0:
            guard d.persistentDomain(forName: old) != nil || FileManager.default.fileExists(atPath: folder(old).path) || app.lastPathComponent == OldName.app + ".app" else {
                d.set(Step.done, forKey: key)
                return
            }
            quit(old)
            for suffix in ["", BarControl.suffix] {
                guard let was = d.persistentDomain(forName: old + suffix), let store = suffix.isEmpty ? d : UserDefaults(suiteName: id + suffix) else { continue }
                for (k, v) in OldHome.settings(was) { store.set(v, forKey: k) }
            }
            bring(old, id)
            d.set(Step.brought, forKey: key)
            d.set(Date.now, forKey: when)
            d.synchronize()
            startAfresh(app)
        case Step.brought...Step.lastTry:
            // Only if it failed the first time: a program of the old version may have written something there since, and that must not replace the real records.
            if !FileManager.default.fileExists(atPath: folder(id).path) { bring(old, id) }
            d.set(help(app) || step == Step.lastTry ? Step.done : step + 1, forKey: key)
        case Step.doneIn0240 where d.object(forKey: when) != nil:
            // 0.24.0 left the permissions of the old identifier, and macOS lists them under the name of the little program.
            _ = help(app)
            d.set(Step.done, forKey: key)
        default:
            // Kept for a while, in case somebody has to go back to an older version.
            guard let at = d.object(forKey: when) as? Date, -at.timeIntervalSinceNow > 30 * 86_400 else { return }
            for suffix in ["", BarControl.suffix] { d.removePersistentDomain(forName: old + suffix) }
            d.removeObject(forKey: when)
        }
    }

    private static func help(_ app: URL) -> Bool {
        let said = OwnName.run(app.appending(path: "Contents/Helpers/Cubeam (eski).app/Contents/MacOS/MoveIn").path, [], limit: 20)
        NSLog("Cubeam moved in: \(said ?? "not finished")")
        return said != nil
    }
    private static func folder(_ id: String) -> URL { .applicationSupportDirectory.appending(path: id) }
    private static func bring(_ old: String, _ id: String) {
        do { try OldHome.bring(folder(old), to: folder(id)) } catch { NSLog("Cubeam moving in: \(error)") }
    }

    /// The old menu bar goes on running after an update, and an old copy may stand beside this one. Two of them must not write at once.
    private static func quit(_ old: String) {
        func isThere(_ a: NSRunningApplication) -> Bool { kill(a.processIdentifier, 0) == 0 || errno == EPERM }
        let menu = NSRunningApplication.runningApplications(withBundleIdentifier: old + BarControl.suffix), main = NSRunningApplication.runningApplications(withBundleIdentifier: old)
        (menu + main).forEach { $0.terminate() }
        for _ in 0..<50 where (menu + main).contains(where: isThere) { usleep(100_000) }
        menu.filter(isThere).forEach { $0.forceTerminate() }
        // It is in the middle of a clean-up or a question, and finishes that first.
        if let busy = main.first(where: isThere) { busy.activate(); exit(0) }
    }

    private static func startAfresh(_ app: URL) {
        let place = OldHome.rightName(app), how = NSWorkspace.OpenConfiguration(), opened = DispatchSemaphore(value: 0)
        how.createsNewApplicationInstance = true
        nonisolated(unsafe) var isOpen = false
        NSWorkspace.shared.openApplication(at: place, configuration: how) { isOpen = $0 != nil && $1 == nil; opened.signal() }
        if opened.wait(timeout: .now() + 15) == .success, isOpen { exit(0) }
        // Then this one goes on under the name it was opened with.
        if place != app { renamex_np(place.path, app.path, UInt32(RENAME_EXCL)) }
    }
}
