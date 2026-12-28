import SwiftUI

/// The page a menu has open, and the row it opened from.
struct BananaSubmenu {
    let source: String
    let symbol: String?
    let page: BananaMenuPage
    /// Closes the whole menu.
    let close: () -> Void
}

/// Where a host's menu may draw, so a submenu can leave its menu but not the window.
struct BananaMenuBounds {
    /// Named on the area the menu may draw in, which holds the menu itself.
    static let coordinateSpace = "BananaMenuBounds"
    let height: CGFloat
    var margin: CGFloat = 8
}

public extension View {
    /// Put on the area a menu sits in when an app shows it without
    /// `bananaContextMenuHost`, such as in a window of its own. Submenus then
    /// unfold anywhere in that area instead of staying over their menu.
    func bananaMenuBounds(margin: CGFloat = 8) -> some View {
        GeometryReader { proxy in
            environment(\.bananaMenuBounds, BananaMenuBounds(height: proxy.size.height, margin: margin))
                .frame(width: proxy.size.width, height: proxy.size.height)
                .coordinateSpace(name: BananaMenuBounds.coordinateSpace)
        }
    }
}

private struct BananaSubmenuKey: EnvironmentKey {
    static let defaultValue: Binding<BananaSubmenu?>? = nil
}

private struct BananaMenuBoundsKey: EnvironmentKey {
    static let defaultValue: BananaMenuBounds? = nil
}

extension EnvironmentValues {
    /// Provided by `BananaContextMenu`, which draws the submenu above its own glass.
    var bananaSubmenu: Binding<BananaSubmenu?>? {
        get { self[BananaSubmenuKey.self] }
        set { self[BananaSubmenuKey.self] = newValue }
    }

    var bananaMenuBounds: BananaMenuBounds? {
        get { self[BananaMenuBoundsKey.self] }
        set { self[BananaMenuBoundsKey.self] = newValue }
    }
}

struct BananaSubmenuSourceKey: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Marks a row a submenu can open from.
    func bananaSubmenuSource(_ id: String) -> some View {
        anchorPreference(key: BananaSubmenuSourceKey.self, value: .bounds) { [id: $0] }
    }
}

enum BananaSubmenuMetrics {
    static let collapsedHeight = BananaMenuMetrics.rowHeight + BananaMenuMetrics.inset * 2

    /// The panel's top in its menu's coordinates: its title covers the row it
    /// opened from, unless the panel has to move up to fit.
    static func top(rowMidY: CGFloat, height: CGFloat, allowed: ClosedRange<CGFloat>) -> CGFloat {
        max(allowed.lowerBound, min(rowMidY - collapsedHeight / 2, allowed.upperBound - height))
    }

    static func allowed(menuTop: CGFloat, menuHeight: CGFloat, panelHeight: CGFloat,
                        bounds: BananaMenuBounds?) -> ClosedRange<CGFloat> {
        guard let bounds else { return 0...max(menuHeight, panelHeight) }
        let top = bounds.margin - menuTop
        return top...max(top, bounds.height - bounds.margin - menuTop)
    }
}

/// The open submenu, over a menu of the same size as this view.
struct BananaSubmenuLayer: View {
    let submenu: BananaSubmenu?
    let sources: [String: Anchor<CGRect>]
    let accent: Color
    let card: Color
    let back: () -> Void
    @Environment(\.bananaMenuBounds) private var bounds

