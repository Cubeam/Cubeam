import AppKit
import CubeamCore
import SwiftUI

/// The line of the processor, going to the left at one speed. The layer is moved, not drawn again: a new piece is added twice a second beyond the right edge.
struct LoadLine: NSViewRepresentable {
    let live: PanelLive
    /// Seconds from edge to edge, and where a hundred per cent stands.
    let window: Double, top: CGFloat
    var corner: CGFloat = 0
    /// In the block, under the big figure, and not on the page.
    var isInBlock = false
    /// The moment that is looked at.
    var mark: Double?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isInChosen) private var isInChosen
    @Environment(\.accessibilityReduceMotion) private var isCalm

    func makeNSView(context: Context) -> LineView { LineView(window: window, top: top, isInBlock: isInBlock) }
    func updateNSView(_ v: LineView, context: Context) {
        _ = live.beat
        let isDark = scheme == .dark
        v.wear(line: Ink.fill.hex(isDark: isDark, isChosen: isInChosen), area: Ink.area.hex(isDark: isDark, isChosen: isInChosen), mark: Ink.text.hex(isDark: isDark), low: Ink.low.hex(isDark: isDark), ring: (isInChosen ? Ink.chosen : .cell).hex(isDark: isDark))
        v.round(corner)
        v.isCalm = isCalm
        v.show(live.trace, live.hills(over: window), live.frozen, mark: mark)
    }
}

final class LineView: NSView {
    private let window_: Double, top: CGFloat, isInBlock: Bool
    private let strip = CALayer(), area = CAShapeLayer(), line = CAShapeLayer(), ice = CAShapeLayer(), bar = CALayer(), dot = CAShapeLayer()
    private var flags: [Date: CALayer] = [:]
    /// Time at x = 0 of the strip, and when the strip was last sent on its way.
    private var base = 0.0, sent = -Double.infinity
    private var trace: LoadTrace?, hills: [PanelLive.Hill] = [], frozen: [Double] = [], mark: Double?
    private var low: CGColor?, ring: CGColor?
    var isCalm = false { didSet { if isCalm != oldValue { sent = -.infinity } } }

    init(window: Double, top: CGFloat, isInBlock: Bool) {
        (window_, self.top, self.isInBlock) = (window, top, isInBlock)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.cornerCurve = .continuous
        strip.anchorPoint = .zero
        line.fillColor = nil
        line.lineWidth = 1.75
        line.lineJoin = .round
        for l in [area, line, ice, bar] { l.actions = Self.still; strip.addSublayer(l) }
        dot.actions = Self.still
        dot.path = CGPath(ellipseIn: CGRect(x: -3.5, y: -3.5, width: 7, height: 7), transform: nil)
        strip.addSublayer(dot)
        layer?.addSublayer(strip)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    private static let still: [String: any CAAction] = Dictionary(uniqueKeysWithValues: ["position", "bounds", "path", "hidden", "opacity", "contents", "strokeColor", "fillColor", "backgroundColor"].map { ($0, NSNull()) })

    private var speed: Double { bounds.width / window_ }
    private var foot: CGFloat { bounds.height - 14 }
    private func y(_ v: Double) -> CGFloat { foot - min(100, max(0, v)) / 100 * (foot - top) }
    private func x(_ t: Double) -> CGFloat { (t - base) * speed }

    func wear(line: UInt32, area: UInt32, mark: UInt32, low: UInt32, ring: UInt32) {
        func colour(_ h: UInt32) -> CGColor { CGColor(srgbRed: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, alpha: 1) }
        self.line.strokeColor = colour(line); self.area.fillColor = colour(area)
        dot.fillColor = colour(mark); bar.backgroundColor = colour(mark); ice.fillColor = colour(low)
        (self.low, self.ring) = (colour(low), colour(ring))
        for case let spot as CAShapeLayer in flags.values.compactMap({ $0.sublayers?.first }) { spot.fillColor = self.low; spot.strokeColor = self.ring }
    }
    func round(_ r: CGFloat) {
        layer?.cornerRadius = r
        layer?.maskedCorners = isInBlock ? [.layerMinXMaxYCorner, .layerMaxXMaxYCorner] : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
    }
    func show(_ t: LoadTrace, _ hills: [PanelLive.Hill], _ frozen: [Double], mark: Double?) {
        (trace, self.hills, self.frozen, self.mark) = (t, hills, frozen, mark)
        draw()
    }
    override func layout() { super.layout(); sent = -.infinity; draw() }
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        for l in [area, line, ice, dot] + flags.values { l.contentsScale = window?.backingScaleFactor ?? 2 }
    }

