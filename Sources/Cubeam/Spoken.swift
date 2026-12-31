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
    /// `waits`: after what is being read now, not in its place.
    static func say(_ text: String?, waits: Bool = false) {
        guard isHeard, let text, text.contains(where: { !$0.isWhitespace }) else { return }
        #if DEBUG
        if isWritten { return FileHandle.standardError.write(Data("said: \(text)\n".utf8)) }
        #endif
        let from: Any = NSApp.keyWindow ?? NSApp.mainWindow ?? NSApp as Any
        NSAccessibility.post(element: from, notification: .announcementRequested, userInfo: [.announcement: text, .priority: (waits ? NSAccessibilityPriorityLevel.medium : .high).rawValue])
    }

    /// One sentence out of several, none of them said twice.
    static func joined(_ parts: [String?]) -> String {
        parts.compactMap(\.self).reduce(into: [String]()) { all, one in
            let one = one.trimmingCharacters(in: .whitespacesAndNewlines)
            if !one.isEmpty, all.last != one { all.append(one) }
        }.reduce("") { $0.isEmpty ? $1 : $0 + ([".", "?", "!", "…"].contains($0.last) ? " " : ", ") + $1 }
    }
    /// The words in large letters on the page, as they stand there.
    static func heading(in window: NSWindow?) -> String? {
        first(in: window) { ask($0, "accessibilityRole") as? String == "AXHeading" }.flatMap(name)
    }
    private static func name(_ e: NSObject) -> String? { ["accessibilityLabel", "accessibilityTitle", "accessibilityValue"].lazy.compactMap { ask(e, $0) as? String }.first { !$0.isEmpty } }
    private static func first(in window: NSWindow?, _ fits: (NSObject) -> Bool) -> NSObject? {
        var all = (window.map { [$0] } ?? NSApp.windows.filter(\.isVisible)).compactMap { $0.contentView as NSObject? }, next = 0
        while next < all.count, next < 5000 {
            if fits(all[next]) { return all[next] }
            all += (ask(all[next], "accessibilityChildren") as? [Any] ?? []).compactMap { $0 as? NSObject }
            next += 1
        }
        return nil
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
        guard let e = first(in: window, { ask($0, "accessibilityIdentifier") as? String == id }) else { return nil }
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
    /// The elements of SwiftUI answer the questions of `NSAccessibilityProtocol` without saying that they are one.
    static func ask(_ e: NSObject, _ question: String) -> Any? { e.responds(to: Selector((question))) ? e.value(forKey: question) : nil }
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
    /// A whole row that is ticked by a press. It keeps its words and its other actions, and says so where it is not ticked: macOS tells only of what is chosen.
    /// nil is partly. A row that cannot be ticked is no button.
    func tickRow(_ isOn: Bool?, enabled: Bool = true, press: @escaping @MainActor () -> Void) -> some View {
        accessibilityAddTraits(isOn == true ? .isSelected : [])
            .accessibilityValue(!enabled || isOn == true ? "" : Spoken.tick(isOn))
            // The action alone makes a button of it.
            .accessibilityAction { if enabled { press() } }
            .accessibilityAddTraits(enabled ? .isButton : .isStaticText)
            .accessibilityRemoveTraits(enabled ? [] : .isButton)
    }
    /// The ring around the button that Tab has reached. A page that takes the arrow keys as a whole has none around itself, and its buttons would have lost theirs with it.
    func showsFocus() -> some View { environment(\.isFocusEffectEnabled, true) }
}
