#if os(macOS)
import SwiftUI
import AppKit

/// In-window presentation keeps the glass sampling the calendar behind it.
/// A single host serves every event, reminder and timeline row, including
/// rows in lazy scroll views; it never inserts the menu into the row layout.
///
/// One object for the host's lifetime: a new closure in the environment on each
/// redraw would redraw every row that has a menu.
private final class BananaMenuPresentation {
    let coordinateSpace = UUID()
    var open: (CGPoint?, Color, [BananaMenuSection]) -> Void = { _, _, _ in }
}

private struct BananaMenuPresentationKey: EnvironmentKey {
    static let defaultValue: BananaMenuPresentation? = nil
}

private extension EnvironmentValues {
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
        let id = UUID()
        let point: CGPoint?
        let accent: Color
        let sections: [BananaMenuSection]
    }

    func body(content: Content) -> some View {
        presentation.open = { point, accent, sections in
            guard enabled, sections.contains(where: { !$0.isEmpty }) else { return }
            onOpen()
            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.86)) {
                request = Request(point: point, accent: accent, sections: sections)
            }
        }
        return content
            .environment(\.bananaMenuPresentation, presentation)
            .coordinateSpace(name: presentation.coordinateSpace)
            .overlay {
                if enabled, let request {
                    GeometryReader { proxy in
                        let width = min(BananaMenuMetrics.width, max(0, proxy.size.width - 16))
                        let height = BananaMenuSection.maximumHeight(for: request.sections)
                        let placement = BananaMenuPlacement.resolve(
                            clickPoint: request.point ?? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2),
                            menuSize: CGSize(width: width, height: height), containerSize: proxy.size
                        )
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
            .onDisappear { request = nil }
    }

    private func dismiss() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { request = nil }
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
