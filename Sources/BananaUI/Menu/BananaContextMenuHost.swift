#if os(macOS)
import SwiftUI
import AppKit

/// In-window presentation keeps the glass sampling the calendar behind it.
/// A single host serves every event, reminder and timeline row, including
/// rows in lazy scroll views; it never inserts the menu into the row layout.
///
/// One object for the host's lifetime: a new closure in the environment on each
/// redraw would redraw every row that has a menu.
final class BananaMenuPresentation {
    let coordinateSpace = UUID()
    var open: (CGPoint?, Color, [BananaMenuSection]) -> Void = { _, _, _ in }
    var openDropdown: (CGRect, CGFloat, HorizontalAlignment, CGFloat, Color, [BananaMenuSection], @escaping () -> Void) -> Void = { _, _, _, _, _, _, _ in }
}

private struct BananaMenuPresentationKey: EnvironmentKey {
    static let defaultValue: BananaMenuPresentation? = nil
}

extension EnvironmentValues {
    var bananaMenuPresentation: BananaMenuPresentation? {
        get { self[BananaMenuPresentationKey.self] }
        set { self[BananaMenuPresentationKey.self] = newValue }
    }
}

private struct BananaContextMenuHost: ViewModifier {
    var enabled: Bool
    var onOpen: () -> Void
    @State private var presentation = BananaMenuPresentation()
    @State private var request: Request?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Request: Identifiable {
        enum Origin {
            case point(CGPoint?)
            case anchor(CGRect, HorizontalAlignment, CGFloat)
        }

        let id = UUID()
        let origin: Origin
        let width: CGFloat
        let accent: Color
        let sections: [BananaMenuSection]
        let onDismiss: () -> Void
    }

    func body(content: Content) -> some View {
        presentation.open = { point, accent, sections in
            present(origin: .point(point), width: BananaMenuMetrics.width, accent: accent, sections: sections, onDismiss: {})
        }
        presentation.openDropdown = { anchor, width, alignment, gap, accent, sections, onDismiss in
            present(origin: .anchor(anchor, alignment, gap), width: width, accent: accent, sections: sections, onDismiss: onDismiss)
        }
        return content
            .environment(\.bananaMenuPresentation, presentation)
            .coordinateSpace(name: presentation.coordinateSpace)
            .overlay {
                if enabled, let request {
                    GeometryReader { proxy in
                        let width = min(request.width, max(0, proxy.size.width - 16))
                        let height = BananaMenuSection.maximumHeight(for: request.sections)
                        let placement = resolvePlacement(for: request.origin, menuSize: CGSize(width: width, height: height),
                                                         containerSize: proxy.size)
                        ZStack(alignment: placement.alignment) {
                            BananaMenuBackdrop(onDismiss: dismiss)
                            BananaContextMenu(width: width, accent: request.accent,
                                              card: BananaMenuTheme.current.card(colorScheme)) {
                                BananaMenuSections(sections: request.sections, accent: request.accent,
                                                   card: BananaMenuTheme.current.card(colorScheme), close: dismiss)
                            }
                            .id(request.id)
                            .environment(\.bananaMenuBounds, BananaMenuBounds(height: proxy.size.height))
                            .padding(.leading, placement.leadingPadding)
                            .padding(.top, placement.opensUp ? 0 : placement.verticalPadding)
                            .padding(.bottom, placement.opensUp ? placement.verticalPadding : 0)
                            .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: placement.scaleAnchor)))
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .coordinateSpace(name: BananaMenuBounds.coordinateSpace)
                    }
                    .onExitCommand(perform: dismiss)
                }
            }
            .onChange(of: enabled) { enabled in
                if !enabled { dismiss() }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in dismiss() }
            .onDisappear { clearRequest() }
    }

    private func present(origin: Request.Origin, width: CGFloat, accent: Color,
                         sections: [BananaMenuSection], onDismiss: @escaping () -> Void) {
        guard enabled, sections.contains(where: { !$0.isEmpty }) else {
            onDismiss()
            return
        }
        let previousDismiss = request?.onDismiss
        onOpen()
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 1)) {
            request = Request(origin: origin, width: width, accent: accent, sections: sections, onDismiss: onDismiss)
        }
        previousDismiss?()
    }

    private func resolvePlacement(for origin: Request.Origin, menuSize: CGSize, containerSize: CGSize) -> BananaMenuPlacement {
        switch origin {
        case .point(let point):
            return BananaMenuPlacement.resolve(
                clickPoint: point ?? CGPoint(x: containerSize.width / 2, y: containerSize.height / 2),
                menuSize: menuSize, containerSize: containerSize
            )
        case .anchor(let rect, let alignment, let gap):
            return BananaMenuPlacement.resolve(
                anchor: rect, menuSize: menuSize, containerSize: containerSize,
                alignment: alignment, gap: gap
            )
        }
    }

    private func dismiss() {
        let onDismiss = request?.onDismiss
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { request = nil }
        onDismiss?()
    }

    private func clearRequest() {
        let onDismiss = request?.onDismiss
        request = nil
        onDismiss?()
    }
}

private struct BananaContextMenuSource: ViewModifier {
    let accent: Color
    let sections: () -> [BananaMenuSection]
    @Environment(\.bananaMenuPresentation) private var presentation
    @Environment(\.colorScheme) private var colorScheme
    /// Without a host, the row opens the same menu in a popover of its own.
    @State private var popoverSections: [BananaMenuSection]?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let presentation {
            content
                .overlay {
                    GeometryReader { proxy in
                        SecondaryClickCatcher { localPoint in
                            let frame = proxy.frame(in: .named(presentation.coordinateSpace))
                            presentation.open(CGPoint(x: frame.minX + localPoint.x, y: frame.minY + localPoint.y),
                                              accent, sections())
                        }
                    }
                }
                .accessibilityAction(named: Text(BananaMenuTheme.current.moreLabel)) {
                    presentation.open(nil, accent, sections())
                }
        } else {
            // A row hosted somewhere other than the calendar keeps its actions,
            // in the app's menu rather than the system's.
            content
                .overlay { SecondaryClickCatcher { _ in openPopover() } }
                .accessibilityAction(named: Text(BananaMenuTheme.current.moreLabel)) { openPopover() }
                .popover(isPresented: Binding(get: { popoverSections != nil }, set: { if !$0 { popoverSections = nil } }),
                         arrowEdge: .trailing) {
                    BananaContextMenu(accent: accent, card: BananaMenuTheme.current.card(colorScheme)) {
                        BananaMenuSections(sections: popoverSections ?? [], accent: accent,
                                           card: BananaMenuTheme.current.card(colorScheme)) { popoverSections = nil }
                    }
                    .padding(8)
                }
        }
    }

    private func openPopover() {
        let items = sections()
        guard items.contains(where: { !$0.isEmpty }) else { return }
        popoverSections = items
    }
}

public extension View {
    /// Put once around the content whose rows have menus.
    func bananaContextMenuHost(enabled: Bool = true, onOpen: @escaping () -> Void = {}) -> some View {
        modifier(BananaContextMenuHost(enabled: enabled, onOpen: onOpen))
    }

    func bananaContextMenu(accent: Color, actions: @escaping () -> [BananaMenuAction]) -> some View {
        bananaContextMenu(accent: accent, sections: { [.actions(actions())] })
    }

    func bananaContextMenu(accent: Color, sections: @escaping () -> [BananaMenuSection]) -> some View {
        modifier(BananaContextMenuSource(accent: accent, sections: sections))
    }
}
#endif
