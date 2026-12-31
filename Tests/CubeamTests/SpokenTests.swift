#if DEBUG
import AppKit
import SwiftUI
import Testing
@testable import Cubeam
@testable import CubeamCore

/// What VoiceOver finds in views that are never put on a screen.
@MainActor @Suite(.serialized) struct SpokenTests {
    /// SwiftUI makes its elements only for somebody who listens. This is what VoiceOver sets in every app.
    init() { NSApplication.shared.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface")) }

    private func window(_ view: some View) async throws -> NSWindow {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 400), styleMask: [.borderless], backing: .buffered, defer: true)
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: view)
        return try await ready(w)
    }
    private func ready(_ w: NSWindow) async throws -> NSWindow {
        w.contentView?.layoutSubtreeIfNeeded()
        _ = SpokenDebug.read([w])
        try await Task.sleep(for: .milliseconds(150))
        return w
    }

    @Test func aRowSaysWhetherItIsTicked() async throws {
        let w = try await window(VStack {
            Text("bir").oneRow("on").tickRow(true) {}
            Text("ikki").oneRow("off").tickRow(false) {}
            Text("uç").oneRow("some").tickRow(nil) {}
            Text("tört").oneRow("never").tickRow(false, enabled: false) {}
        })
        #expect(Spoken.words(of: "on", in: w) == "bir, " + tr("Tanlangan"))
        #expect(Spoken.words(of: "off", in: w) == "ikki, " + tr("Tanlanmagan"))
        #expect(Spoken.words(of: "some", in: w) == "uç, " + tr("Qisman tanlangan"))
        // What cannot be ticked does not pretend to be a button.
        #expect(Spoken.words(of: "never", in: w)?.contains(tr("Tanlanmagan")) == false)
        let all = SpokenDebug.read([w])
        #expect(all.components(separatedBy: "Button").count == 4, "\(all)")
    }

    @Test func thePageIsKnownByItsLargeWords() async throws {
        let w = try await window(VStack { Text("yon söz"); Text("12 GB topildi").accessibilityAddTraits(.isHeader) })
        #expect(Spoken.heading(in: w) == "12 GB topildi")
        #expect(Spoken.heading(in: try await window(Text("yon söz"))) == nil)
    }

    /// An outer `accessibilityHidden(false)` shows again what is hidden inside it. With `isEnabled` it does not.
    @Test func whatIsHiddenStaysHidden() async throws {
        let w = try await window(VStack { Text("yaşirin").accessibilityHidden(true); Text("oçiq") }.accessibilityHidden(true, isEnabled: false))
        let all = SpokenDebug.read([w])
        #expect(all.contains("oçiq") && !all.contains("yaşirin"))
    }

    @Test func sentencesAreJoinedWithoutSayingATwice() {
        #expect(Spoken.joined(["Disk", nil, " ", "Disk", "78 GB böş"]) == "Disk, 78 GB böş")
        #expect(Spoken.joined(["Rahmat.", "Yopiş"]) == "Rahmat. Yopiş")
        #expect(Spoken.joined([]).isEmpty)
    }

    @Test func aWaitHasARoleAndAShare() async throws {
        let all = SpokenDebug.read([try await window(ProgressLine(done: 0.5))])
        #expect(all.contains("ProgressIndicator"), "\(all)")
    }

    /// Every page of the panel in the menu bar: all that can be pressed has a name, and nothing is a picture with the name of its file.
    @Test func thePanelNamesAllItsButtons() async throws {
        let model = BarModel(), panel = BarPanel(model: model)
        model.pretend("namuna")
        for page in [nil] + BarModel.Page.allCases.map(Optional.some) {
            model.go(page)
            _ = try await ready(panel)
            let all = SpokenDebug.read([panel])
            if let out = ProcessInfo.processInfo.environment["CUBEAM_READ_OUT"] { try all.write(toFile: "\(out)/panel-\(page?.rawValue ?? "home").txt", atomically: true, encoding: .utf8) }
            #expect(all.contains("Button"), "\(page?.rawValue ?? "home") was read")
            let mute = all.split(separator: "\n").filter { $0.contains("Button") && !$0.contains("label=") && !$0.contains("title=") }
            #expect(mute.isEmpty, "\(page?.rawValue ?? "home"): \(mute)")
            let odd = all.split(separator: "\n").filter { $0.contains("Unknown") && !$0.contains("says=") }
            // The cards, then all of the page beside them: not line by line from both.
            if page != nil, let foot = all.range(of: tr("\(BarText.title(.projects)), tafsilot")), let group = all.range(of: "label=“\(BarText.title(page!))”\n") { #expect(foot.lowerBound < group.lowerBound, "\(page!.rawValue)") }
            #expect(odd.isEmpty, "\(page?.rawValue ?? "home"): \(odd)")
        }
    }
}
#endif
