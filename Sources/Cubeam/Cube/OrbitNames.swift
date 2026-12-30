import AppKit
import QuartzCore
import simd

/// The names under the cubes of the disk map. They travel with them, so they are layers of their own and no words of SwiftUI: those would all be laid out anew with every picture.
/// Whoever cannot see them has the list beside the map, which says the same.
@MainActor final class OrbitNames {
    @MainActor private final class Label {
        let box = CALayer(), name = CATextLayer(), more = CATextLayer()
        var says = "", wide = 0.0, isLit: Bool?
        init(_ scale: CGFloat) {
            box.anchorPoint = CGPoint(x: 0.5, y: 0)
            box.cornerRadius = 9
            box.cornerCurve = .continuous
            for t in [name, more] {
                t.alignmentMode = .center
                t.contentsScale = scale
                t.allowsFontSubpixelQuantization = false
                // It draws itself later, and would let the old words fade into the new ones: a size that is being counted could not be read.
                t.actions = ["contents": NSNull()]
                box.addSublayer(t)
            }
            name.truncationMode = .middle
            (name.font, name.fontSize, more.font, more.fontSize) = (OrbitWords.name, OrbitWords.name.pointSize, OrbitWords.more, OrbitWords.more.pointSize)
        }
    }

    private let root = CALayer(), under: CALayer
    private var labels: [Int?: Label] = [:], isDark: Bool?, scale: CGFloat = 2

    init(over layer: CALayer) {
        under = layer
        root.opacity = 0
        root.masksToBounds = false
    }

    func hide() {
        guard root.superlayer != nil else { return }
        quietly {
            root.removeFromSuperlayer()
            root.opacity = 0
            labels.values.forEach { $0.box.removeFromSuperlayer() }
            labels = [:]
        }
    }

    func show(_ names: [OrbitBody.Name], of body: OrbitBody?, lit pointed: Int?, isDark: Bool, scale: CGFloat) {
        guard let body else { return hide() }
        // While folders change places they are gone, and they come softly when all of it stands.
        let isThere: Float = names.isEmpty ? 0 : 1
        if root.superlayer == nil { quietly { under.addSublayer(root) } }
        if root.opacity != isThere {
            CATransaction.begin()
            CATransaction.setAnimationDuration(isThere == 1 ? 0.35 : 0.12)
            root.opacity = isThere
            CATransaction.commit()
        }
        guard !names.isEmpty else { return }
        let isAnew = isDark != self.isDark || scale != self.scale
        (self.isDark, self.scale) = (isDark, scale)
        quietly {
            // Layers of a window count from the bottom, and the map from the top.
            let isUp = under.contentsAreFlipped() || under.isGeometryFlipped, high = under.bounds.height
            root.frame = under.bounds
            for (id, old) in labels where !names.contains(where: { $0.id == id }) { old.box.removeFromSuperlayer(); labels[id] = nil }
            for n in names {
                let words = body.words(n.id), said = words.name + "\n" + words.more, isLit = pointed != nil && (n.id.map { $0 == pointed } ?? (pointed == OrbitFacts.middle))
                let label = labels[n.id] ?? { let l = Label(scale); labels[n.id] = l; root.addSublayer(l.box); return l }()
                if isAnew || label.says != said || label.wide != n.wide || label.isLit != isLit {
                    dress(label, words, n.wide, isLit, isDark, scale, isUp)
                    (label.says, label.wide, label.isLit) = (said, n.wide, isLit)
                }
                if label.box.opacity != Float(n.alpha) { label.box.opacity = Float(n.alpha) }
                if label.more.opacity != Float(n.moreAlpha) { label.more.opacity = Float(n.moreAlpha) }
                label.box.position = CGPoint(x: n.at.x, y: isUp ? n.at.y : high - n.at.y - label.box.bounds.height)
            }
        }
    }

    private func dress(_ l: Label, _ words: (name: String, more: String), _ wide: Double, _ isLit: Bool, _ isDark: Bool, _ scale: CGFloat, _ isUp: Bool) {
        // Under the pointer the whole name is there, however long it is.
        let half = isLit ? max(wide, OrbitWords.width(words.name, OrbitWords.name) / 2) : wide, w = 2 * half + 16, h: CGFloat = words.more.isEmpty ? 21 : 37
        l.box.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        l.name.frame = CGRect(x: 6, y: isUp ? 2 : h - 19, width: w - 12, height: 17)
        l.more.frame = CGRect(x: 0, y: isUp ? 19 : 2, width: w, height: 16)
        (l.name.contentsScale, l.more.contentsScale) = (scale, scale)
        (l.name.string, l.more.string) = (words.name, words.more)
        let strong = isDark ? CubeInk.strong.dark : CubeInk.strong.light, mark = isDark ? CubeInk.mark.dark : [0.071, 0.192, 0.561]
        (l.name.foregroundColor, l.more.foregroundColor) = (color(strong), color(mark))
        l.box.backgroundColor = isLit ? CGColor(gray: 1, alpha: isDark ? 0.14 : 0.55) : nil
        l.box.zPosition = isLit ? 1 : 0
    }
    private func color(_ c: SIMD3<Float>) -> CGColor { CGColor(srgbRed: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1) }
    private func quietly(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
