import SwiftUI

/// One sheet of glass for every menu, with hairlines between its groups. A page
/// unfolds on a second sheet, from the row that opens it, while this one steps back.
public struct BananaContextMenu<Content: View>: View {
    var width = BananaMenuMetrics.width
    let accent: Color
    let card: Color
    let content: Content
    @State private var submenu: BananaSubmenu?
    @Environment(\.bananaMenuBounds) private var bounds
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(width: CGFloat = BananaMenuMetrics.width, accent: Color, card: Color, @ViewBuilder content: () -> Content) {
        self.width = width
        self.accent = accent
        self.card = card
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        VStack(alignment: .leading, spacing: 0, content: { content })
            .environment(\.bananaSubmenu, $submenu)
            .opacity(submenu == nil ? 1 : 0.45)
            .padding(BananaMenuMetrics.inset)
            .frame(width: width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            // Clear glass over a busy month or photo makes the names hard to read.
            .background(card.opacity(0.72), in: shape)
            .modifier(BananaMenuSurface(shape: shape, accent: accent, card: card))
            .contentShape(Rectangle())
            .accessibilityElement(children: .contain)
            .accessibilityHidden(submenu != nil)
            .scaleEffect(submenu == nil || reduceMotion ? 1 : 0.97)
            .overlayPreferenceValue(BananaSubmenuSourceKey.self) { sources in
                BananaSubmenuLayer(submenu: submenu, sources: sources, accent: accent, card: card) {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 1)) { submenu = nil }
                }
            }
            // Without a host's bounds, as in a popover, a taller page needs its room here.
            .frame(minHeight: bounds == nil ? submenu?.page.panelHeight : nil, alignment: .top)
    }
}

public enum BananaMenuMetrics {
    public static let width: CGFloat = 252
    public static let inset: CGFloat = 10
    public static let dividerHeight: CGFloat = 17
    #if os(iOS)
    public static let rowHeight: CGFloat = 44
    #else
    public static let rowHeight: CGFloat = 30
    #endif
}

public struct BananaMenuDivider: View {
    public init() {}

    public var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.09))
            .frame(height: 1)
            .padding(.horizontal, 8)
            .frame(height: BananaMenuMetrics.dividerHeight)
            .accessibilityHidden(true)
    }
}

public struct BananaMenuAction {
    public let title: String
    public let symbol: String
    public var value: String? = nil
    public var destructive = false
    public var enabled = true
    public let action: () -> Void

    public init(
        title: String, symbol: String, value: String? = nil, destructive: Bool = false, enabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.symbol = symbol
        self.value = value
        self.destructive = destructive
        self.enabled = enabled
        self.action = action
    }

}

/// Ordinary actions, then destructive ones below a hairline.
public struct BananaMenuActions: View {
    let actions: [BananaMenuAction]
    let accent: Color

    public static func height(for actions: [BananaMenuAction]) -> CGFloat {
        let destructive = actions.filter(\.destructive).count
        let divider = destructive > 0 && destructive < actions.count ? BananaMenuMetrics.dividerHeight : 0
        return CGFloat(actions.count) * BananaMenuMetrics.rowHeight + divider
    }

    public init(actions: [BananaMenuAction], accent: Color) {
        self.actions = actions
        self.accent = accent
    }

    public var body: some View {
        let destructive = actions.filter(\.destructive)
        let ordinary = actions.filter { !$0.destructive }
        rows(ordinary)
        if !ordinary.isEmpty, !destructive.isEmpty { BananaMenuDivider() }
        rows(destructive)
    }

    private func rows(_ items: [BananaMenuAction]) -> some View {
        ForEach(items.indices, id: \.self) { index in
            let item = items[index]
            BananaMenuRowButton(title: item.title, symbol: item.symbol, value: item.value, destructive: item.destructive,
                                accent: accent, action: item.action)
                .disabled(!item.enabled)
                .opacity(item.enabled ? 1 : 0.42)
        }
    }
}

