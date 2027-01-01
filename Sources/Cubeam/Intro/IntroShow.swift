import AppKit
import CubeamCore
import Metal
import QuartzCore

/// The intro on the screen: its window, its clock, and the watch over both.
@MainActor final class IntroShow: NSObject {
    private final class Glass: NSWindow {
        override var canBecomeKey: Bool { true }
    }

    let sound: IntroSound?
    /// With the first picture, and at the end: nil when it was seen to its end.
    var shown: () -> Void = {}, ended: (String?) -> Void = { _ in }
    private let renderer: IntroRenderer, window: Glass, layer = CAMetalLayer(), view: NSView, over: CGRect, canvas: CubeCanvas?, size: CGSize
    private var share: Double, link: CADisplayLink?, watch: IntroWatch?, monitors: [Any] = []
    /// When it began in seconds of uptime, when the last picture was drawn, and how far it is in bars.
    private var start = 0.0, last = 0.0, bar = 0.0
    private var pictures = 0, late = IntroPace.Late(), hasMet = false, isHurrying = false, isOver = false, isChanging = false

    init?(_ renderer: IntroRenderer, _ over: CGRect, sound: IntroSound?, scale: Double, share: Double, canvas: CubeCanvas?) {
        (self.renderer, self.over, self.sound, self.share, self.canvas) = (renderer, over, sound, share, canvas)
        size = CGSize(width: over.width * scale, height: over.height * scale)
        window = Glass(contentRect: over, styleMask: .borderless, backing: .buffered, defer: false)
        view = NSView(frame: CGRect(origin: .zero, size: over.size))
        super.init()
        // The home page is drawn for its own window, point for point.
        let place = renderer.place.window, dots = window.backingScaleFactor
        guard canvas?.renderer != nil, let home = renderer.kit.texture(CubeKit.screen, Int((place.width * dots).rounded()), Int((place.height * dots).rounded())) else { return nil }
        renderer.home = home
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.level = .popUpMenu
        window.collectionBehavior = [.fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.setAccessibilityElement(false)
        layer.device = renderer.kit.device
        layer.pixelFormat = CubeKit.screen
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.isOpaque = false
        layer.contentsGravity = .resize
        layer.drawableSize = CGSize(width: renderer.paper.w, height: renderer.paper.h)
        view.layer = layer
        view.wantsLayer = true
        window.contentView = view
    }

    var number: Int { window.windowNumber }
    #if DEBUG
    var facts: String { String(format: "bar %.2f, %d pictures, %d late, %.0f%% of its size", bar, pictures, late.count, share * 100) }
    #endif

    func begin() {
        let stop: NSEvent.EventTypeMask = [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        // The press was meant for it, and nothing below gets it. Only whoever wants to quit is not held up.
        if let m = NSEvent.addLocalMonitorForEvents(matching: stop, handler: { [weak self] e in
            MainActor.assumeIsolated { self?.end("press") }
            return Self.isQuit(e) ? e : nil
        }) { monitors.append(m) }
        // Where nothing is drawn yet a click goes through to what lies below. macOS counts the presses of the whole Mac, without telling which, and nobody has to allow that.
        let watch = IntroWatch(layer) { [weak self] why in self?.end(why) }
        self.watch = watch
        // Before the window appears, so that it is never there unwatched.
        watch.begin()
        window.makeKeyAndOrderFront(nil)
        let link = view.displayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }
    /// Over already, it only has to go.
    func leave(_ seconds: Double) {
        stop()
        NSAnimationContext.runAnimationGroup { $0.duration = seconds; window.animator().alphaValue = 0 } completionHandler: { [window] in MainActor.assumeIsolated { window.close() } }
    }
    private func stop() {
        isOver = true
        link?.invalidate()
        link = nil
        watch?.end()
        watch = nil
        // The watch may hear of a press before the press itself arrives here, and that one must not land on a button of the page.
        let monitors = monitors
        self.monitors = []
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { for m in monitors { NSEvent.removeMonitor(m) } }
    }
    /// The key itself, or the letter where that lies elsewhere or the letters are not Latin.
    private nonisolated static func isQuit(_ e: NSEvent) -> Bool {
        e.type == .keyDown && e.modifierFlags.intersection([.command, .option, .control]) == .command && (e.charactersIgnoringModifiers?.lowercased() == "q" || e.characters?.lowercased() == "q")
    }
    private func end(_ why: String?) {
        guard !isOver else { return }
        stop()
        ended(why)
    }

    /// Where the pointer is, in heights of the screen from its middle.
    private var pointer: SIMD2<Double> {
        #if DEBUG
        if StayBehind.isOn { return IntroDebug.sample().at }
        #endif
        let p = NSEvent.mouseLocation
        return SIMD2(p.x - over.midX, p.y - over.midY) / over.height
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.targetTimestamp
        watch?.beat()
        if start == 0 {
            start = now
            // Waking the loudspeaker may take longer than a picture.
            DispatchQueue.global(qos: .userInitiated).async { [sound, start] in sound?.begin(start) }
        }
        let dt = last > 0 ? max(0.001, now - last) : 1.0 / 60
        // On a Mac that cannot follow even at the smallest size the glass and the plates go by quickly, without a cut.
        bar += last > 0 ? dt * (isHurrying && bar < IntroFilm.calm ? 8 : 1) / IntroFilm.bar : 0
        if last > 0, late.add(dt, at: now) { lighten() }
        last = now
        #if DEBUG
        if bar > 0.5 { IntroDebug.act(window) }
        if let sound { IntroDebug.compare(sound, bar, now) }
        if IntroDebug.word == "late" { Thread.sleep(forTimeInterval: 0.03) } else if IntroDebug.slow > 1 { Thread.sleep(forTimeInterval: 0.004 * (IntroDebug.slow - 1) * share * share) }
        #endif
        follow(dt)
        meet()
        // The body of the cube goes on as if its window were seen, so that it is in the same breath when that comes.
        _ = canvas?.advance(Float(min(dt, 0.1)))
        if bar > IntroFilm.climbs - 0.1, let home = renderer.home { canvas?.renderer?.draw(to: home, size: renderer.place.window) }
        let isLast = bar >= IntroFilm.over
        autoreleasepool {
            guard let to = layer.nextDrawable(), let b = renderer.kit.queue.makeCommandBuffer() else { return }
            renderer.draw(min(bar, IntroFilm.over), to: to.texture, with: b)
            #if DEBUG
            IntroDebug.watch(to, bar, now)
            #endif
            b.present(to)
            b.commit()
            pictures += 1
            if pictures == 1 { shown() }
        }
        if isLast {
            #if DEBUG
            IntroDebug.say("seen to its end, " + facts)
            #endif
            end(nil)
        }
    }
    /// The glass leans towards the pointer, and the dust makes way for it. Both follow a little behind, so that nothing jumps.
    private func follow(_ dt: Double) {
        let p = pointer, old = renderer.pointer, k = pictures == 0 ? 1 : 1 - exp(-dt * 14), x = old.x + (p.x - old.x) * k, y = old.y + (p.y - old.y) * k
        let speed = ((x - old.x) * (x - old.x) + (y - old.y) * (y - old.y)).squareRoot() / dt
        renderer.pointer = [x, y, pictures == 0 ? 0 : min(1, max(old.z * exp(-dt * 2.2), min(1, speed * 0.9)))]
    }
    /// Once the drop falls it is known where, and which windows are open. All of that is made aside: it takes longer than one picture, and the first light is still to come.
    private func meet() {
        guard !hasMet, bar >= IntroOpening.falls else { return }
        hasMet = true
        let at = pointer, over = over, top = NSScreen.screens.first?.frame.maxY ?? over.maxY, kit = renderer.kit, corner = renderer.place.corner / over.height, sound = sound, start = start
        Task {
            let (o, grains) = await Task.detached(priority: .userInitiated) { () -> (IntroOpening, Grains) in
                #if DEBUG
                let windows = StayBehind.isOn ? IntroDebug.sample().edges.dropLast().map(\.box) : Self.windows(on: over, top: top)
                #else
                let windows = Self.windows(on: over, top: top)
                #endif
                let o = IntroOpening(aspect: over.width / over.height, corner: corner, at: at, windows: windows)
                sound?.ring(o, start: start)
                return (o, Grains(all: kit.grains(o)))
            }.value
            renderer.meet(o, grains.all)
        }
    }
    private struct Grains: @unchecked Sendable { let all: (any MTLBuffer)? }

    /// Where the open windows of this screen stand, from front to back. Only their places are asked for: no names, nothing of what is in them, and none of it is kept.
    private nonisolated static func windows(on screen: CGRect, top: CGFloat) -> [IntroOpening.Box] {
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? [], me = getpid()
        var found: [CGRect] = []
        for w in all {
            guard (w[kCGWindowLayer as String] as? Int) == 0, (w[kCGWindowOwnerPID as String] as? pid_t) != me, (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.5,
                  let bounds = w[kCGWindowBounds as String] as? NSDictionary, var r = CGRect(dictionaryRepresentation: bounds) else { continue }
            r.origin.y = top - r.maxY
            let here = r.intersection(screen)
            guard !here.isNull, here.width > 120, here.height > 90 else { continue }
            // It hides all the others, and the edge of the screen lights up instead.
            if here.width > screen.width * 0.97, here.height > screen.height * 0.93 { break }
            let isCovered = (0...6).allSatisfy { i in (0...6).allSatisfy { j in
                let p = CGPoint(x: here.minX + here.width * (0.02 + 0.16 * Double(i)), y: here.minY + here.height * (0.02 + 0.16 * Double(j)))
                return found.contains { $0.contains(p) }
            } }
            if !isCovered { found.append(r) }
            if found.count == IntroOpening.most { break }
        }
        return found.map { IntroOpening.Box(($0.midX - screen.midX) / screen.height, ($0.midY - screen.midY) / screen.height, $0.width / 2 / screen.height, $0.height / 2 / screen.height) }
    }

    /// One step smaller, or quickly to the cube.
    private func lighten() {
        guard !isChanging, !isHurrying else { return }
        guard let next = IntroPace.next(share) else {
            isHurrying = true
            sound?.end(0.5)
            return
        }
        isChanging = true
        let kit = renderer.kit, size = size
        Task {
            let paper = await Task.detached(priority: .userInitiated) { IntroPaper(kit, Int(size.width * next), Int(size.height * next)) }.value
            isChanging = false
            guard let paper, !isOver else { return }
            (share, renderer.paper) = (next, paper)
            layer.drawableSize = CGSize(width: paper.w, height: paper.h)
        }
    }
}

/// Watches over the intro from a thread of its own. Where the app itself hangs, nobody else could take it off the screen.
private final class IntroWatch: @unchecked Sendable {
    private static let patience = 1.5, longest = IntroFilm.over * IntroFilm.bar + 4
    private let layer: CAMetalLayer, tell: @MainActor @Sendable (String) -> Void, lock = NSLock(), before = IntroWatch.presses()
    private var last = CACurrentMediaTime(), isOver = false

    init(_ layer: CAMetalLayer, _ tell: @escaping @MainActor @Sendable (String) -> Void) { (self.layer, self.tell) = (layer, tell) }
    func beat() { lock.withLock { last = CACurrentMediaTime() } }
    func end() { lock.withLock { isOver = true } }

    func begin() {
        let born = CACurrentMediaTime()
        Thread.detachNewThread { [self] in
            while true {
                Thread.sleep(forTimeInterval: 0.05)
                let (quiet, isOver) = lock.withLock { (CACurrentMediaTime() - last, isOver) }
                if isOver { return }
                if quiet > Self.patience || CACurrentMediaTime() - born > Self.longest { return leave("no picture came") }
                if isForEverybody, Self.presses() != before { return leave("press") }
            }
        }
    }
    private func leave(_ why: String) {
        // macOS takes this from any thread, also while the main one stands still.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.isHidden = true
        CATransaction.commit()
        CATransaction.flush()
        #if DEBUG
        IntroDebug.say("the watch has taken it away: \(why)")
        #endif
        let tell = tell
        DispatchQueue.main.async { MainActor.assumeIsolated { tell(why) } }
    }
    /// A test copy lies behind, and the presses are for others.
    private var isForEverybody: Bool {
        #if DEBUG
        return !StayBehind.isOn
        #else
        return true
        #endif
    }
    private static func presses() -> UInt32 { [CGEventType.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown].reduce(0) { $0 &+ CGEventSource.counterForEventType(.combinedSessionState, eventType: $1) } }
}