    private func draw() {
        guard let trace, bounds.width > 0 else { return }
        let now = CACurrentMediaTime()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        slide(now)

        // More than the eye can tell apart is not drawn. The same points are taken every time, or the line would tremble.
        let each = max(1, Int((0.5 / (speed * LoadTrace.step)).rounded())), first = max(0, Int((now - window_ - 2 - trace.start) / LoadTrace.step)), all = trace.points + trace.ahead(1.5)
        guard first < all.count else { return }
        let path = CGMutablePath()
        for i in stride(from: first - first % each, to: all.count, by: each) {
            let p = CGPoint(x: x(trace.start + Double(i) * LoadTrace.step), y: y(all[i]))
            if path.isEmpty { path.move(to: p) } else { path.addLine(to: p) }
        }
        if path.isEmpty { return }
        line.path = path
        let under = path.mutableCopy()!, from = path.boundingBoxOfPath
        under.addLine(to: CGPoint(x: from.maxX, y: bounds.height))
        under.addLine(to: CGPoint(x: from.minX, y: bounds.height))
        under.closeSubpath()
        area.path = under

        // On the page a freeze stands as a line of its own. The block has only the dot on the picture.
        let cuts = CGMutablePath()
        if !isInBlock { for t in frozen { cuts.addRoundedRect(in: CGRect(x: x(t) - 1, y: top - 2, width: 2, height: foot - top + 16), cornerWidth: 1, cornerHeight: 1) } }
        ice.path = cuts

        let isMarked = mark.map { now - $0 <= window_ } ?? false
        bar.isHidden = !isMarked; dot.isHidden = !isMarked
        if let mark, isMarked {
            bar.frame = CGRect(x: x(mark) - 0.5, y: 0, width: 1, height: bounds.height)
            dot.position = CGPoint(x: x(mark), y: y(trace.value(at: mark)))
        }
        name(trace, now)
    }

    /// Sends the strip on its way for two minutes at once.
    private func slide(_ now: Double) {
        if isCalm {
            strip.removeAllAnimations()
            if base == 0 || now - base > 600 { base = now }
            strip.position = CGPoint(x: bounds.width - x(now.rounded(.down)), y: 0)
            return
        }
        guard now - sent > 110 else { return }
        let long = 120.0
        (base, sent) = (now, now)
        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = bounds.width
        move.toValue = bounds.width - long * speed
        move.duration = long
        move.timingFunction = CAMediaTimingFunction(name: .linear)
        move.beginTime = strip.convertTime(now, from: nil)
        move.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
        strip.position = CGPoint(x: bounds.width - long * speed, y: 0)
        strip.add(move, forKey: "slide")
        // Everything on it is placed anew from the new beginning.
        flags.values.forEach { $0.removeFromSuperlayer() }
        flags = [:]
    }

    /// The pictures of those who made the hills go with the line, and fade out before the left edge. In the block a high one goes out before the big figure.
    /// One that froze the Mac is shown at once and waits at the right edge until the line has come that far.
    private func name(_ trace: LoadTrace, _ now: Double) {
        let width = bounds.width
        var there: Set<Date> = []
        for h in hills {
            let left = width - (now - h.time) * speed, isEarly = left >= width - 12
            guard left > -12, !isEarly || h.isFrozen, let image = HillPicture.known(h.program) else { continue }
            there.insert(h.id)
            // After a freeze the line only goes up in the seconds that follow.
            let high = y((h.isFrozen ? 0...3 : 0...0).map { trace.value(at: h.time + Double($0)) }.max() ?? 0), edge: CGFloat = isInBlock && high < 48 ? 104 : 10
            if let old = flags[h.id], (old.superlayer === strip) != isEarly { if isCalm { old.opacity = Float(max(0, min(1, (left - edge) / 14))) }; continue }
            let isNew = flags[h.id] == nil
            flags[h.id]?.removeFromSuperlayer()
            let flag = CALayer()
            flag.actions = Self.still
            flag.contents = image
            flag.contentsScale = window?.backingScaleFactor ?? 2
            flag.frame = CGRect(x: (isEarly ? width - 12 : x(h.time)) - 9, y: high - 25, width: 18, height: 18)
            if h.isFrozen {
                let spot = CAShapeLayer()
                spot.actions = Self.still
                spot.contentsScale = flag.contentsScale
                spot.path = CGPath(ellipseIn: CGRect(x: 13, y: -3, width: 8, height: 8).insetBy(dx: -0.75, dy: -0.75), transform: nil)
                spot.lineWidth = 1.5; spot.fillColor = low; spot.strokeColor = ring
                flag.addSublayer(spot)
            }
            (isEarly ? layer : strip)?.addSublayer(flag)
            flags[h.id] = flag
            if !isCalm {
                let start = flag.convertTime(now, from: nil)
                if left > width - 24, isNew {
                    let come = CABasicAnimation(keyPath: "opacity")
                    come.fromValue = 0; come.toValue = 1; come.duration = 0.4
                    flag.add(come, forKey: "come")
                }
                if isEarly { continue }
                let go = CABasicAnimation(keyPath: "opacity")
                go.fromValue = 1; go.toValue = 0
                go.beginTime = start + (left - edge - 14) / speed
                go.duration = 14 / speed
                go.fillMode = .forwards
                go.isRemovedOnCompletion = false
                flag.add(go, forKey: "go")
            }
        }
        for (id, flag) in flags where !there.contains(id) { flag.removeFromSuperlayer(); flags[id] = nil }
    }
}

/// The picture of a program, small, for a layer.
@MainActor enum HillPicture {
    private static var all: [PictureSource: CGImage] = [:], asked: Set<PictureSource> = []
    /// nil until it is ready; the next reading asks again.
    static func known(_ p: Program) -> CGImage? {
        let s = p.picture
        if let i = all[s] { return i }
        guard asked.insert(s).inserted else { return nil }
        Task {
            if let i = await AppPictures.image(s, points: 18) { all[s] = i; return }
            let plate = ImageRenderer(content: ProgramPlate(symbol: s.symbol, isSystem: p.isSystem, size: 18))
            plate.scale = 2
            all[s] = plate.cgImage
        }
        return nil
    }
}
