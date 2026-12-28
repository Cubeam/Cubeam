import AppKit
import ChinniCore
import SwiftUI

/// Watches two fingers in the main window and goes one page back when they push it away, as a browser does.
/// The cube is pulled and thrown with the button held down, so the two never meet. Every scroll goes on to where it was meant for.
struct SwipeBack: NSViewRepresentable {
    let go: () -> Void
    func makeNSView(context: Context) -> Watcher { Watcher() }
    func updateNSView(_ view: Watcher, context: Context) { view.go = go }

    final class Watcher: NSView {
        var go: () -> Void = {}
        private var swipe = BackSwipe(), watch: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let watch { NSEvent.removeMonitor(watch) }
            watch = window == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                self?.follow(event)
                return event
            }
        }

        private func follow(_ e: NSEvent) {
            // A wheel has no fingers, and what rolls on after they are lifted is nobody's wish.
            guard let window, e.window === window, e.hasPreciseScrollingDeltas, e.momentumPhase.isEmpty else { return }
            if e.phase.contains(.began) { if isFree(e, in: window) { swipe.begin() } else { swipe.end() } }
            if swipe.move(e.scrollingDeltaX, e.scrollingDeltaY) { go() }
            if !e.phase.isDisjoint(with: [.ended, .cancelled]) { swipe.end() }
        }
        /// Whoever turned "Swipe between pages" off for the whole Mac does not want it here either.
        private func isFree(_ e: NSEvent, in window: NSWindow) -> Bool {
            NSEvent.isSwipeTrackingFromScrollEventsEnabled && NSEvent.pressedMouseButtons == 0 && window.attachedSheet == nil && !slides(window.contentView?.hitTest(e.locationInWindow))
        }
        /// What can itself be moved to the side keeps its scroll.
        private func slides(_ view: NSView?) -> Bool {
            var next = view?.enclosingScrollView
            while let scroll = next {
                if let all = scroll.documentView?.frame.width, all > scroll.contentView.bounds.width + 1 { return true }
                next = scroll.enclosingScrollView
            }
            return false
        }
    }
}
