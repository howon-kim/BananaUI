import SwiftUI
#if os(macOS)
import AppKit
#endif

/// Passes every event through except a right-click or Control-click, which
/// it claims (reporting the local SwiftUI point), so widgets keep their normal
/// clicks, scrolling and hovering. iOS edits widgets from the board instead.
public struct SecondaryClickCatcher: View {
    let action: (CGPoint) -> Void

    public init(action: @escaping (CGPoint) -> Void) {
        self.action = action
    }

    public var body: some View {
        #if os(macOS)
        SecondaryClickCatcherMac(action: action)
        #else
        Color.clear.allowsHitTesting(false)
        #endif
    }
}

#if os(macOS)
private struct SecondaryClickCatcherMac: NSViewRepresentable {
    let action: (CGPoint) -> Void

    func makeNSView(context: Context) -> SecondaryClickTarget {
        let view = SecondaryClickTarget()
        view.action = action
        return view
    }

    func updateNSView(_ view: SecondaryClickTarget, context: Context) { view.action = action }
}

/// One local monitor serves all visible menu sources. It uses the event itself,
/// not NSApplication.currentEvent (which can be nil during event dispatch).
/// The window hit-test probe guarantees that a covered row never opens a menu.
@MainActor
final class SecondaryClickRouter {
    static let shared = SecondaryClickRouter()
    private let targets = NSHashTable<SecondaryClickTarget>.weakObjects()
    private let backdrops = NSHashTable<MenuDismissTarget>.weakObjects()
    private var monitor: Any?
    private var isRouting = false
    private(set) var isRoutingSecondary = false

    static func isSecondaryEvent(_ event: NSEvent?) -> Bool {
        guard let event else { return false }
        return event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
    }

    func register(_ target: SecondaryClickTarget) {
        targets.add(target)
        startMonitor()
    }

    func register(_ backdrop: MenuDismissTarget) {
        backdrops.add(backdrop)
        startMonitor()
    }

    private func startMonitor() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
            guard let self else { return event }
            return self.route(event, in: event.window) ? nil : event
        }
    }

    func unregister(_ target: SecondaryClickTarget) {
        targets.remove(target)
        stopMonitorIfIdle()
    }

    func unregister(_ backdrop: MenuDismissTarget) {
        backdrops.remove(backdrop)
        stopMonitorIfIdle()
    }

    private func stopMonitorIfIdle() {
        if targets.allObjects.isEmpty, backdrops.allObjects.isEmpty, let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    @discardableResult
    func route(_ event: NSEvent, in window: NSWindow?) -> Bool {
        guard let window, !isRouting,
              event.type == .leftMouseDown || event.type == .rightMouseDown else { return false }
        isRouting = true
        isRoutingSecondary = Self.isSecondaryEvent(event)
        defer {
            isRouting = false
            isRoutingSecondary = false
        }
        if isRoutingSecondary {
            for target in targets.allObjects where target.window === window && target.isTopmost(at: event.locationInWindow) {
                target.open(with: event)
                return true
            }
        }
        // No secondary target was hit (or this is a primary click).
        // Close only the topmost backdrop; a click on a menu button proceeds
        // normally to SwiftUI, and a covered backdrop cannot steal the event.
        isRoutingSecondary = false
        for backdrop in backdrops.allObjects where backdrop.window === window && backdrop.isTopmost(at: event.locationInWindow) {
            backdrop.onDismiss()
            return true
        }
        return false
    }
}

final class SecondaryClickTarget: PointerProbeView {
    var action: (CGPoint) -> Void = { _ in }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            SecondaryClickRouter.shared.unregister(self)
        } else {
            SecondaryClickRouter.shared.register(self)
        }
    }

    func open(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        action(CGPoint(x: local.x, y: isFlipped ? local.y : bounds.height - local.y))
    }
}
#endif

/// Dismisses an open custom menu on primary click outside the card, while
/// letting right-clicks and Control-clicks pass straight through to any widget's
/// `SecondaryClickCatcher` underneath (or to the panel background to close).
public struct BananaMenuBackdrop: View {
    let onDismiss: () -> Void

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    public var body: some View {
        #if os(macOS)
        BananaMenuBackdropMac(onDismiss: onDismiss)
        #else
        Color.clear.contentShape(Rectangle()).onTapGesture(perform: onDismiss)
        #endif
    }
}

#if os(macOS)
private struct BananaMenuBackdropMac: NSViewRepresentable {
    let onDismiss: () -> Void

    func makeNSView(context: Context) -> MenuDismissTarget {
        let view = MenuDismissTarget()
        view.onDismiss = onDismiss
        return view
    }
    func updateNSView(_ view: MenuDismissTarget, context: Context) { view.onDismiss = onDismiss }
}

final class MenuDismissTarget: PointerProbeView {
    var onDismiss: () -> Void = {}

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            SecondaryClickRouter.shared.unregister(self)
        } else {
            SecondaryClickRouter.shared.register(self)
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // The own probe must see the backdrop, but during a secondary target
        // lookup it is transparent so another row can open its own menu.
        if let hit = super.hitTest(point) { return hit }
        guard !SecondaryClickRouter.shared.isRoutingSecondary,
              !SecondaryClickRouter.isSecondaryEvent(NSApp.currentEvent),
              !isHidden, let superview,
              bounds.contains(convert(point, from: superview)) else { return nil }
        return self
    }

    override func mouseDown(with event: NSEvent) { onDismiss() }
    override func menu(for event: NSEvent) -> NSMenu? { nil }
}
#endif

#if os(macOS)
/// Event monitors ignore hit testing, so on their own they also react under a
/// modal or menu that covers their view. This asks the window's own hit test.
class PointerProbeView: NSView {
    private var isProbing = false

    /// Invisible to clicks, drags and scrolls; only the probe can find it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isProbing, !isHidden, let superview else { return nil }
        return bounds.contains(convert(point, from: superview)) ? self : nil
    }

    func isTopmost(at locationInWindow: NSPoint) -> Bool {
        guard let contentView = window?.contentView, !isHiddenOrHasHiddenAncestor,
              visibleRect.contains(convert(locationInWindow, from: nil)) else { return false }
        isProbing = true
        defer { isProbing = false }
        let point = contentView.superview?.convert(locationInWindow, from: nil) ?? locationInWindow
        return contentView.hitTest(point) === self
    }
}
#endif
