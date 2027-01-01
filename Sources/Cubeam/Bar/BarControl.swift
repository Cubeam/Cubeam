import AppKit
import CubeamCore
import ServiceManagement

/// The menu bar is a small app of its own inside Cubeam.app, so that it stays light and goes on when the main window is closed.
/// Both are the same program; its bundle tells it which one it is.
@MainActor enum BarControl {
    nonisolated static let suffix = ".menu"
    nonisolated static var isHelper: Bool { Bundle.main.bundleIdentifier?.hasSuffix(suffix) == true || CommandLine.arguments.contains("--bar") }
    nonisolated static var mainID: String {
        let id = Bundle.main.bundleIdentifier ?? OwnID.app
        return id.hasSuffix(suffix) ? String(id.dropLast(suffix.count)) : id
    }
    nonisolated static let scheme = "cubeam"

    /// Cubeam.app, asked from either of the two.
    nonisolated private static var mainApp: URL {
        let here = Bundle.main.bundleURL
        // Cubeam.app/Contents/Library/LoginItems/CubeamMenu.app
        return Bundle.main.bundleIdentifier?.hasSuffix(suffix) == true ? here.appending(path: "../../../..").standardizedFileURL : here
    }
    /// Fonts and pictures lie in the main app; the menu bar app inside it reads them from there.
    nonisolated static var resources: URL { mainApp.appending(path: "Contents/Resources") }
    nonisolated private static var helper: URL { mainApp.appending(path: "Contents/Library/LoginItems/CubeamMenu.app") }
    nonisolated private static var isBundled: Bool { mainApp.pathExtension == "app" }
    /// None for a bare debug binary: it carries the real app's identifier, and would quit the menu bar the person is using.
    private static var running: [NSRunningApplication] { isBundled ? NSRunningApplication.runningApplications(withBundleIdentifier: mainID + suffix) : [] }
    private static var service: SMAppService { .loginItem(identifier: mainID + suffix) }

