import AppKit
import CubeamCore
import SwiftUI

@main
enum Start {
    static func main() {
        // Before a single setting is written: this one is here to take them away.
        SelfRemoval.followIfAsked()
        MainActor.assumeIsolated { MoveIn.begin() }
        LanguageChoice.apply()
        JournalStart.begin()
        // With a mouse, macOS cuts a strip off every list for a wide scroller, and figures no longer stand under each other.
        // Whoever has asked for scrollers that always show keeps them: this only fills in what was never chosen.
        UserDefaults.standard.register(defaults: ["AppleShowScrollBars": "WhenScrolling"])
        // The daily look at the disk: no window, no Dock icon.
        if CommandLine.arguments.contains(Watch.argument) { Watch.lookOnceAndQuit() }
        // The menu bar asks the main app two small things in passing, and is itself this same program under another name.
        BarControl.answerIfAsked()
        #if DEBUG
        MainActor.assumeIsolated {
            StayBehind.begin()
            if CommandLine.arguments.contains(StayBehind.argument) { StayBehind.check() }
        }
        if let i = CommandLine.arguments.firstIndex(of: "--record") {
            let seconds = CommandLine.arguments.dropFirst(i + 1).first.flatMap { Int($0) } ?? 30
            Task.detached { await BarDebug.record(seconds); exit(0) }
            dispatchMain()
        }
        if CommandLine.arguments.contains("--vitals") {
            Task.detached { await BarDebug.print(); exit(0) }
            dispatchMain()
        }
        if let word = ProcessInfo.processInfo.environment["CUBEAM_WATCH"] { return Watch.trial(word) }
        #endif
        #if DEBUG
        if let play = LeftDebug.play { MainActor.assumeIsolated { LeftDebug.run(play) } }
        if let play = FinishedDebug.play { MainActor.assumeIsolated { FinishedDebug.run(play) } }
        if let folder = JournalDebug.folder { MainActor.assumeIsolated { JournalDebug.draw(into: folder) } }
        #endif
        if BarControl.isHelper { MainActor.assumeIsolated { BarApp.run() } }
        CubeamApp.main()
    }
}

struct CubeamApp: App {
    @State private var model = AppModel()
    @State private var watch = Watch()
    @NSApplicationDelegateAdaptor private var leaving: Leaving
    @Environment(\.openWindow) private var openWindow
    private var updates: Updates { model.updates }
    /// A new version is on its way, and no other page may cover that.
    private var isHeld: Bool { updates.isShown && updates.stage.isHolding }

    init() {
        TreeWalker.forbidCloudDownloads()
        MenuWords.shared.begin()
        #if DEBUG
        DebugTools.runIfAsked()
        #endif
        Intro.shared.ask(isFirst: UserDefaults.standard.bool(forKey: LanguageChoice.due))
    }

    var body: some Scene {
        Window("Cubeam", id: "main") {
            RootView()
                .environment(model)
                .environment(updates)
                .environment(watch)
                .environment(\.locale, model.language.locale)
                .frame(minWidth: 980, minHeight: 660)
                .task {
                    leaving.model = model
                    // From the install window it is not in its own place yet, and the first start is still to come.
                    if model.isNew, InstallNote.due() == nil { UserDefaults.standard.removeObject(forKey: LanguageChoice.due) }
                    updates.start(isNew: model.isNew)
                    watch.open = { $0 == .filling ? model.showHistory() : model.showWorktrees() }
                    BarControl.show()
                    JournalStart.open(isWindow: true)
                    // A worktree that a lost battery has left half-way goes back to its place.
                    await Task.detached(priority: .utility) { FinishedWords.desk()?.tidy() }.value
                    // Once a day, also while the window stays open for days, and not in the first minutes, when somebody is waiting for the lists.
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(180))
                        if model.working == 0 { await Sharing.sendIfDue(in: model.workspace) }
                    }
                }
                .onOpenURL { Intro.shared.callAway(); model.follow($0) }
                #if DEBUG
                .task {
                    if let stage = ProcessInfo.processInfo.environment["CUBEAM_UPDATE"] { updates.pretend(stage) }
                    await DebugTools.drive(model)
                    await DebugTools.driveFeedback(model)
                    if let word = ProcessInfo.processInfo.environment["CUBEAM_SPEAK"].flatMap(Language.init) { model.speak(word) }
                }
                #endif
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 740)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(before: .windowSize) {
                Button(model.say("Oynani yopiş")) { NSApp.keyWindow?.performClose(nil) }.keyboardShortcut("w")
            }
            CommandGroup(after: .pasteboard) {
                Divider()
                Button(model.say("Qidiruv")) {
                    withAnimation(.spring(duration: 0.4, bounce: 0.12)) { model.current = .search }
                    model.search.focus += 1
                }
                .keyboardShortcut("f").disabled(isHeld)
                Button(model.say("Yordamçi")) {
                    withAnimation(.spring(duration: 0.4, bounce: 0.12)) { model.current = .assistant }
                    model.assistant.focus += 1
                }
                .keyboardShortcut("k").disabled(isHeld)
            }
            // macOS would put a help book here that the app does not have.
            CommandGroup(replacing: .help) {
                Button(model.say("Cubeam bilan tanişiş")) {
                    openWindow(id: "main")
                    Intro.shared.play(model)
                }
                .disabled(!Intro.shared.canPlay || model.working > 0 || updates.isShown || model.feedback.isShown)
                if FeedbackModel.address != nil {
                    Button(model.say("Fikr bildiriş…")) { model.showFeedback() }.disabled(updates.isShown || model.feedback.isShown)
                }
            }
            CommandGroup(replacing: .appSettings) {
                SettingsLink { Text(model.say("Sozlamalar…")) }.keyboardShortcut(",")
            }
            // Search and the assistant have keys of their own, ⌘F and ⌘K. The rest go by number, in the order of the sidebar.
            CommandMenu(model.say("Bölimlar")) {
                ForEach(Array(model.rows.filter { ![.search, .assistant].contains($0) }.enumerated()), id: \.element) { i, row in
                    let _ = model.language // the titles follow it
                    Button(row.rowTitle) { withAnimation(.spring(duration: 0.4, bounce: 0.12)) { model.open(row: row) } }
                        .keyboardShortcut(KeyEquivalent(Character("\(i + 1)"))).disabled(isHeld)
                }
            }
            CommandGroup(before: .toolbar) {
                Button((model.cleaning?.title ?? model.say("Tozalaş")) + "…") { model.cleaning?.run() }.keyboardShortcut(.return, modifiers: .command).disabled(model.cleaning == nil)
                Button(model.say("Qayta tekşiriş")) { model.rescan() }.keyboardShortcut("r").disabled(!model.canRescan)
                Toggle(model.say("Dasturçilar uçun bölimlar"), isOn: Binding(get: { model.showsDeveloper }, set: { on in withAnimation(.spring(duration: 0.4, bounce: 0.12)) { model.showDeveloper(on) } }))
                Toggle(model.say("Tozalaş musiqasi"), isOn: Binding(get: { Music.shared.isOn }, set: { Music.shared.isOn = $0 }))
            }
            CommandGroup(after: .appInfo) {
                Button(model.say("Yangi versiyani tekşiriş…")) {
                    // The answer is a page of the main window, which may be closed while the settings are open.
                    openWindow(id: "main")
                    updates.check()
                }
                .disabled(!updates.canCheck || model.working > 0 || isHeld)
            }
        }
        Settings {
            SettingsView().environment(model).environment(updates).environment(watch)
        }
        // This scene brings a "Settings…" of its own, in macOS's language, next to the one above.
        .commandsRemoved()
    }
}
