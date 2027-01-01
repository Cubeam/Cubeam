import AppKit
import CubeamCore
import Metal
import QuartzCore
import simd
import SwiftUI

/// What somebody points at: a piece of the cube, one of the apps on it, by the place where that lies, or a piece of the one that is open.
enum CubeHit: Hashable {
    case piece(CubePart), app(String), spot(InsideFacts.Spot)
    var piece: CubePart? { switch self { case .piece(let p): p; case .app: .apps; case .spot: nil } }
    /// A hand that slides from one app to the next while it presses is still on the same piece.
    func isBeside(_ other: CubeHit) -> Bool { self == other || piece != nil && piece == other.piece }
}

/// Puts the cube on the screen, and no more often than something in it moves.
struct CubeView: NSViewRepresentable {
    let facts: CubeFacts
    /// The piece that is open.
    let inside: InsideFacts?
    /// Instead of the cube, the days of the disk.
    let days: DaysFacts?
    /// Instead of the cube, the folders of the disk around their own.
    let map: OrbitFacts?
    /// The same folders while they are still counted.
    let rising: OrbitRising?
    /// The page of a new version: the cube acts out what is written there.
    let news: CubeNews?
    let hover: CubeHit?
    /// Counts how often the Mac has changed its look, and the icons of the apps with it.
    let look: Int
    /// Whether it gives way to a hand: only where the cube itself is the page, and nothing is being done.
    let isLoose: Bool
    let hand: CubeHand
    let touch: CubeTouch
    /// nil for a press beside the cube.
    let press: @MainActor (CubeHit?) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if DEBUG
    /// `CUBEAM_STILL=1`: as with "reduce motion", without touching what the person has set for the whole Mac.
    private static let isTriedStill = ProcessInfo.processInfo.environment["CUBEAM_STILL"] != nil
    #else
    private static let isTriedStill = false
    #endif

    func makeNSView(context: Context) -> CubeCanvas {
        let view = CubeCanvas()
        hand.canvas = view
        return view
    }

    func updateNSView(_ view: CubeCanvas, context: Context) {
        view.press = press
        view.touch = touch
        view.show(facts, inside: inside, days: days, map: map, rising: rising, news: news, hover: hover, isDark: scheme == .dark, isStill: reduceMotion || Self.isTriedStill)
        view.paint(look: look)
        view.isCalm = isLoose
        view.isLoose = isLoose && !reduceMotion
    }
}

/// Between the pointer over the window and the cube, without waking anything that is drawn by SwiftUI.
@MainActor final class CubeHand {
    fileprivate(set) weak var canvas: CubeCanvas?

    /// The piece under it.
    func point(at p: CGPoint?) -> CubeHit? { canvas?.point(at: p) }
}

/// Gets the next empty picture from the layer. A busy screen may keep whoever asks waiting for up to a second, sixty times in a row,
/// and on the main thread every press and every word would wait with it. So it is asked for on a queue of its own.
private final class NextPicture: @unchecked Sendable {
    private let metal: CAMetalLayer, queue = DispatchQueue(label: "uz.cubeam.cube", qos: .userInteractive)
    /// Touched on the queue only.
    private var picture: (any CAMetalDrawable)?
    init(_ metal: CAMetalLayer) { self.metal = metal }

    func ask(_ ready: @escaping @MainActor @Sendable () -> Void) {
        queue.async { [self] in
            autoreleasepool { picture = metal.nextDrawable() }
            DispatchQueue.main.async { MainActor.assumeIsolated(ready) }
        }
    }
    /// The one that was asked for. Waits only while it is still on its way.
    func take() -> (any CAMetalDrawable)? { queue.sync { defer { picture = nil }; return picture } }
}

/// A cube on the screen, drawn no more often than something in it moves.
class CubeSurface: NSView {
    /// A breath moves a point at most, so ten pictures a second are enough for it. After this long it sleeps, and nothing is drawn at all.
    private static let calm: Float = 10
    static let patience = 25.0
    /// While pictures of a hidden window are taken.
    #if DEBUG
    static var drawsWhenCovered = ProcessInfo.processInfo.environment["CUBEAM_WALK"] != nil
    #else
    static let drawsWhenCovered = false
    #endif

