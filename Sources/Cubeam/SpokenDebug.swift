#if DEBUG
import AppKit
import ApplicationServices

/// `CUBEAM_READ=1` writes down what VoiceOver would find in the windows of this copy, in its order, each time that has changed and come to rest.
@MainActor enum SpokenDebug {
    static func readIfAsked() {
        guard ProcessInfo.processInfo.environment["CUBEAM_READ"] != nil else { return }
        Task {
            var last = "", before = ""
            while true {
                try? await Task.sleep(for: .milliseconds(700))
                let now = read()
                if now == before, now != last { print("==== read\n" + now); fflush(stdout); last = now }
                before = now
            }
        }
    }

    static func read(_ windows: [NSWindow]? = nil) -> String {
        // SwiftUI makes its elements only once somebody has asked from outside, as VoiceOver does. The windows of a copy that stays behind are not told that way, so they are walked through from within.
        var out: CFTypeRef?
        AXUIElementCopyAttributeValue(AXUIElementCreateApplication(getpid()), "AXFocusedUIElement" as CFString, &out)
        var lines: [String] = []
        for w in windows ?? NSApp.windows.filter({ $0.isVisible && !NSStringFromClass(type(of: $0)).contains("StatusBar") }) { lines.append("Window “\(w.title)”"); tell(w, 0, &lines) }
        return lines.joined(separator: "\n")
    }

    private static func tell(_ e: NSObject, _ depth: Int, _ lines: inout [String]) {
        func ask(_ q: String) -> Any? { Spoken.ask(e, q) }
        let role = (ask("accessibilityRole") as? String ?? "?").replacingOccurrences(of: "AX", with: ""), sub = ask("accessibilitySubrole") as? String ?? ""
        var line = role + (sub.isEmpty ? "" : "/" + sub.replacingOccurrences(of: "AX", with: ""))
        for (name, sign) in [("Title", "title"), ("Label", "label"), ("Value", "value"), ("ValueDescription", "says"), ("PlaceholderValue", "hint"), ("Help", "help")] {
            if let v = ask("accessibility" + name) { let w = (v as? NSAttributedString)?.string ?? "\(v)"; if !w.isEmpty { line += " \(sign)=“\(w)”" } }
        }
        if ask("isAccessibilitySelected") as? Bool == true { line += " SELECTED" }
        if ask("isAccessibilityEnabled") as? Bool == false { line += " OFF" }
        if ask("isAccessibilityHidden") as? Bool == true { line += " HIDDEN" }
        if ask("isAccessibilityElement") as? Bool == false { line += " (none)" }
        let own = (ask("accessibilityCustomActions") as? [NSAccessibilityCustomAction] ?? []).map { "«\($0.name)»" }
        if !own.isEmpty { line += " " + own.joined(separator: " ") }
        let kids = (ask("accessibilityChildren") as? [Any] ?? []).compactMap { $0 as? NSObject }, isBare = line == "Group" || line == "Group (none)" || line == "Group OFF (none)" || line == "Window" || line.hasPrefix("ScrollBar")
        if !isBare { lines.append(String(repeating: "  ", count: depth) + line) }
        for k in kids.prefix(60) { tell(k, isBare ? depth : depth + 1, &lines) }
        if kids.count > 60 { lines.append(String(repeating: "  ", count: depth + 1) + "… \(kids.count - 60) more") }
    }
}
#endif