    /// Version and place. One left over from before an update or a move is started again.
    static let stamp = "\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") \(mainApp.path)"

    // MARK: From the main app

    static var isWanted: Bool { BarStore().wanted }

    /// Called when the main app starts, and when the person flips the switch.
    static func show() {
        guard isBundled, isWanted, !InstallWindow.isTemporary(mainApp) else { return }
        Task {
            let store = BarStore(), old = running
            // After a move macOS still opens the old place at login, and fails there; see `Watch.registerIfMoved`.
            let isMoved = store.startsAtLogin && store.place != mainApp.path
            if !isMoved, !old.isEmpty, store.version == stamp { return }
            await quit(old)
            if isMoved {
                try? await service.unregister()
                do { try service.register() } catch {
                    Journal.problem(.login, error)
                    store.startsAtLogin = false
                }
                store.place = mainApp.path
                // Registering also starts it. If it were opened here as well, one of the two would step back.
                for _ in 0..<50 where store.startsAtLogin && running.isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
            }
            if running.isEmpty { open { if let e = $0 { Journal.problem(.panel, e) } } }
        }
    }

    /// The first check of somebody new has ended. True when the panel comes now and a word about it is due. From the install window it could not come, so there the waiting goes on.
    static func endWaiting() -> Bool {
        let store = BarStore()
        guard store.waits, !InstallWindow.isTemporary(mainApp) else { return false }
        (store.waits, store.isNews) = (false, true)
        show()
        return true
    }

    /// Always before unregistering: macOS stops by force the one it opened at login.
    private static func quit(_ old: [NSRunningApplication]) async {
        old.forEach { $0.terminate() }
        for _ in 0..<30 where !old.allSatisfy(\.isTerminated) { try? await Task.sleep(for: .milliseconds(100)) }
    }

    /// Started with this word, the menu bar waits for the one before it to go, then opens the panel where the person left it.
    nonisolated static let takesOver = "--take-over"
    nonisolated private static func open(_ words: [String] = [], done: @escaping @Sendable (Error?) -> Void) {
        let how = NSWorkspace.OpenConfiguration()
        how.activates = false
        how.addsToRecentItems = false
        how.createsNewApplicationInstance = !words.isEmpty
        how.arguments = words
        // Otherwise macOS tells the person "CubeamMenu is not open anymore" when one steps back for another.
        how.promptsUserIfNeeded = false
        NSWorkspace.shared.openApplication(at: helper, configuration: how) { done($1) }
    }

    /// Cubeam is being taken off the Mac (`SelfRemoval`). What the person has chosen stays written down, so `show` brings all of it back if nothing comes of that.
    static func leave() async {
        await quit(running)
        guard isBundled else { return }
        try? await service.unregister()
        BarStore().place = nil
    }

    static func set(_ on: Bool) {
        let store = BarStore()
        store.wanted = on
        if on { show(); return }
        store.startsAtLogin = false
        Task {
            await quit(running)
            if isBundled { try? await service.unregister() }
        }
    }

    /// The switch in the settings of the main app; the one in the panel goes through `--bar-login`.
    static func setLoginHere(_ on: Bool) async -> Bool {
        let store = BarStore()
        store.askedAboutLogin = true
        store.startsAtLogin = on
        guard isBundled else { return true }
        defer { tellChanged() }
        do {
            await quit(running)
            if on {
                try service.register()
                store.place = mainApp.path
                guard service.status == .enabled else { throw CocoaError(.featureUnsupported) }
                // Registering also starts it, as in `show`.
                for _ in 0..<50 where running.isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
                show()
            } else {
                try await service.unregister()
                store.place = nil
                show()
            }
            // `readLogin` may have looked in between.
            store.startsAtLogin = on
            return true
        } catch {
            Journal.problem(.login, error, ["status \(service.status.rawValue)"])
            store.startsAtLogin = !on
            show()
            return false
        }
    }

    /// The menu bar and the settings window each keep their own copy of the settings while they are open.
    nonisolated static var changed: Notification.Name { .init(mainID + suffix + ".changed") }
    nonisolated static func tellChanged() { if isBundled { DistributedNotificationCenter.default().postNotificationName(changed, object: nil, deliverImmediately: true) } }

    /// It can be turned off and on in System Settings as well, and macOS tells only the main app. Nothing but a clear answer counts.
    nonisolated static func readLogin() {
        let store = UserDefaults.standard, key = "bar.login"
        guard isBundled, store.string(forKey: BarStore.place) == mainApp.path else { return }
        let now: Bool? = switch SMAppService.loginItem(identifier: mainID + suffix).status { case .enabled: true; case .requiresApproval: false; default: nil }
        guard let now, now != store.bool(forKey: key) else { return }
        store.set(now, forKey: key)
        tellChanged()
    }

    /// `--bar-login on|off|look`, run by the menu bar in the main app's name: macOS lets only the main app register its helpers.
    nonisolated static func answerIfAsked() {
        let a = CommandLine.arguments
        if a.contains("--trash-size") {
            guard let bin = Bin.look(in: .live) else { exit(1) }
            // And how much of it this app moved there itself.
            let quick = QuickClean.waiting(in: .live, id: mainID).reduce(0) { $0 + $1.item.size }
            let ours = (TrashLedger.load(TrashLedger.file(in: .live, id: mainID)) + LeftDesk.waiting(in: .live, id: mainID)).reduce(0) { $0 + $1.item.size } + quick
            print(bin.size, ours, quick, bin.isEmpty ? 0 : 1)
            exit(0)
        }
        if a.contains(DiaryWork.argument) { DiaryWork.keepAndQuit() }
        if let i = a.firstIndex(of: QuickWords.argument) { QuickWords.answerAndQuit(Array(a[(i + 1)...])) }
        if let i = a.firstIndex(of: BackgroundWords.argument) { BackgroundWords.answerAndQuit(Array(a[(i + 1)...])) }
        if let i = a.firstIndex(of: LeftWords.argument) { LeftWords.answerAndQuit(Array(a[(i + 1)...])) }
        if let i = a.firstIndex(of: FinishedWords.argument) { FinishedWords.answerAndQuit(Array(a[(i + 1)...])) }
        guard let i = a.firstIndex(of: "--bar-login"), a.count > i + 1 else { return }
        if a[i + 1] == "look" { readLogin(); exit(0) }
        let service = SMAppService.loginItem(identifier: mainID + suffix)
        UserDefaults.standard.set(a[i + 1] == "on" ? mainApp.path : nil, forKey: BarStore.place)
        // Unregistering stops the asking menu bar by force when macOS opened it at login. It only asked not to be opened next time, so another takes over.
        if a[i + 1] == "off", ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"] == mainID + suffix, UserDefaults.standard.object(forKey: "bar.wanted") as? Bool ?? true {
            let opened = DispatchSemaphore(value: 0)
            open([takesOver]) { _ in opened.signal() }
            _ = opened.wait(timeout: .now() + 5)
        }
        do { if a[i + 1] == "on" { try service.register() } else { try service.unregister() } } catch {
            Journal.problem(.login, error, ["status \(service.status.rawValue)"])
            exit(1)
        }
        exit(a[i + 1] == "on" && service.status != .enabled ? 1 : 0)
    }

    // MARK: From the menu bar

    /// Told when the main app did not open, with the reason macOS gave.
    static var hasFailed: ((String) -> Void)?
    static func openMain(_ where: String) {
        guard isBundled, let url = URL(string: "\(scheme)://\(`where`)") else { return }
        let id = mainID
        Task {
            do { _ = try await NSWorkspace.shared.open([url], withApplicationAt: mainApp, configuration: .init()) } catch {
                Journal.problem(.panel, error)
                // Moved or renamed while this went on running: macOS knows where it is now.
                if let there = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id), (try? await NSWorkspace.shared.open([url], withApplicationAt: there, configuration: .init())) != nil { return }
                hasFailed?(error.localizedDescription)
            }
        }
    }

    /// A server of the person's own Mac, in their browser. A trial opens nothing.
    static func open(port: Int) {
        guard isBundled, let url = URL(string: "http://localhost:\(port)") else { return }
        NSWorkspace.shared.open(url)
    }

    /// The Trash is opened, not emptied: Cubeam deletes for good only what it moved there itself.
    static func openTrash() { NSWorkspace.shared.open(.homeDirectory.appending(path: ".Trash")) }

    enum Setting: String {
        case battery = "com.apple.Battery-Settings.extension", firewall = "com.apple.Network-Settings.extension?Firewall"
    }
    static func openSettings(_ s: Setting) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:" + s.rawValue)!) }

    /// Taken away by the person, from the menu bar itself.
    static func remove() {
        let store = BarStore()
        store.wanted = false
        store.startsAtLogin = false
        Task {
            _ = await setLogin(false)
            tellChanged()
            NSApp.terminate(nil)
        }
    }

    nonisolated static func setLogin(_ on: Bool) async -> Bool { await ask(["--bar-login", on ? "on" : "off"]) != nil }
    nonisolated static func lookAtLogin() async { _ = await ask(["--bar-login", "look"]) }
    /// Full Disk Access belongs to the main app, so it does the counting. nil without that access.
    /// `quick`: what a clean-up in the panel has left there.
    nonisolated static func trashSize() async -> (all: Bin, ours: Int64, quick: Int64)? {
        let sizes = await ask(["--trash-size"])?.split(whereSeparator: \.isWhitespace).compactMap { Int64($0) } ?? []
        return sizes.count == 4 ? (Bin(size: sizes[0], isEmpty: sizes[3] == 0), sizes[1], sizes[2]) : nil
    }

    /// Today's page of the disk's diary, or one go at it. Quiet work of some minutes. True when a part of it is left for another go.
    nonisolated static func keepDiary() async -> Bool {
        _ = await ask([DiaryWork.argument], limit: DiaryWork.limit + 60)
        return DiaryWork.keeper(in: FinishedWords.workspace()).hasPart
    }

    private nonisolated static var program: String? {
        var program = mainApp.appending(path: "Contents/MacOS/Cubeam").path
        #if DEBUG
        // A trial runs the bare binary.
        if !isBundled, FinishedDebug.play != nil || ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] != nil { program = Bundle.main.executablePath ?? program }
        #endif
        return FileManager.default.isExecutableFile(atPath: program) ? program : nil
    }
    /// The same for long work, line by line. Waits, so never on the main thread.
    nonisolated static func follow(_ words: [String], limit: Double? = nil, began: (pid_t) -> Void = { _ in }, line: (String) -> Void) -> Bool {
        program.map { OwnName.follow($0, words, limit: limit, began: began, line: line) } ?? false
    }

    /// Runs the main program for one short answer, answering for itself before macOS rather than for the menu bar.
    nonisolated static func ask(_ words: [String], limit: Double = 30) async -> String? {
        guard let program else { return nil }
        return await withCheckedContinuation { c in
            DispatchQueue.global(qos: .utility).async { c.resume(returning: OwnName.run(program, words, limit: limit)) }
        }
    }
}