    let metal = CAMetalLayer()
    private lazy var next = NextPicture(metal)
    private var link: CADisplayLink?, last = 0.0, wasLate = false, wasMoving = false, pace = Motion.moving, isPaced = false, isAsking = false, isSettled = false
    private(set) var touched = 0.0
    /// For the technical lines of a message to the author.
    static var flow = Smoothness()
    #if DEBUG
    static var pictures = 0, gaps: [(at: Double, long: Double)] = []
    #endif
    private var observer: (any NSObjectProtocol)?

    init(isOpaque: Bool) {
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        metal.pixelFormat = .bgra8Unorm
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metal.maximumDrawableCount = 2
        metal.isOpaque = isOpaque
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { nil }
    override func makeBackingLayer() -> CALayer { metal }
    override var isOpaque: Bool { metal.isOpaque }

    /// What draws it, once there is one.
    var renderer: CubeRenderer? { nil }
    /// What only strolls does with half of the pictures.
    enum Motion { case moving, strolling, breathing, still }
    /// Moves everything on by so many seconds.
    func advance(_ dt: Float) -> Motion { .still }
    /// Somebody touched it, or something in it changed.
    func stir() {}
    func hasLeft() { renderer?.letGo() }
    /// The picture is made, and what lies over it can follow.
    func hasDrawn() {}
    /// Its window lies under others, or is put away.
    func hasHidden() {}
    func hasCome() {}

    // MARK: When it draws

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        link?.invalidate()
        link = nil
        isPaced = false
        guard let window else { return hasLeft() }
        hasCome()
        observer = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.canBeSeen { return self.wake() }
                self.sleep()
                self.hasHidden()
            }
        }
        let link = displayLink(target: self, selector: #selector(tick))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        self.link = link
        hurry(.moving)
        wake()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        fit()
    }
    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        fit()
    }
    private func fit() {
        let scale = window?.backingScaleFactor ?? 2, size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        guard size.width > 0, size.height > 0, size != metal.drawableSize || scale != metal.contentsScale else { return }
        metal.contentsScale = scale
        metal.drawableSize = size
        // At once, or the last picture would be seen stretched.
        if window != nil { draw(isResizing: inLiveResize) }
        wake()
    }

    /// While the intro is played it draws the cube of the main window, and nobody else does.
    static var isHeld = false
    var canBeSeen: Bool { !CubeSurface.isHeld && (CubeSurface.drawsWhenCovered || window?.occlusionState.contains(.visible) == true) }

    final func wake() {
        touched = CACurrentMediaTime()
        isSettled = false
        stir()
        guard let link, canBeSeen else { return }
        if pace != .strolling { hurry(.moving) }
        if link.isPaused { last = 0; link.isPaused = false }
    }
    final func sleep() { link?.isPaused = true }

    private func hurry(_ now: Motion) {
        guard now != pace || !isPaced else { return }
        pace = now
        link?.preferredFrameRateRange = switch now {
        case .moving: CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        case .strolling: CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30)
        case .breathing, .still: CAFrameRateRange(minimum: Self.calm, maximum: Self.calm, preferred: Self.calm)
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard renderer != nil else { return sleep() }
        // macOS forgets a pace that is set before the first tick, and would go on at the full 120 of the screen.
        if !isPaced { hurry(pace); isPaced = true }
        // The screen has not given the last one back yet.
        guard !isAsking else { return }
        isAsking = true
        if metal.presentsWithTransaction { metal.presentsWithTransaction = false }
        next.ask { [weak self] in self?.step() }
    }
    private func step() {
        isAsking = false
        let picture = next.take()
        guard let link, !link.isPaused else { return }
        // While the words of the next page are made no picture is drawn. Whatever moves then goes on from where it was seen last, and does not leap ahead.
        // Where every picture is late the clock is kept, or all would go slower.
        let now = CACurrentMediaTime(), late = pace == .moving && now - last > 0.04, dt = last == 0 || late && !wasLate ? 1 / 60 : min(0.1, now - last)
        if last > 0, wasMoving { Self.flow.add(now - last) }
        #if DEBUG
        if last > 0, wasMoving, now - last > 0.05 { Self.gaps.append((last, now - last)) }
        #endif
        (last, wasLate) = (now, late)
        let motion = advance(Float(dt)), isDrawn = draw(on: picture)
        wasMoving = motion == .moving
        // What has come to rest has to be seen at rest. The last picture of all may lie in the queue of the screen until another one follows, so it is made twice:
        // where nothing moves by itself ("reduce motion") the one before it shows something else.
        if motion == .still, isDrawn {
            if isSettled { return sleep() }
            isSettled = true
            return hurry(.moving)
        }
        isSettled = false
        hurry(isDrawn ? motion : .moving)
    }

    /// At once, and not with the next picture of the screen.
    final func draw(isResizing: Bool = false) {
        guard renderer != nil, metal.drawableSize.width > 0 else { return }
        metal.presentsWithTransaction = isResizing
        autoreleasepool {
            // The one on its way first: there are only two, and nobody else gives it back.
            if isAsking, draw(on: next.take(), isResizing: isResizing) { return }
            _ = draw(on: metal.nextDrawable(), isResizing: isResizing)
        }
    }
    private func draw(on picture: (any CAMetalDrawable)?, isResizing: Bool = false) -> Bool {
        // One asked for before the window was pulled larger does not fit any more.
        guard let r = renderer, let picture, picture.texture.width == Int(metal.drawableSize.width), picture.texture.height == Int(metal.drawableSize.height) else { return false }
        autoreleasepool { r.draw(to: picture.texture, size: bounds.size, drawable: picture, isResizing: isResizing) }
        #if DEBUG
        CubeSurface.pictures += 1
        #endif
        hasDrawn()
        return true
    }

    /// From the top left corner.
    final func place(_ e: NSEvent) -> CGPoint {
        let p = convert(e.locationInWindow, from: nil)
        return CGPoint(x: p.x, y: isFlipped ? p.y : bounds.height - p.y)
    }
}

