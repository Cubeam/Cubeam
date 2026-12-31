import AppKit
import CubeamCore
import SwiftUI

/// The small app that lives in the menu bar: one icon, one panel under it.
@MainActor
final class BarApp: NSObject, NSApplicationDelegate {
    private static var keep: BarApp?
    let model = BarModel()
    private var item: NSStatusItem?
    private(set) var panel: BarPanel?
    private var clicks: Any?
    /// Finished worktrees and space that runs short; see `FinishedGuard`.
    let finished = FinishedGuard()
    /// Apps in the Trash and what they left. In the same small window, one question after the other.
    private(set) lazy var left = LeftGuard(finished)
    private var small: FinishedPanel?
    private var charge: ChargePanel?

    static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let me = BarApp()
        keep = me
        app.delegate = me
        app.run()
        exit(0)
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        TreeWalker.forbidCloudDownloads()
        #if DEBUG
        if BarDebug.isPosing { BarDebug.pose(self); return }
        #endif
        // Two icons side by side would help nobody.
        if CommandLine.arguments.contains(BarControl.takesOver) {
            Task {
                for _ in 0..<60 where isAnotherRunning { try? await Task.sleep(for: .milliseconds(100)) }
                start()
                try? await Task.sleep(for: .milliseconds(250))
                open()
                model.go(.settings)
            }
        } else { start() }
    }

    func applicationWillTerminate(_ note: Notification) {
        model.leave()
        JournalStart.end()
    }

    private var isAnotherRunning: Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        return NSRunningApplication.runningApplications(withBundleIdentifier: id).contains { $0.processIdentifier != getpid() && !$0.isTerminated }
    }

    private func start() {
        guard !isAnotherRunning, model.store.wanted else { exit(0) }
        JournalStart.open(isWindow: false)
        model.store.version = BarControl.stamp
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "Cubeam"
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        self.item = item
        model.changed = { [weak self] in self?.draw() }
        finished.changed = { [weak self] in self?.draw() }
        finished.show = { [weak self] in self?.showSmall() }
        finished.hide = { [weak self] in self?.hideSmall() }
        finished.isPointed = { [weak self] in self?.small.map { $0.frame.contains(NSEvent.mouseLocation) } ?? false }
        finished.isCovered = { [weak self] in self?.panel != nil }
        model.looked = { [weak self] in self?.finished.tick(free: $0) }
        model.runsOut = { [weak self] in self?.showCharge($0) ?? false }
        BarControl.hasFailed = { [weak self] why in self?.model.say(tr("Cubeam oçilmadi"), why, .trouble) }
        draw()
        model.rest()
        left.reload()
        DistributedNotificationCenter.default().addObserver(forName: BarControl.changed, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.readSettings(); self?.panel?.wear(); self?.small?.wear(); self?.finished.reload(); self?.left.reload(); self?.draw() }
        }
        #if DEBUG
        BarDebug.tryOut(self, item)
        #endif
    }

    private func draw() {
        // Cubeam was thrown away while this went on running.
        if !FileManager.default.fileExists(atPath: Bundle.main.bundlePath) { NSApp.terminate(nil) }
        guard let button = item?.button else { return }
        button.image = BarGlyph.image(isApart: model.hasTrouble || finished.isApart)
        button.imagePosition = .imageLeading
        let load = model.vitals.flatMap { panel == nil ? nil : $0.load.total } ?? model.glance.load
        let text: String? = switch model.beside {
        case .space: model.disk.map { Format.size($0.free) }
        case .load: BarText.percent(load)
        case .heat: ((panel == nil ? nil : model.vitals?.sensors.chip) ?? model.glance.chip).map(BarText.degrees)
        case .none: nil
        }
        // The size of the clock beside it.
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        button.attributedTitle = NSAttributedString(string: text.map { " " + $0 } ?? "", attributes: [.font: font, .baselineOffset: 0.5])
        button.setAccessibilityLabel(["Cubeam", text].compactMap(\.self).joined(separator: ", "))
    }

    // MARK: The panel

    /// A question that waits comes before the panel, and the next click opens the panel as always.
    @objc private func toggle() {
        if panel != nil { close() } else if finished.isWaiting { finished.bringBack() } else { finished.putAside(); open() }
    }

    /// Under the icon and wholly on the screen, below the menu bar and the notch.
    private func place(_ size: CGSize) -> (corner: NSPoint, scale: CGFloat)? {
        guard let button = item?.button, let bar = button.window, let screen = bar.screen ?? NSScreen.main else { return nil }
        return BarRoom(screen: screen.frame, free: screen.visibleFrame, notch: screen.safeAreaInsets.top).place(size, under: bar.convertToScreen(button.convert(button.bounds, to: nil)))
    }

    private func showSmall() {
        guard small == nil, let at = place(CGSize(width: FinishedPanel.width, height: 1))?.corner else { return }
        hideCharge()
        let small = FinishedPanel(finished, left)
        self.small = small
        small.appear(under: at)
    }
    /// The screen is dark or locked, and nobody would see it.
    private static var isAway: Bool {
        CGDisplayIsAsleep(CGMainDisplayID()) != 0 || (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool == true
    }
    /// Not over anything of ours that is open already: the panel says the same by itself.
    private func showCharge(_ g: Gadget) -> Bool {
        guard panel == nil, small == nil, charge == nil, !Self.isAway, let at = place(ChargePanel.size)?.corner else { return false }
        let card = ChargePanel(g) { [weak self] in self?.hideCharge(); self?.open(); self?.model.go(.battery) }
        charge = card
        card.appear(under: at)
        Task { [weak self, weak card] in
            try? await Task.sleep(for: .seconds(ChargePanel.life))
            // Whoever points at it is still reading.
            while let card, card.frame.contains(NSEvent.mouseLocation), self?.charge === card { try? await Task.sleep(for: .seconds(1)) }
            if let card, self?.charge === card { self?.hideCharge() }
        }
        return true
    }
    private func hideCharge() { charge?.vanish(); charge = nil }
    private func hideSmall() {
        small?.vanish()
        small = nil
    }

    private func open() {
        guard let button = item?.button, let (at, scale) = place(PanelSize.main) else { return }
        hideCharge()
        // The page of a block opens to the left, where the icons of the menu bar leave room, or to the right when there is none.
        let beside = (PanelSize.window.width - PanelSize.main.width) * scale, isLeft = at.x - beside >= (button.window?.screen ?? NSScreen.main)?.visibleFrame.minX ?? 0
        let panel = BarPanel(model: model, isSideLeft: isLeft, scale: scale)
        panel.onClose = { [weak self] in self?.close() }
        panel.setFrameOrigin(NSPoint(x: isLeft ? at.x - beside : at.x, y: at.y - panel.frame.height))
        self.panel = panel
        model.open()
        button.highlight(true)
        panel.appear()
        clicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in MainActor.assumeIsolated { self?.close() } }
    }

    private func close() {
        guard let panel else { return }
        self.panel = nil
        if let clicks { NSEvent.removeMonitor(clicks) }
        clicks = nil
        item?.button?.highlight(false)
        model.close()
        panel.vanish()
        draw()
        finished.comeForward()
    }
}

