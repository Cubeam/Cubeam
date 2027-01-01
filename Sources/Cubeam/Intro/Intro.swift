import AppKit
import CubeamCore
import Metal
import Observation
import QuartzCore
import SwiftUI

/// The intro: light on the glass of the whole screen, out of which the cube is made, and then its window. Seen once, at the first start, and whenever somebody asks for it.
/// It lies in a window of its own over all others. The window of the app is there from the beginning, unseen, and takes its place when both look the same.
/// Any key and any click ends it at once. So do another app, sleep and a change of the screens, and should the drawing hang, a thread of its own takes it away.
@MainActor @Observable final class Intro {
    static let shared = Intro()
    /// It was on the screen of this Mac.
    private static let seen = "intro.seen"

    private enum Stage { case idle, making, playing, leaving }
    private var stage = Stage.idle
    /// From the first moment until the last word of the home page is there.
    var isPlaying: Bool { stage != .idle }
    /// How much of the home page has come: the names, the title, the button and the corners.
    private(set) var words = Intro.all
    private static let all = 3
    private(set) var wasSeen = UserDefaults.standard.bool(forKey: seen)
    /// In a space of its own the app has no other windows beside it, and the desktop is not there.
    private var isFull = false
    private var isStill = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    var canPlay: Bool { stage == .idle && !isFull && !isStill }

    /// The window of the app. Unseen as soon as it exists when the intro is to come first, so that it does not flash up before.
    @ObservationIgnored private weak var main: NSWindow?
    @ObservationIgnored private var call = IntroCall()
    @ObservationIgnored private var hasBegun = false
    @ObservationIgnored private var kit: IntroKit?
    @ObservationIgnored private var show: IntroShow?
    @ObservationIgnored private var making: Task<Void, Never>?
    @ObservationIgnored private var watchers: [(NotificationCenter, any NSObjectProtocol)] = []