/// The cube of the main window.
final class CubeCanvas: CubeSurface {
    /// Made once: whoever comes back to the cube finds it as it was left, and at once.
    private static let shared = CubeRenderer(kit: kit)
    static let kit = CubeKit()
    override var renderer: CubeRenderer? { Self.shared }
    #if DEBUG
    static var isFree: Bool { shared?.body.dawn.isBusy != true && shared?.dawn == nil }
    #endif
    private var hasShown = false
    private var days: DaysFacts?, map: OrbitFacts?, rising: OrbitRising?
    /// The words of the map go with its cubes.
    private lazy var names = OrbitNames(over: metal)

    init() {
        super.init(isOpaque: true)
        metal.device = renderer?.device
    }
    required init?(coder: NSCoder) { nil }

    /// A press goes to the piece it began on.
    var press: (@MainActor (CubeHit?) -> Void)?
    weak var touch: CubeTouch?
    private var pressed: CubeHit?, isDown = false
    /// While a button is held: where the hand has been, and where it took hold of the cube.
    private var trail: HandTrail?, grip: CubeBody.Grip?, isPulling = false
    var isLoose = false { didSet { if !isLoose, oldValue { settle() } } }
    /// The same, whether or not somebody wants less motion.
    var isCalm = false { didSet { if !isCalm, oldValue { settle() } } }
    /// Watches for a press or a key while the layers turn or the light stands behind the cube.
    private var watcher: Any?
    /// When the first bar of `CubeDawn` is heard, in seconds of uptime, and how long that is waited for.
    private var begins: Double?, latest = 0.0
    private var roam = OrbitBody.Motion.still
    private var told: CubeDawn.Card?
    /// A click that only brings the window forward opens nothing. A test copy never comes forward, so there it has to.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { CubeSurface.drawsWhenCovered }
    override func mouseDown(with event: NSEvent) {
        let p = place(event)
        (trail, grip) = (nil, nil)
        // This press has only told it to come home.
        guard let body = renderer?.body, !body.turn.isRunning, !body.dawn.isBusy else { return }
        pressed = point(at: p)
        isDown = true
        guard pressed != nil, canPull else { return }
        let camera = body.camera(bounds.size)
        grip = body.grip(from: camera.eye, along: camera.ray(at: p))
        trail = HandTrail(at: SIMD2(Float(p.x), Float(p.y)), time: event.timestamp)
    }
    override func mouseDragged(with event: NSEvent) {
        guard trail != nil, let body = renderer?.body else { return }
        let p = place(event)
        trail?.add(SIMD2(Float(p.x), Float(p.y)), time: event.timestamp)
        guard let way = trail?.way, canPull else { return }
        if !isPulling, simd_length(way) > HandTrail.slip {
            // From here on it is no press, and nothing opens when it is let go.
            isPulling = true
            (pressed, isDown) = (nil, false)
            touch?.point(nil)
        }
        guard isPulling else { return }
        NSCursor.closedHand.set()
        body.pointer = [Float(p.x / bounds.width) * 2 - 1, Float(p.y / bounds.height) * 2 - 1]
        body.turn.pull(way)
        wake()
    }
    override func mouseUp(with event: NSEvent) {
        let p = place(event)
        defer { (pressed, trail, grip, isDown) = (nil, nil, nil, false) }
        guard isPulling else {
            guard isDown else { return }
            let now = point(at: p)
            if let pressed { if now?.isBeside(pressed) == true { press?(pressed) } } else if now == nil { press?(nil) }
            return
        }
        letLoose()
        guard var trail, let grip, let body = renderer?.body, canPull else { return }
        trail.add(SIMD2(Float(p.x), Float(p.y)), time: event.timestamp)
        #if DEBUG
        FileHandle.standardError.write(Data("hand: \(Int(trail.end.speed)) points a second, \(Int(simd_length(trail.way))) points\(trail.isThrow ? ", a throw" : "")\n".utf8))
        #endif
        if trail.isThrow { fling(body.layer(grip, thrown: trail.end.way), way: trail.end.way) }
    }

