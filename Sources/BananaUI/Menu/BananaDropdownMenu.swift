import SwiftUI

/// A button that opens a `BananaContextMenu` anchored below (or above) its label.
/// Inside a `.bananaContextMenuHost()`, it renders in the window's glass overlay;
/// otherwise (and on iOS) it falls back to a popover with the same menu.
public struct BananaDropdownMenu<Label: View>: View {
    let accent: Color
    var width: CGFloat = BananaMenuMetrics.width
    var alignment: HorizontalAlignment = .leading
    var gap: CGFloat = 6
    let sections: () -> [BananaMenuSection]
    let label: (Bool) -> Label

    @State private var isOpen = false
    @State private var popoverSections: [BananaMenuSection]?
    @State private var frameBox = FrameBox()
    @Environment(\.colorScheme) private var colorScheme
    #if os(macOS)
    @Environment(\.bananaMenuPresentation) private var presentation
    #endif

    private final class FrameBox {
        var rect: CGRect = .zero
    }

    public init(
        accent: Color,
        width: CGFloat = BananaMenuMetrics.width,
        alignment: HorizontalAlignment = .leading,
        gap: CGFloat = 6,
        sections: @escaping () -> [BananaMenuSection],
        @ViewBuilder label: @escaping (Bool) -> Label
    ) {
        self.accent = accent
        self.width = width
        self.alignment = alignment
        self.gap = gap
        self.sections = sections
        self.label = label
    }

    public init(
        accent: Color,
        width: CGFloat = BananaMenuMetrics.width,
        alignment: HorizontalAlignment = .leading,
        gap: CGFloat = 6,
        sections: @escaping () -> [BananaMenuSection],
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.init(accent: accent, width: width, alignment: alignment, gap: gap, sections: sections, label: { _ in label() })
    }

    public var body: some View {
        #if os(macOS)
        if let presentation {
            Button(action: { openInHost(presentation) }) {
                label(isOpen)
            }
            .buttonStyle(.plain)
            .background {
                GeometryReader { proxy in
                    let _ = (frameBox.rect = proxy.frame(in: .named(presentation.coordinateSpace)))
                    Color.clear
                }
            }
        } else {
            popoverButton
        }
        #else
        popoverButton
        #endif
    }

    private var popoverButton: some View {
        Button(action: openPopover) {
            label(popoverSections != nil)
        }
        .buttonStyle(.plain)
        .popover(isPresented: Binding(get: { popoverSections != nil }, set: { if !$0 { popoverSections = nil } }),
                 arrowEdge: .bottom) {
            BananaContextMenu(width: width, accent: accent, card: BananaMenuTheme.current.card(colorScheme)) {
                BananaMenuSections(sections: popoverSections ?? [], accent: accent,
                                   card: BananaMenuTheme.current.card(colorScheme)) { popoverSections = nil }
            }
            .padding(8)
        }
    }

    #if os(macOS)
    private func openInHost(_ presentation: BananaMenuPresentation) {
        let items = sections()
        guard items.contains(where: { !$0.isEmpty }) else { return }
        isOpen = true
        presentation.openDropdown(frameBox.rect, width, alignment, gap, accent, items) {
            isOpen = false
        }
    }
    #endif

    private func openPopover() {
        let items = sections()
        guard items.contains(where: { !$0.isEmpty }) else { return }
        popoverSections = items
    }
}