    private init() {
        func watch(_ c: NotificationCenter, _ name: Notification.Name, _ act: @escaping @MainActor (Intro, NSWindow?) -> Void) {
            watchers.append((c, c.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let window = note.object as? NSWindow
                MainActor.assumeIsolated { if let self { act(self, window) } }
            }))
        }
        let space = NSWorkspace.shared.notificationCenter, own = NotificationCenter.default
        watch(space, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification) { me, _ in me.isStill = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        watch(own, NSWindow.didEnterFullScreenNotification) { me, w in if w === me.main { me.isFull = true } }
        watch(own, NSWindow.didExitFullScreenNotification) { me, w in if w === me.main { me.isFull = false } }
        // All that takes the screen, or the person, away from it.
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification, NSWorkspace.activeSpaceDidChangeNotification] { watch(space, name) { me, _ in me.leave("the screen was left") } }
        watch(own, NSApplication.didChangeScreenParametersNotification) { me, _ in me.end("the screens have changed") }
        watch(own, NSApplication.didResignActiveNotification) { me, _ in me.leave("another app") }
        watch(own, NSWindow.willCloseNotification) { me, w in if w === me.main { me.leave("the window was closed") } }
    }

    // MARK: When

    /// Before the first window is there.
    func ask(isFirst: Bool) {
        call.isFirst = isFirst
        #if DEBUG
        if IntroDebug.word != nil { call.isFirst = true }
        #endif
        guard call.isFirst else { return }
        call.isInstalling = InstallNote.due() != nil
        call.isStill = isStill
        call.isSpoken = NSWorkspace.shared.isVoiceOverEnabled
        #if DEBUG
        // A test copy stays behind, where nobody sees it.
        if StayBehind.isOn, IntroDebug.word == nil { call.isFirst = false }
        #endif
    }
    /// Another page was asked for, and that comes first.
    func callAway() {
        call.isCalledAway = true
        end("another page")
    }
    fileprivate func willOpen(_ window: NSWindow) {
        main = window
        if !hasBegun, call.answer == .play { window.alphaValue = 0 }
    }
    fileprivate func hasOpened() {
        guard !hasBegun else { return }
        hasBegun = true
        if call.answer == .play { make(isAsked: false) } else { main?.alphaValue = 1 }
    }
    /// From the menu, or from the line that tells of a new version.
    func play(_ app: AppModel) {
        guard canPlay, main != nil else { return }
        app.current = .home
        make(isAsked: true)
    }

    // MARK: Making it

    /// What is made aside before the first picture.
    private struct Made: @unchecked Sendable { let kit: IntroKit, renderer: IntroRenderer, sound: IntroSound?, scale: Double, share: Double }

    private func make(isAsked: Bool) {
        guard let cube = CubeCanvas.kit else { return open() }
        stage = .making
        // Seen again while the close of the last one still rings.
        Music.shared.endTail()
        let known = kit, level = Music.shared.isOn && isHeard ? Music.shared.level : 0
        making = Task {
            // The window finds its place first.
            await Task.yield()
            guard let main, let screen = main.screen ?? NSScreen.main else { return open() }
            let over = place(main, screen), isDark = main.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let place = IntroFilm.Place(screen: over, window: main.frame, corner: Self.corner)
            // Not more points than this, or a large screen would cost more than it shows.
            let scale = min(screen.backingScaleFactor, (4.4e6 / (over.width * over.height)).squareRoot())
            let work = Task.detached(priority: .userInitiated) { Self.prepare(cube, known, place, over.size, scale, isDark: isDark, isAsked: isAsked, level: level) }
            // macOS keeps what it has translated, so only the very first time takes long. Somebody who waits sees the home page instead.
            let late = Task {
                try? await Task.sleep(for: .seconds(1.5))
                if !Task.isCancelled, stage == .making { end("it took too long") }
            }
            let made = await work.value
            late.cancel()
            kit = made?.kit ?? kit
            guard stage == .making else { made?.sound?.end(); return }
            guard let made, isHere, main.frame.size == place.window else { made?.sound?.end(); return end("not now") }
            begin(made, over, main)
        }
    }
    private nonisolated static func prepare(_ cube: CubeKit, _ known: IntroKit?, _ place: IntroFilm.Place, _ size: CGSize, _ scale: Double, isDark: Bool, isAsked: Bool, level: Double) -> Made? {
        guard let kit = known ?? IntroKit(cube) else { return nil }
        var share = 1.0
        while true {
            guard let paper = IntroPaper(kit, Int(size.width * scale * share), Int(size.height * scale * share)), let ms = time(kit, paper, place) else { return nil }
            let renderer = IntroRenderer(kit, paper, place, isDark: isDark)
            switch IntroPace.answer(ms: ms, at: share) {
            case .smaller(let next): share = next; continue
            // Whoever asks for it gets it all the same.
            case .no where !isAsked: return nil
            case .no, .play: break
            }
            #if DEBUG
            IntroDebug.say(String(format: "the heaviest picture: %.1f ms at %d x %d", ms, paper.w, paper.h))
            #endif
            return Made(kit: kit, renderer: renderer, sound: IntroSound(level: level), scale: scale, share: share)
        }
    }
    /// How long the chip works on the heaviest picture, in milliseconds. The first one wakes it up and does not count.
    private nonisolated static func time(_ kit: IntroKit, _ paper: IntroPaper, _ place: IntroFilm.Place) -> Double? {
        guard let to = kit.texture(CubeKit.screen, paper.w, paper.h) else { return nil }
        let r = IntroRenderer(kit, paper, place, isDark: true), o = IntroOpening(aspect: place.aspect, corner: 0.01, at: .zero, windows: [])
        r.meet(o, kit.grains(o))
        var least = Double.infinity
        for i in 0..<3 {
            guard let b = kit.queue.makeCommandBuffer() else { return nil }
            r.draw(IntroFilm.heaviest, to: to, with: b)
            b.commit()
            b.waitUntilCompleted()
            if b.error != nil { return nil }
            if i > 0 { least = min(least, (b.gpuEndTime - b.gpuStartTime) * 1000) }
        }
        #if DEBUG
        return least * IntroDebug.slow
        #else
        return least
        #endif
    }

    /// As macOS rounds the corners of a window.
    private static var corner: Double { if #available(macOS 26, *) { 16 } else { 10 } }
    /// What it covers: the screen the window is on.
    private func place(_ main: NSWindow, _ screen: NSScreen) -> CGRect {
        #if DEBUG
        if StayBehind.isOn { return IntroDebug.place(main.frame) }
        #endif
        return screen.frame
    }
    private var isHere: Bool {
        #if DEBUG
        if StayBehind.isOn { return true }
        #endif
        return NSApp.isActive
    }
    private var isHeard: Bool {
        #if DEBUG
        if StayBehind.isOn { return MusicPlayer.isMute }
        #endif
        return !NSWorkspace.shared.isVoiceOverEnabled
    }

    // MARK: Playing it

    private func begin(_ made: Made, _ over: CGRect, _ main: NSWindow) {
        // Asked for while the page still changes, the cube has to be at home by then. It is never drawn twice at a time.
        CubeSurface.isHeld = true
        DawnCall.shared.canvas?.sleep()
        words = 0
        guard let show = IntroShow(made.renderer, over, sound: made.sound, scale: made.scale, share: made.share, canvas: DawnCall.shared.canvas) else { return end("no picture") }
        self.show = show
        stage = .playing
        show.shown = { [weak self] in
            self?.main?.alphaValue = 0
            self?.wasSeen = true
            UserDefaults.standard.set(true, forKey: Self.seen)
        }
        show.ended = { [weak self] why in if let self { why == nil ? handOver() : end(why!) } }
        show.begin()
    }
    /// The last picture of it and the first one of the window are the same: the home page without its words.
    private func handOver() {
        guard let show, let main, stage == .playing else { return }
        stage = .leaving
        CubeSurface.isHeld = false
        DawnCall.shared.canvas?.draw()
        main.alphaValue = 1
        main.makeKeyAndOrderFront(nil)
        #if DEBUG
        if IntroDebug.word == "hold" { return IntroDebug.say("windows \(show.number) \(main.windowNumber)") }
        #endif
        show.leave(0.25)
        self.show = nil
        // The page is ready from now on, and the close of the tune rings on over it.
        if let sound = show.sound { Music.shared.ringOut(sound) }
        #if DEBUG
        IntroDebug.follow(show.sound, main) { [weak self] in self?.make(isAsked: true) }
        #endif
        DawnCall.shared.canvas?.wake()
        Task {
            try? await Task.sleep(for: .seconds(0.12))
            while stage == .leaving, words < Self.all {
                words += 1
                try? await Task.sleep(for: .seconds(0.16))
            }
            if stage == .leaving { stage = .idle }
        }
    }
    /// Nobody is there any more: neither for the pictures nor for what still rings after them.
    private func leave(_ why: String) {
        Music.shared.endTail()
        end(why)
    }
    /// At once, and the home page stands there whole.
    private func end(_ why: String) {
        guard stage != .idle else { return }
        #if DEBUG
        IntroDebug.say("ended: \(why)\(show.map { ", " + $0.facts } ?? "")")
        #endif
        making?.cancel()
        making = nil
        let show = show
        self.show = nil
        open()
        show?.sound?.end()
        show?.leave(0.1)
    }
    private func open() {
        stage = .idle
        words = Self.all
        CubeSurface.isHeld = false
        DawnCall.shared.canvas?.draw()
        main?.alphaValue = 1
        DawnCall.shared.canvas?.wake()
        if NSApp.isActive { main?.makeKeyAndOrderFront(nil) }
    }
}

/// Knows the window of the app before it is seen.
struct IntroDoor: NSViewRepresentable {
    final class Door: NSView {
        override func viewWillMove(toWindow window: NSWindow?) {
            super.viewWillMove(toWindow: window)
            if let window { Intro.shared.willOpen(window) }
        }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil { Intro.shared.hasOpened() }
        }
    }
    func makeNSView(context: Context) -> Door { Door() }
    func updateNSView(_ view: Door, context: Context) {}
}

/// A part of the home page that waits for the intro to be over.
struct AfterIntro: ViewModifier {
    let turn: Int
    func body(content: Content) -> some View {
        let isThere = Intro.shared.words >= turn
        // Never quite away: macOS draws words only when they can be seen, and all of them at once would take longer than one picture.
        content.opacity(isThere ? 1 : 0.001).animation(.easeOut(duration: 0.4), value: isThere)
    }
}
