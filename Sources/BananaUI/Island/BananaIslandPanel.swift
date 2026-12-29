#if os(macOS)
import AppKit
import SwiftUI

/// Whether an island is open. The panel changes it; views follow it.
@MainActor
public final class BananaIslandState: ObservableObject {
    @Published public internal(set) var isExpanded = false
    public nonisolated init() {}
}

/// The window an island lives in, one per display. It never takes focus and stays
/// above the menu bar on every space.
@MainActor
open class BananaIslandPanel: NSPanel {
    public let state = BananaIslandState()
    /// What is on screen now.
    public private(set) var geometry: BananaIslandGeometry?
    /// The top center of the display it belongs to.
    private var anchor = NSPoint.zero
    private var isPresented = false
    private var animationID = UUID()
    private var collapseTask: Task<Void, Never>?

    public init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        animationBehavior = .none
        isMovable = false
    }

    override open var canBecomeKey: Bool { false }
    override open var canBecomeMain: Bool { false }

    /// Liquid Glass renders its subdued (heavily frosted) variant in any window
    /// without key appearance. The island never takes key focus, so claim key
    /// appearance to keep `.clear` glass crisp and refracting over other apps.
    /// Not in the public SDK headers; if AppKit stops consulting it, the island
    /// simply falls back to the frosted look.
    @objc func hasKeyAppearance() -> Bool { true }

    /// Shows a `BananaIslandView` at the top of a display, or replaces the one showing
    /// and keeps it open or closed. `swiped` gets +1 or -1 for a two-finger swipe left or right.
    public func present(_ rootView: some View, geometry: BananaIslandGeometry, on screen: NSScreen,
                        motion: BananaIslandMotion = .quick, swiped: ((Int) -> Void)? = nil) {
        collapseTask?.cancel()
        animationID = UUID()
        self.geometry = geometry
        anchor = NSPoint(x: screen.frame.midX, y: screen.frame.maxY)
        let expanded = state.isExpanded
        let frame = frame(expanded: expanded)
        setFrame(frame, display: false)
        let surface = BananaIslandSurface(
            frame: NSRect(origin: .zero, size: frame.size), rootView: rootView, canvas: geometry.canvas,
            visible: geometry.size(expanded: expanded), cornerRadius: geometry.radius(expanded: expanded), motion: motion)
        surface.swiped = swiped
        contentView = surface
        display()
        isPresented = true
        orderFrontRegardless()
    }

    /// Closes at once. The next `present` starts at rest.
    public func hide() {
        isPresented = false
        collapseTask?.cancel()
        animationID = UUID()
        orderOut(nil)
        state.isExpanded = false
    }

    /// What `BananaIslandView` asks for as the pointer comes and goes. Closing waits
    /// a moment, so crossing the moving edge never reverses the animation repeatedly.
    public func requestExpansion(_ expanded: Bool, animated: Bool) {
        collapseTask?.cancel()
        if expanded || !animated {
            setExpanded(expanded, animated: animated)
        } else {
            collapseTask = Task { @MainActor [weak self] in
                do { try await Task.sleep(for: BananaIslandMetrics.collapseDelay) } catch { return }
                self?.setExpanded(false, animated: true)
            }
        }
    }

    private func setExpanded(_ expanded: Bool, animated: Bool) {
        guard isPresented, state.isExpanded != expanded, let geometry,
              let surface = contentView as? BananaIslandSurface else { return }
        let animationID = UUID()
        self.animationID = animationID
        // The window grows before the reveal and shrinks after the close, so only the mask animates.
        if expanded || !animated { setFrame(frame(expanded: expanded), display: true) }
        state.isExpanded = expanded
        surface.setVisible(geometry.size(expanded: expanded), cornerRadius: geometry.radius(expanded: expanded),
                           animated: animated) { [weak self] in
            guard let self, self.isPresented, self.animationID == animationID, !self.state.isExpanded else { return }
            self.setFrame(self.frame(expanded: false), display: true)
        }
    }

    private func frame(expanded: Bool) -> NSRect {
        let size = geometry?.size(expanded: expanded) ?? .zero
        return NSRect(x: anchor.x - size.width / 2, y: anchor.y - size.height, width: size.width, height: size.height)
    }
}

/// Hosts an island at a fixed size and reveals part of it through a mask, so
/// opening and closing only animates the mask: the content never resizes while
/// the window grows before an opening or shrinks after a close.
@MainActor
final class BananaIslandSurface: NSView {
    private let host: NSView
    private let shape = CALayer()
    private let canvas: CGSize
    private let motion: BananaIslandMotion
    private var visible: CGSize
    private var radius: CGFloat
    var swiped: ((Int) -> Void)?
    private var swipe: CGFloat = 0
    private var swipeUsed = false