    /// The cube at rest in the middle of its page.
    private var canPull: Bool {
        guard isLoose, let r = renderer else { return false }
        return !r.body.turn.isRunning && !r.body.dawn.isBusy && r.body.turning == 0 && r.body.gone == 0 && r.body.telling == 0 && r.inside.shown == nil && !r.days.isShown
    }
    func fling(_ first: LayerTurn, way: SIMD2<Float>, walk: [LayerTurn]? = nil) {
        guard canPull else { return }
        renderer?.body.fling(first, way: way.x < 0 && abs(way.x) > 0.25 * abs(way.y) ? -1 : 1, walk: walk)
        keepWatch()
        wake()
    }
    private func keepWatch() {
        guard watcher == nil else { return }
        // Whoever presses something wants that and not this. The press goes on to where it was meant for.
        watcher = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]) { [weak self] event in
            // While the words are away nobody sees which button a key would press.
            let isBlind = event.type == .keyDown && !event.modifierFlags.contains(.command) && MainActor.assumeIsolated { self?.touch?.isAlone == true }
            MainActor.assumeIsolated { self?.settle() }
            return isBlind ? nil : event
        }
    }
    private func letLoose() {
        guard isPulling else { return }
        isPulling = false
        NSCursor.arrow.set()
        renderer?.body.turn.drop()
        wake()
    }
    /// Home by the shortest way.
    private func settle() {
        letLoose()
        renderer?.body.turn.hurry()
        if renderer?.body.dawn.isRunning == true {
            renderer?.body.dawn.end()
            Music.shared.endDawn()
        }
        wake()
    }

    // MARK: The light behind it

    private var isAtRest: Bool {
        guard isCalm, let r = renderer, window?.attachedSheet == nil else { return false }
        return !r.body.dawn.isBusy && !r.body.turn.isBusy && r.body.isResting && r.body.gone == 0 && r.body.telling == 0 && r.inside.shown == nil && r.inside.isResting && !r.days.isShown
    }
    private func begin(_ kit: DawnKit) {
        guard let r = renderer else { return }
        r.dawn = kit
        r.body.dawn.begin(kit.count, isStill: r.body.isStill)
        (begins, latest, told) = (nil, CACurrentMediaTime() + 0.5, nil)
        touch?.forget()
        NSCursor.setHiddenUntilMouseMoves(true)
        keepWatch()
        Music.shared.dawn { [weak self] time in
            guard let self, begins == nil else { return }
            begins = time ?? CACurrentMediaTime()
            #if DEBUG
            FileHandle.standardError.write(Data("dawn: \(time.map { String(format: "music in %.3f s", $0 - CACurrentMediaTime()) } ?? "without music")\n".utf8))
            #endif
        }
    }
    /// By the clock of the music, so that both stay together however busy the Mac is.
    private func follow(_ dt: Double, _ r: CubeRenderer) {
        let now = CACurrentMediaTime()
        if begins == nil, now > latest {
            // The loudspeaker takes too long, so it goes on without.
            begins = now
            Music.shared.endDawn()
        }
        r.body.dawn.step(dt, now: begins.map { max(0, now - $0) } ?? 0)
        if let card = r.body.dawn.card, card != told, let kit = r.dawn {
            told = card
            AccessibilityNotification.Announcement(kit.said(card)).post()
        }
        if !r.body.dawn.isBusy { r.dawn = nil }
    }
    /// At once, because nobody sees it.
    private func leave() {
        DawnCall.shared.forget()
        guard let r = renderer, r.body.dawn.isBusy else { return }
        r.body.dawn.leave()
        r.dawn = nil
        Music.shared.endDawn()
        tellNames()
    }
    override func hasHidden() { leave() }
    override func hasCome() { DawnCall.shared.canvas = self }
    /// The names beside the cube go while it is not where they point.
    private func tellNames() {
        let turn = renderer?.body.turn, dawn = renderer?.body.dawn
        if turn?.isRunning != true, dawn?.isRunning != true, let w = watcher { NSEvent.removeMonitor(w); watcher = nil }
        if let touch, touch.isAway != (turn?.isAway == true) { touch.isAway = turn?.isAway == true }
        if let touch, touch.isAlone != (dawn?.isAlone == true) { touch.isAlone = dawn?.isAlone == true }
    }
    override func hasLeft() {
        super.hasLeft()
        renderer?.map?.letGo()
        leave()
        isPulling = false
        renderer?.body.turn.home()
        tellNames()
    }

    func show(_ facts: CubeFacts, inside open: InsideFacts?, days: DaysFacts?, map: OrbitFacts?, rising: OrbitRising?, news: CubeNews?, hover: CubeHit?, isDark: Bool, isStill: Bool) {
        guard let r = renderer else { return }
        let body = r.body, inside = r.inside
        let part = hover?.piece
        let spot: InsideFacts.Spot? = if case .spot(let s) = hover { s } else { nil }
        let app: Int? = if case .app(let path) = hover { facts.apps.first { $0.value.path == path }?.key } else { nil }
        guard !hasShown || body.facts != facts || inside.facts != open || self.days != days || self.map != map || self.rising != rising || body.news !== news || body.hover != part || body.pointed != app || inside.hover != spot || r.isDark != isDark || body.isStill != isStill else { return }
        body.facts = facts
        self.days = days
        self.map = map
        self.rising = rising
        r.map?.body.isStill = isStill
        if map != nil || rising != nil || part == .disk { r.furnishMap { [weak self] in self?.wake() } }
        r.map?.digits.isReady = { [weak self] in self?.wake() }
        if body.news !== news {
            body.news = news
            // It does not lean towards a pointer that is somewhere among the words.
            body.pointer = .zero
            news?.stir = { [weak self] in self?.wake() }
        }
        // A layer that is pressed grows from where it lies, so it is asked before the pointer is forgotten.
        inside.facts = open
        body.hover = open == nil ? part : nil
        body.pointed = open == nil ? app : nil
        inside.hover = spot
        body.isStill = isStill
        r.isDark = isDark
        if !hasShown || isStill { step(0, snap: true) }
        hasShown = true
        wake()
    }

    /// The pictures of the apps come a moment after their names.
    func paint(look: Int) { renderer?.paint(look: look) { [weak self] in self?.wake() } }

    /// The opened piece is told where its place among the others is, because it comes from there and goes back to it.
    private func step(_ dt: Float, snap: Bool) {
        guard let r = renderer else { return }
        // One after the other: the days come where the cube has gone, and it comes back when they have.
        let hasMap = r.map?.body.isShown == true, isAway = r.body.gone == 1 && r.inside.shown == nil
        r.body.facts.isGone = days != nil || map != nil || rising != nil || (r.days.isShown || hasMap) && !snap
        r.body.step(dt, snap: snap)
        r.days.facts = isAway && !hasMap ? days : nil
        if let m = r.map {
            m.body.frame = OrbitFrame(bounds.size)
            var now = isAway && !r.days.isShown ? map : nil
            if case .thing(let id) = r.inside.hover { now?.hover = id }
            m.body.rising = isAway && !r.days.isShown ? rising : nil
            m.body.facts = now
            roam = m.body.step(Double(dt), snap: snap)
        }
        r.days.step(dt, snap: snap)
        let root = r.body.root, at = r.inside.shown.map { r.body[$0.from].at } ?? .zero, p = root * SIMD4(at, 1)
        r.inside.size = bounds.size
        r.inside.step(dt, home: .init(p: [p.x, p.y, p.z], q: r.body.pose, size: 0.5), snap: snap)
        if snap, r.body.gone == 1, r.days.facts == nil { r.days.facts = days; r.days.step(dt, snap: true) }
        if snap, r.body.gone == 1, let m = r.map, m.body.facts == nil, map != nil || rising != nil { m.body.rising = rising; m.body.facts = map; roam = m.body.step(Double(dt), snap: true) }
    }

    func point(at p: CGPoint?) -> CubeHit? {
        guard let r = renderer else { return nil }
        if let m = r.map?.body, m.isShown {
            let mid = m.frame.middle
            m.pointer = p.map { [min(1, max(-1, $0.x / mid.x - 1)), min(1, max(-1, $0.y / bounds.height * 2 - 1))] } ?? .zero
            wake()
            return p.flatMap(m.hit).map { switch $0 { case .thing(let id): .spot(.thing(id)); case .middle: .spot(.thing(OrbitFacts.middle)) } }
        }
        guard let p, bounds.width > 0 else {
            r.body.pointer = .zero
            wake()
            return nil
        }
        r.body.pointer = [Float(p.x / bounds.width) * 2 - 1, Float(p.y / bounds.height) * 2 - 1]
        wake()
        guard !r.days.isShown, !isPulling, !r.body.dawn.isBusy else { return nil }
        let camera = r.body.camera(bounds.size)
        if r.inside.shown != nil { return r.inside.spot(from: camera.eye, along: camera.ray(at: p)).map(CubeHit.spot) }
        return r.body.hit(from: camera.eye, along: camera.ray(at: p))
    }

    override func stir() { renderer?.body.isAsleep = false }
    override func hasDrawn() {
        guard let r = renderer, r.map?.body.isShown == true else { return names.hide() }
        names.show(r.map?.names ?? [], of: r.map?.body, lit: r.map?.body.lit, isDark: r.isDark, scale: metal.contentsScale)
    }
    /// Where the cubes from which on the map holds things together begin in the order of sizes.
    static var gathered: Int? { shared?.map?.body.gathered?.from }
    override func advance(_ dt: Float) -> Motion {
        guard let body = renderer?.body, let inside = renderer?.inside, let days = renderer?.days else { return .still }
        // Two short steps instead of a long one, so that what falls does not fall through.
        for _ in 0..<2 { step(dt / 2, snap: body.isStill) }
        if body.dawn.isBusy, let r = renderer { follow(Double(dt), r) } else if DawnCall.shared.isAsked, isAtRest, let kit = DawnCall.shared.take() { begin(kit) }
        tellNames()
        if renderer?.map?.body.isShown == true { return switch roam { case .quick: .moving; case .slow: .strolling; case .still: .still } }
        if body.dawn.isBusy || DawnCall.shared.isAsked { return .moving }
        // The days stand still: only the cube breathes.
        if days.isShown { return days.isResting ? .still : .moving }
        let isResting = body.isResting && inside.isResting
        body.isAsleep = isResting && CACurrentMediaTime() - touched > Self.patience
        if isResting, body.news?.isLoading == true { return .breathing }
        return body.isStanding && inside.isResting ? .still : isResting ? .breathing : .moving
    }
}
