import AppKit
import CubeamCore
import SwiftUI

/// Which devices have already been spoken of, so that each is told of once and again only after it has been charged.
struct ChargeWatch {
    private(set) var told: Set<String>
    init(told: some Sequence<String> = []) { self.told = Set(told) }

    /// The one to speak of now, if any. Two at once: the emptier one first, the other at the next look.
    mutating func next(_ all: [Gadget]) -> Gadget? {
        // One that is away says nothing about its charge.
        for g in all where told.contains(g.id) && g.isConnected && (g.isFed || (g.charge ?? 0) > 30) { told.remove(g.id) }
        guard let g = all.filter({ $0.isGoingOut && !told.contains($0.id) }).min(by: { ($0.charge ?? 0, $0.id) < ($1.charge ?? 0, $1.id) }) else { return nil }
        told.insert(g.id)
        return g
    }
}

/// One line under the icon that a mouse or headphones are about to run out. It takes neither the keyboard nor the front, and goes by itself.
final class ChargePanel: NSPanel {
    static let size = NSSize(width: 300, height: 64), life = 9.0

    init(_ gadget: Gadget, open: @escaping @MainActor () -> Void) {
        super.init(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        appearance = LookChoice.current.appearance
        let view = BarView(rootView: AnyView(ChargeCard(gadget: gadget, open: open)))
        view.sizingOptions = []
        contentView = view
        setAccessibilityTitle("Cubeam")
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func appear(under corner: NSPoint) {
        setFrameOrigin(NSPoint(x: corner.x, y: corner.y - frame.height))
        alphaValue = 0
        orderFrontRegardless()
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        NSAnimationContext.runAnimationGroup { c in c.duration = calm ? 0 : 0.2; animator().alphaValue = 1 }
    }
    func vanish() {
        NSAnimationContext.runAnimationGroup { c in c.duration = 0.12; animator().alphaValue = 0 } completionHandler: { MainActor.assumeIsolated { self.orderOut(nil); self.contentView = nil } }
    }
}

struct ChargeCard: View {
    let gadget: Gadget
    let open: @MainActor () -> Void
    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                DeviceSign(name: DeviceSigns.of(gadget), box: 24).foregroundStyle(Ink.lowText)
                VStack(alignment: .leading, spacing: 0) {
                    Text(tr("\(BarText.short(gadget)) zaryadi tugayapti")).font(.panelStrong).paint(.text).line()
                    Text(tr("\(gadget.charge ?? 0)% qoldi")).font(.panelText).paint(.soft).line()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18).frame(width: ChargePanel.size.width, height: ChargePanel.size.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).modifier(PanelGround())
    }
}