/// Floats under the menu bar, takes keys without bringing an app forward, and goes away when something else is clicked.
final class BarPanel: NSPanel {
    var onClose: (() -> Void)?
    private let model: BarModel

    /// `scale` is less than 1 only on a screen that is lower than the panel.
    init(model: BarModel, isSideLeft: Bool = true, scale: CGFloat = 1) {
        self.model = model
        let size = CGSize(width: PanelSize.window.width * scale, height: PanelSize.window.height * scale)
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .popUpMenu
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        wear()
        let view = BarView(rootView: AnyView(PanelRoot(isSideLeft: isSideLeft).environment(model).scaleEffect(scale, anchor: .topLeading).frame(width: size.width, height: size.height, alignment: .topLeading)))
        view.sizingOptions = []
        contentView = view
        model.reshaped = { [weak self] in self?.castShadow() }
    }
    /// macOS draws the shadow after the shape of what is there, and has to be told that it has changed. A row that goes takes half a second for it.
    private func castShadow() {
        for wait in [0, 60, 140, 200, 260, 330, 430, 560] {
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(wait))
                self?.invalidateShadow()
            }
        }
    }
    override var canBecomeKey: Bool { true }

    /// Only the panel: the icon in the menu bar has to stand out against the menu bar, which has a look of its own.
    func wear() { appearance = LookChoice.current.appearance }
    #if DEBUG
    /// Where the recording's own pointer is; SwiftUI asks for the real one between events.
    var pretended: NSPoint?
    override var mouseLocationOutsideOfEventStream: NSPoint { pretended ?? super.mouseLocationOutsideOfEventStream }
    #endif

    func appear() {
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, end = frame.origin
        alphaValue = 0
        if !calm { setFrameOrigin(NSPoint(x: end.x, y: end.y + BarRoom.gap)) }
        makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.18
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
            animator().setFrameOrigin(end)
        }
    }

    func vanish() {
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.12
            animator().alphaValue = 0
        } completionHandler: { MainActor.assumeIsolated { self.orderOut(nil); self.contentView = nil } }
    }

    /// The arrow keys walk over everything that can be pressed, Return and the space bar press it.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.modifierFlags.isDisjoint(with: [.command, .control, .option]), let key = Self.keys[event.keyCode] {
            model.key(key)
            return
        }
        if event.type == .mouseMoved || event.type == .leftMouseDown, model.cursor != nil, model.question == nil { model.cursor = nil }
        super.sendEvent(event)
    }
    private static let keys: [UInt16: BarModel.Key] = [126: .up, 125: .down, 123: .left, 124: .right, 36: .enter, 76: .enter, 49: .enter]

    override func resignKey() {
        super.resignKey()
        onClose?()
    }

    /// Escape goes back one step, and closes from the first page.
    override func cancelOperation(_ sender: Any?) {
        if !model.back() { onClose?() }
    }
}

/// The first click already counts, also while the panel is still taking the keys over.
final class BarView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
