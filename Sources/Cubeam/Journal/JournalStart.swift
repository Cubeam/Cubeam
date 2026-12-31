import CubeamCore
import Foundation

/// Which part of Cubeam this program is, and that all of it writes into one journal.
enum JournalStart {
    /// Before anything is done. A bare debug binary carries the identifier of the real app and would write into the journal of whoever works on this Mac.
    static func begin() {
        var isOwn = Bundle.main.bundleURL.pathExtension == "app"
        #if DEBUG
        isOwn = isOwn || ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] != nil
        #endif
        guard isOwn else { return }
        let words = Set(CommandLine.arguments)
        let part: Deed.Part = !words.isDisjoint(with: [Watch.argument, DiaryWork.argument, FinishedWords.argument]) ? .background
            : BarControl.isHelper || !words.isDisjoint(with: [QuickWords.argument, BackgroundWords.argument, LeftWords.argument, "--bar-login"]) ? .panel : .window
        Journal.here = Journal(in: FinishedWords.workspace(), id: BarControl.mainID, part: part, version: Updates.version)
    }

    /// Once at the start of the window and once a day without it. Reads whole files, so never on the main thread.
    static func tidy() {
        guard let journal = Journal.here else { return }
        journal.tidy()
        let w = FinishedWords.workspace(), app = Bundle.main.bundleURL
        journal.noteCrashes(in: w, id: BarControl.mainID, app: app)
        journal.noteBusy(in: w, id: BarControl.mainID, app: app)
    }

    /// The window or the panel has begun. A window that was closed and comes back is no new beginning.
    @MainActor static func open(isWindow: Bool) {
        guard !isOpen, let journal = Journal.here else { return }
        isOpen = true
        // The panel is there all day long, so it is looked at less often.
        HangWatch.begin(journal, every: isWindow ? 2 : 5)
        Task.detached(priority: .utility) {
            // First the crashes: whoever has crashed is not lost.
            if isWindow { tidy() }
            journal.opened(state())
        }
    }
    @MainActor static func end() { if isOpen { Journal.here?.closed() } }
    @MainActor private static var isOpen = false
    static func state() -> [String] { Journal.state(access: AppModel.access(), home: FinishedWords.workspace().home) }
}
