import CubeamCore
import Foundation
import IOKit.ps
import Synchronization

/// Keeps the diary of the disk going without a window: one quiet look a day, asked for by the menu bar or by the daily watch.
enum DiaryWork {
    static let argument = "--diary"
    /// The person's own "no" to the daily look.
    static let off = "diary.off"
    /// When the disk was last read, so that nobody has to open the diary to learn whether a page is due.
    static let read = "diary.read"

    static func keeper(in w: Workspace) -> DiaryKeeper { DiaryKeeper(DiskDiary.file(in: w, id: BarControl.mainID)) }
    static var onBattery: Bool { IOPSGetProvidingPowerSourceType(nil)?.takeUnretainedValue() as String? == kIOPMBatteryPowerKey }

    /// Only a diary the person began by looking at the disk once is carried on.
    static func isDue(_ d: UserDefaults = .standard) -> Bool {
        !d.bool(forKey: off) && DiaryRule.isDue(d.object(forKey: read) as? Date, onBattery: onBattery, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }

    /// Adds what has just been read to the diary, and today's free space to the levels the forecast is made from.
    static func write(_ found: (reading: DiskReading, arrivals: [Arrival]), in w: Workspace) async throws -> (diary: DiskDiary, levels: DiskHistory) {
        let store = BarStore()
        var levels = store.history
        levels.note(found.reading.free, on: DiskHistory.day(found.reading.at))
        store.history = levels
        let diary = try await keeper(in: w).keep(found.reading, arrivals: found.arrivals, levels: levels)
        UserDefaults.standard.set(found.reading.at, forKey: read)
        return (diary, levels)
    }

    /// Seconds one go reads, and the most a process of its own stays.
    static let go = 600.0, limit = 900.0
    /// The last goes, how each of them ended.
    static let goes = "diary.goes"
    private static let isStopped = Atomic(false)

    /// One go at the page of the day. True when the page is written.
    @discardableResult static func keepIfDue(in w: Workspace) async -> Bool {
        // Without full access the walk could raise a question out of nowhere. Then the page waits until the app is open.
        guard isDue(), AppModel.hasFullAccess() else { return false }
        let keeper = keeper(in: w)
        return await keeper.readAlone {
            guard let disk = DiskSpace.current(at: w.home) else { return false }
            let began = Date.now, isCarriedOn = keeper.hasPart, unread = Unread(), start = ProcessInfo.processInfo.systemUptime
            func note(_ end: String) {
                let line = "\(began.formatted(.iso8601)) \(Int(Date.now.timeIntervalSince(began))) s\(isCarriedOn ? ", carried on" : ""): \(end)"
                UserDefaults.standard.set(Array((UserDefaults.standard.stringArray(forKey: goes) ?? []).suffix(19)) + [line], forKey: goes)
            }
            do {
                switch try Unread.$now.withValue(unread, operation: { try DiskMapScanner(w, fullAccess: true).readOn(keeper.part, for: keeper.load(), disk: disk, seconds: go, isStopped: { isStopped.load(ordering: .relaxed) }) }) {
                case .part(let folders, let waiting):
                    note("\(folders) folders read, at least \(waiting) left")
                    Journal.here?.read("history", nil, unread, since: start, "\(folders) folders read, \(waiting) left")
                    return false
                case .whole(let reading, let arrivals):
                    _ = try await write((reading, arrivals), in: w)
                    note("written")
                    Journal.here?.read("history", nil, unread, since: start)
                }
            } catch {
                note("\(error)")
                Journal.problem(.history, error)
                return false
            }
            // From here on nothing is lost by stopping at once.
            signal(SIGTERM, SIG_DFL)
            // And whose files are whose, so that the list of the apps is there quickly when somebody opens it.
            _ = try? await OriginKeeper.shared.facts(in: w, file: OriginKeeper.file(in: w, id: BarControl.mainID), isWaitedFor: false)
            return true
        } ?? false
    }

    /// `Cubeam --diary`: no window, no Dock icon, never longer than a quarter of an hour. What is not read by then is read by the next one.
    static func keepAndQuit() -> Never {
        TreeWalker.forbidCloudDownloads()
        DispatchQueue.global(qos: .background).asyncAfter(deadline: .now() + limit) { exit(1) }
        // Asked to stop, by the menu bar or by a Mac that shuts down: what has been read is kept first.
        signal(SIGTERM, SIG_IGN)
        let word = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .global(qos: .utility))
        word.setEventHandler { isStopped.store(true, ordering: .relaxed) }
        word.resume()
        var workspace = Workspace.live
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] { workspace = .sandbox(URL(filePath: path)) }
        #endif
        Task.detached(priority: .background) { [workspace] in
            let isKept = await keepIfDue(in: workspace)
            // Whatever has been read is kept by now, so a Mac that shuts down need not wait for the rest.
            signal(SIGTERM, SIG_DFL)
            await Sharing.sendIfDue(in: workspace)
            JournalStart.tidy()
            exit(isKept ? 0 : 1)
        }
        withExtendedLifetime(word) { dispatchMain() }
    }
}
