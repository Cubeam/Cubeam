import AppKit
import CubeamCore
import SwiftUI

/// What VoiceOver is told beside the names of things. None of it is to be seen.
@MainActor
enum Spoken {
    static var isHeard: Bool {
        #if DEBUG
        if isWritten { return true }
        #endif
        return NSWorkspace.shared.isVoiceOverEnabled
    }
    #if DEBUG
    /// `CUBEAM_SPOKEN=1` writes the sentences down instead, so that they can be checked without a sound.
    private static let isWritten = ProcessInfo.processInfo.environment["CUBEAM_SPOKEN"] != nil
    #endif

    /// One sentence, at once: whoever walks on with the arrow keys does not hear the rows left behind to their end.
    static func say(_ text: String?) {
        guard isHeard, let text, text.contains(where: { !$0.isWhitespace }) else { return }
        #if DEBUG
        if isWritten { return FileHandle.standardError.write(Data("said: \(text)\n".utf8)) }
        #endif
        let from: Any = NSApp.keyWindow ?? NSApp.mainWindow ?? NSApp as Any
        NSAccessibility.post(element: from, notification: .announcementRequested, userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    /// Says where a mark that is only drawn has come to, once whatever it moves has come to rest there.
    static func tell(_ id: String?, after wait: Duration, in window: @escaping @MainActor () -> NSWindow? = { NSApp.keyWindow }, while isStill: @escaping @MainActor () -> Bool) {
        guard isHeard, let id else { return }
        Task {
            try? await Task.sleep(for: wait)
            if isStill() { say(words(of: id, in: window())) }
        }
    }
    /// The same words VoiceOver has for the element with this identifier: its name, its value and whether it is chosen. So nobody writes them twice.
    /// SwiftUI has its elements ready only once somebody like VoiceOver has asked for them.
    static func words(of id: String, in window: NSWindow?) -> String? {
        var all = (window.map { [$0] } ?? NSApp.windows.filter(\.isVisible)).compactMap { $0.contentView as NSObject? }, next = 0
        while next < all.count, next < 5000 {
            let e = all[next]
            next += 1
            guard ask(e, "accessibilityIdentifier") as? String == id else {
                all += (ask(e, "accessibilityChildren") as? [Any] ?? []).compactMap { $0 as? NSObject }
                continue
            }
            let name = ["accessibilityLabel", "accessibilityTitle"].lazy.compactMap { ask(e, $0) as? String }.first { !$0.isEmpty }
            let value = switch ask(e, "accessibilityValue") {
            // A tick box has a number there: off, on, partly. A switch is one of a kind of its own.
            case let n as NSNumber where ask(e, "accessibilityRole") as? String == NSAccessibility.Role.checkBox.rawValue:
                (ask(e, "accessibilitySubrole") as? String ?? "").isEmpty ? tick(n.intValue > 1 ? nil : n.intValue == 1) : n.boolValue ? tr("Yoqilgan") : tr("Öçiq")
            case let v?: "\(v)"
            case nil: ask(e, "accessibilityValueDescription") as? String ?? ""
            }
            return [name ?? "", value, ask(e, "isAccessibilitySelected") as? Bool == true ? tr("Tanlangan") : ""].filter { !$0.isEmpty }.joined(separator: ", ")
        }
        return nil
    }
    /// The elements of SwiftUI answer the questions of `NSAccessibilityProtocol` without saying that they are one.
    private static func ask(_ e: NSObject, _ question: String) -> Any? { e.responds(to: Selector((question))) ? e.value(forKey: question) : nil }
    /// nil is partly.
    static func tick(_ isOn: Bool?) -> String { isOn.map { $0 ? tr("Tanlangan") : tr("Tanlanmagan") } ?? tr("Qisman tanlangan") }
}

extension View {
    /// A tick or a switch of our own drawing is for VoiceOver one of macOS: its name, and on, off or, where `isOn` is nil, partly.
    func tickBox(_ name: String, isOn: Bool?, isSwitch: Bool = false, press: @escaping @MainActor () -> Void) -> some View {
        accessibilityRepresentation {
            // Partly is told by two sources that differ. A press sets both, and only the first one listens.
            let all = isOn == nil ? [false, true] : [isOn == true]
            let box = Toggle(name, sources: all.indices.map { i in Binding(get: { all[i] }, set: { _ in if i == 0 { press() } }) }, isOn: \.self)
            // Its own words beside it would be a stop of their own.
            if isSwitch { box.toggleStyle(.switch).labelsHidden() } else { box.toggleStyle(.checkbox) }
        }
    }
    /// The ring around the button that Tab has reached. A page that takes the arrow keys as a whole has none around itself, and its buttons would have lost theirs with it.
    func showsFocus() -> some View { environment(\.isFocusEffectEnabled, true) }
}
