#if os(macOS)
import AppKit
import SwiftUI

/// Hover for controls in a panel that never becomes key, where SwiftUI's `onHover`
/// can stay silent. It ignores anything drawn on top, so use it only where nothing
/// covers the control. Unlike the island's own tracker it decides the initial state
/// after layout, so freshly shown controls don't all start "hovered".
public struct BananaHoverTracker: NSViewRepresentable {
    private let changed: (Bool) -> Void

    public init(_ changed: @escaping (Bool) -> Void) { self.changed = changed }

    public func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.changed = changed
        return view
    }

    public func updateNSView(_ nsView: TrackingView, context: Context) { nsView.changed = changed }

    public final class TrackingView: NSView {
        var changed: (Bool) -> Void = { _ in }
        private var area: NSTrackingArea?
        private var isInside = false

        override public func hitTest(_ point: NSPoint) -> NSView? { nil }

        override public func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area { removeTrackingArea(area) }
            let area = NSTrackingArea(rect: .zero,
                                      options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited, .mouseMoved],
                                      owner: self, userInfo: nil)
            addTrackingArea(area)
            self.area = area
            DispatchQueue.main.async { [weak self] in self?.syncWithPointer() }
        }

        private func syncWithPointer() {
            guard let window, !bounds.isEmpty else { return set(false) }
            let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
            set(bounds.contains(point))
        }

        private func set(_ inside: Bool) {
            guard inside != isInside else { return }
            isInside = inside
            changed(inside)
        }

        override public func mouseEntered(with event: NSEvent) { set(true) }
        override public func mouseExited(with event: NSEvent) { set(false) }
        override public func mouseMoved(with event: NSEvent) { syncWithPointer() }
    }
}

/// Track non-key panels on every display, including while another app is active.
struct BananaIslandHoverTracker: NSViewRepresentable {
    let changed: (Bool) -> Void

    func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.changed = changed
        return view
    }

    func updateNSView(_ nsView: TrackingView, context: Context) {
        nsView.changed = changed
    }

    final class TrackingView: NSView {
        var changed: (Bool) -> Void = { _ in }
        private var area: NSTrackingArea?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area { removeTrackingArea(area) }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited, .enabledDuringMouseDrag],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            self.area = area
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // A newly presented panel may already be underneath the pointer.
            DispatchQueue.main.async { [weak self] in
                guard let self, let window = self.window else { return }
                let point = self.convert(window.mouseLocationOutsideOfEventStream, from: nil)
                self.changed(self.visibleRect.contains(point))
            }
        }

        override func mouseEntered(with event: NSEvent) { changed(true) }
        override func mouseExited(with event: NSEvent) { changed(false) }
    }
}
#endif