    init(frame: NSRect, rootView: some View, canvas: CGSize, visible: CGSize, cornerRadius: CGFloat, motion: BananaIslandMotion) {
        let host = NSHostingView(rootView: rootView)
        host.sizingOptions = []
        self.host = host
        self.canvas = canvas
        self.motion = motion
        self.visible = visible
        radius = cornerRadius
        super.init(frame: frame)
        wantsLayer = true
        addSubview(host)
        shape.backgroundColor = NSColor.black.cgColor
        shape.cornerCurve = .continuous
        layer?.mask = shape
        place()
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { false }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        place()
    }

    /// Keeps the content centered under the top edge and the mask on the visible part.
    private func place() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        host.frame = NSRect(x: (bounds.width - canvas.width) / 2,
                            y: bounds.height + BananaIslandMetrics.bezelOverflow - canvas.height,
                            width: canvas.width, height: canvas.height)
        shape.frame = maskRect(visible)
        shape.cornerRadius = radius
        CATransaction.commit()
    }

    /// Centered at the top; it extends above the window so only the bottom corners show.
    private func maskRect(_ size: CGSize) -> CGRect {
        CGRect(x: (bounds.width - size.width) / 2, y: bounds.height - size.height,
               width: size.width, height: size.height + BananaIslandMetrics.bezelOverflow)
    }

    /// Opening drops down on a spring; closing tucks back quickly. Each starts
    /// from what is on screen, so a reversal midway never jumps.
    func setVisible(_ size: CGSize, cornerRadius: CGFloat, animated: Bool, completion: @escaping () -> Void) {
        let opening = size.width * size.height > visible.width * visible.height
        // Only the size on screen carries over: the window may have just grown,
        // and the last rendered position still sits in its old coordinates.
        let shown = shape.presentation() ?? shape
        let start = maskRect(CGSize(width: shown.bounds.width,
                                    height: shown.bounds.height - BananaIslandMetrics.bezelOverflow))
        let from = (width: start.width, height: start.height, x: start.midX, y: start.midY, radius: shown.cornerRadius)
        visible = size
        radius = cornerRadius
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock(completion)
        shape.removeAllAnimations()
        shape.frame = maskRect(size)
        shape.cornerRadius = cornerRadius
        if animated {
            let changes: [(key: String, from: CGFloat, to: CGFloat, horizontal: Bool)] = [
                ("bounds.size.width", from.width, shape.bounds.width, true),
                ("position.x", from.x, shape.position.x, true),
                ("bounds.size.height", from.height, shape.bounds.height, false),
                ("position.y", from.y, shape.position.y, false),
                ("cornerRadius", from.radius, cornerRadius, false),
            ]
            for change in changes where change.from != change.to {
                let animation: CABasicAnimation
                if opening {
                    // Nearly critically damped: it settles without overshooting
                    // the window, which would clip the outline flat.
                    let values = change.horizontal ? motion.widthSpring : motion.heightSpring
                    let spring = CASpringAnimation(keyPath: change.key)
                    spring.mass = 1
                    spring.stiffness = values.stiffness
                    spring.damping = values.damping
                    spring.duration = spring.settlingDuration
                    if !change.horizontal {
                        spring.beginTime = CACurrentMediaTime() + motion.heightDelay
                        spring.fillMode = .backwards
                    }
                    animation = spring
                } else {
                    animation = CABasicAnimation(keyPath: change.key)
                    animation.duration = change.horizontal ? 0.26 : 0.22
                    animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0, 0.2, 1)
                }
                animation.fromValue = change.from
                animation.toValue = change.to
                shape.add(animation, forKey: change.key)
            }
        }
        CATransaction.commit()
    }

    /// One step per trackpad swipe; momentum and mouse wheels are ignored.
    override func scrollWheel(with event: NSEvent) {
        guard let swiped else { return super.scrollWheel(with: event) }
        guard event.hasPreciseScrollingDeltas, event.momentumPhase.isEmpty else { return }
        if event.phase.contains(.began) { swipe = 0; swipeUsed = false }
        guard !swipeUsed, abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) else { return }
        swipe += event.scrollingDeltaX
        if abs(swipe) > 36 {
            swipeUsed = true
            swiped(swipe < 0 ? 1 : -1)
        }
    }
}
#endif