/// One line of a menu: an icon or a colour dot, a name, and what it's set to.
public struct BananaMenuRowButton: View {
    let title: String
    var symbol: String? = nil
    var dot: Color? = nil
    var value: String? = nil
    var opensPage = false
    var isSelected = false
    var destructive = false
    let accent: Color
    let action: () -> Void

    public init(
        title: String, symbol: String? = nil, dot: Color? = nil, value: String? = nil,
        opensPage: Bool = false, isSelected: Bool = false, destructive: Bool = false, accent: Color,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.symbol = symbol
        self.dot = dot
        self.value = value
        self.opensPage = opensPage
        self.isSelected = isSelected
        self.destructive = destructive
        self.accent = accent
        self.action = action
    }

    public var body: some View {
        let tint = destructive ? BananaMenuTheme.current.destructive : accent
        Button(action: action) {
            HStack(spacing: 9) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 18)
                } else {
                    dotView.frame(width: 18)
                }
                Text(title)
                    .font(.bananaMenu(12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(destructive ? tint : Color.primary)
                    .lineLimit(1)
                    .layoutPriority(1)
                Spacer(minLength: 4)
                if let value {
                    if symbol != nil { dotView }
                    Text(value)
                        .font(.bananaMenu(11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if opensPage || isSelected {
                    Image(systemName: isSelected ? "checkmark" : "chevron.right")
                        .font(.system(size: isSelected ? 10.5 : 9, weight: .semibold))
                        .foregroundStyle(isSelected ? AnyShapeStyle(accent) : AnyShapeStyle(.tertiary))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: BananaMenuMetrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(BananaMenuRowStyle(tint: tint, reachesEdges: true))
        .bananaMenuFullWidth()
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var dotView: some View {
        if let dot { Circle().fill(dot).frame(width: 8, height: 8) }
    }
}

public struct BananaMenuSectionHeader: View {
    let title: String

    public init(title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
            .font(.bananaMenu(11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 3)
            .padding(.bottom, 6)
    }
}

public struct BananaMenuOption: View {
    let title: String
    var symbol: String? = nil
    var selected = false
    var enabled = true
    let accent: Color
    let action: () -> Void

    public init(
        title: String, symbol: String? = nil, selected: Bool = false, enabled: Bool = true, accent: Color,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.symbol = symbol
        self.selected = selected
        self.enabled = enabled
        self.accent = accent
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: selected ? "checkmark" : (symbol ?? "checkmark"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .opacity(selected || symbol != nil ? 1 : 0)
                    .frame(width: 18, height: 14)
                Text(title)
                    .font(.bananaMenu(12, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? accent : Color.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(BananaMenuRowStyle(tint: accent, reachesEdges: true))
        .bananaMenuFullWidth()
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.42)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension View {
    /// Lets a row, or a list of them, reach past the menu's inset to its edges.
    func bananaMenuFullWidth() -> some View { padding(.horizontal, -BananaMenuMetrics.inset) }
}

/// A rounded accent highlight on hover or press.
struct BananaMenuRowStyle: ButtonStyle {
    let tint: Color
    /// Takes clicks past the highlight, up to the menu's edges. Goes with `bananaMenuFullWidth`.
    var reachesEdges = false
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.16 : isHovered ? 0.09 : 0))
            }
            .padding(.horizontal, reachesEdges ? BananaMenuMetrics.inset : 0)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.1), value: isHovered)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
            .onHover { isHovered = $0 }
    }
}

/// Liquid Glass on OS 26, and a plain card with a shadow before it.
struct BananaMenuSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let accent: Color
    let card: Color
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if #available(macOS 26.0, iOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(card, in: shape)
                .overlay {
                    shape.strokeBorder(accent.opacity(colorScheme == .dark ? 0.18 : 0.12), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.38 : 0.12), radius: 14, y: 5)
        }
    }
}