    var body: some View {
        GeometryReader { proxy in
            let menuTop = bounds == nil ? 0 : proxy.frame(in: .named(BananaMenuBounds.coordinateSpace)).minY
            if submenu != nil {
                Button(action: back) { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHidden(true)
                    // Gone at once, so the row under the pointer lights up while the page still folds.
                    .transition(.identity)
            }
            if let submenu, let source = sources[submenu.source] {
                let rowMidY = proxy[source].midY
                let panel = { (progress: CGFloat) in
                    BananaSubmenuPanel(progress: progress, submenu: submenu, accent: accent, card: card, back: back) { height in
                        BananaSubmenuMetrics.top(rowMidY: rowMidY, height: height, allowed: BananaSubmenuMetrics.allowed(
                            menuTop: menuTop, menuHeight: proxy.size.height, panelHeight: height, bounds: bounds))
                    }
                }
                submenu.page.content(accent, submenu.close)
                    .transition(.modifier(active: panel(0), identity: panel(1)))
                    .id(submenu.source)
            }
        }
    }
}

/// A second sheet of glass that unfolds from a row: at 0 it is only the row,
/// now a title; at 1 it shows the whole page.
private struct BananaSubmenuPanel: ViewModifier, Animatable {
    var progress: CGFloat
    let submenu: BananaSubmenu
    let accent: Color
    let card: Color
    let back: () -> Void
    let top: (CGFloat) -> CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let shown = min(1, max(0, progress))
        BananaSubmenuPosition(top: top) {
            BananaUnfoldLayout(progress: progress) {
                VStack(alignment: .leading, spacing: 0) {
                    title
                    Group {
                        BananaMenuDivider()
                        content
                    }
                    .opacity(shown)
                }
                .padding(BananaMenuMetrics.inset)
            }
            .clipShape(shape)
            // Solid while it is only a title, so the row underneath doesn't glow through the glass.
            .background(card.opacity(max(0.72, 1 - shown * 0.56)), in: shape)
            .modifier(BananaMenuSurface(shape: shape, accent: accent, card: card))
            .contentShape(shape)
            // Brief: at 0 this looks like the row already, and glass changes colour as it fades.
            .opacity(min(1, shown * 8))
            // Folding hands the pointer back before the row shows again; otherwise its
            // highlight comes on late and reads as a flicker.
            .allowsHitTesting(progress > 0.5)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }

    private var title: some View {
        Button(action: back) {
            HStack(spacing: 9) {
                if let symbol = submenu.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(accent)
                        .frame(width: 18)
                }
                // From the row's weight to a title's, and back to the row's as it folds.
                Text(submenu.page.title)
                    .font(.bananaMenu(12.5, weight: .semibold))
                    .lineLimit(1)
                    .opacity(progress)
                    .overlay(alignment: .leading) {
                        Text(submenu.page.title)
                            .font(.bananaMenu(12.5, weight: .medium))
                            .lineLimit(1)
                            .opacity(1 - progress)
                            .accessibilityHidden(true)
                    }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(90 * progress))
            }
            .padding(.horizontal, 8 + BananaMenuMetrics.inset)
            .frame(height: BananaMenuMetrics.rowHeight)
            .contentShape(Rectangle())
        }
        // It sits under the pointer as it appears, where a highlight reads as a flash.
        .buttonStyle(BananaSubmenuTitleStyle())
        .bananaMenuFullWidth()
        .accessibilityHint(BananaMenuTheme.current.backLabel)
    }
}

/// Shows no press: the plain style dims the title for a moment as it folds.
private struct BananaSubmenuTitleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// Takes the menu's size and lets the panel reach past it, so the menu stays put.
private struct BananaSubmenuPosition: Layout {
    let top: (CGFloat) -> CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = ProposedViewSize(width: bounds.width, height: nil)
        guard let panel = subviews.first else { return }
        panel.place(at: CGPoint(x: bounds.minX, y: bounds.minY + top(panel.sizeThatFits(width).height)), proposal: width)
    }
}

/// Grows from the title's height to the content's, keeping the content's top in place.
private struct BananaUnfoldLayout: Layout {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let full = subviews.first?.sizeThatFits(.init(width: proposal.width, height: nil)) else { return .zero }
        let start = BananaSubmenuMetrics.collapsedHeight
        return CGSize(width: proposal.width ?? full.width, height: max(0, start + (full.height - start) * progress))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: .init(width: bounds.width, height: nil))
    }
}
