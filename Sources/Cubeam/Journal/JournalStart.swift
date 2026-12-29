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
            : BarControl.isHelper || !words.isDisjoint(with: [QuickWords.argument, BackgroundWords.argument, "--bar-login"]) ? .panel : .window
        Journal.here = Journal(in: FinishedWords.workspace(), id: BarControl.mainID, part: part, version: Updates.version)
    }

    /// Once at the start of the window and once a day without it. Reads whole files, so never on the main thread.
    static func tidy() {
        guard let journal = Journal.here else { return }
        journal.tidy()
        journal.noteCrashes(in: FinishedWords.workspace(), id: BarControl.mainID)
    }
}
