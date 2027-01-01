import AppKit
import CubeamCore

/// Closing the window or quitting never breaks off a clean-up, an erasing or a freezing half-way.
/// Without the window the work simply goes on. Quitting asks, and the app goes only once nothing is under way.
@MainActor final class Leaving: NSObject, NSApplicationDelegate {
    var model: AppModel?

    /// Before the first window is drawn, so that it does not open in one look and change to the other.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.appearance = LookChoice.current.appearance
        NotificationCenter.default.addObserver(self, selector: #selector(sheetBegins), name: NSWindow.willBeginSheetNotification, object: nil)
    }

    /// macOS lets no app quit while a sheet is open, and the Mac itself would not shut down for a forgotten one. What must not be broken off asks for itself below.
    @objc private func sheetBegins(_ note: Notification) {
        let window = note.object as? NSWindow
        // The sheet is not attached yet.
        Task { for sheet in window?.sheets ?? [] { sheet.preventsApplicationTerminationWhenModal = false } }
    }

    /// With nothing under way the app goes with its window, as it always has. Otherwise it stays in the Dock, where a click brings the window and the result back.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        guard (model?.working ?? 0) == 0 else { return false }
        // Opened again in the meantime, it stays.
        return !Music.shared.waits { if !sender.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) { sender.terminate(nil) } }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model, model.working > 0 else { return .terminateNow }
        // Shutting down or logging out waits only so long, so the thing under way is finished and the rest is left where it is.
        if Self.isMacLeaving {
            model.whenFree = { sender.reply(toApplicationShouldTerminate: true) }
            model.stopWork()
            return .terminateLater
        }
        let answer = ask()
        // It may have ended while the question stood there.
        if answer != .alertThirdButtonReturn, model.working == 0 { return .terminateNow }
        switch answer {
        case .alertFirstButtonReturn: break
        case .alertSecondButtonReturn: model.stopWork()
        default: model.whenFree = nil; return .terminateCancel
        }
        model.whenFree = { sender.terminate(nil) }
        sender.hide(nil)
        return .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.settleAll()
        JournalStart.end()
    }

    /// Whoever brings the app back wants to see how it ends.
    func applicationDidUnhide(_ notification: Notification) { model?.whenFree = nil }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model?.whenFree = nil
        return true
    }

    private func ask() -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = tr("Jarayon davom etmoqda")
        alert.informativeText = tr("Tugatib çiqilsa, fon rejimida oxiriga yetkaziladi")
        alert.addButton(withTitle: tr("Tugatib çiqiş"))
        alert.addButton(withTitle: tr("Töxtatib çiqiş"))
        alert.addButton(withTitle: tr("Bekor qiliş")).keyEquivalent = "\u{1b}"
        return alert.runModal()
    }

    /// macOS says why only when the whole Mac or the account is being left.
    private static var isMacLeaving: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent, event.eventID == kAEQuitApplication else { return false }
        return event.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason)) != nil
    }
}
