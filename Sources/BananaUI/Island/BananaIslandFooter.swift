#if os(macOS)
import SwiftUI

/// The buttons at the bottom of a card. The primary one takes the free width;
/// the others show an icon and name themselves while hovered, since tooltips
/// don't appear on the non-key island.
///
/// Buttons must not slide out from under the pointer on the way to them. So one
/// name gives way to the next only once the next button is reached, and every
/// open button is equally wide, which keeps the row's other edges where they are.
public struct BananaIslandFooter: View {
    private let buttons: [BananaIslandButton]
    /// The secondary button showing its name.
    @State private var openID: String?

    public init(_ buttons: [BananaIslandButton]) { self.buttons = buttons }

    public var body: some View {
        let names = buttons.filter { $0.role == .secondary }.map(\.title)
        HStack(spacing: 8) {
            ForEach(buttons) { button in
                Button(action: button.action) { Image(systemName: button.symbol) }
                    .buttonStyle(BananaIslandButtonStyle(
                        title: button.title, names: names, isPrimary: button.role == .primary,
                        isOpen: openID == button.id,
                        entered: { openID = button.role == .primary ? nil : button.id }
                    ))
                    .help(button.help ?? button.title)
                    .accessibilityLabel(button.help ?? button.title)
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: openID)
        // Leaving a button keeps its name, so crossing the gap moves nothing; leaving the row closes it.
        .background { BananaHoverTracker { if !$0 { openID = nil } } }
    }
}

public struct BananaIslandButton: Identifiable {
    public enum Role { case primary, secondary }
    /// The primary one stays the same button when play turns into pause.
    public var id: String { role == .primary ? "primary" : symbol }
    let title: String
    let symbol: String
    let role: Role
    let help: String?
    let action: () -> Void

    /// `help` is spoken and shown in the tooltip when it says more than the title.
    public init(title: String, symbol: String, role: Role = .secondary, help: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.role = role
        self.help = help
        self.action = action
    }
}

private struct BananaIslandButtonStyle: ButtonStyle {
    let title: String
    let names: [String]
    let isPrimary: Bool
    let isOpen: Bool
    let entered: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        BananaIslandButtonBody(configuration: configuration, title: title, names: names,
                               isPrimary: isPrimary, isOpen: isOpen, entered: entered)
    }
}

/// Hover state lives in a real view; ButtonStyle itself is not a stable state host.
private struct BananaIslandButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let title: String
    /// Every secondary button's title; an open one is as wide as the widest.
    let names: [String]
    let isPrimary: Bool
    let isOpen: Bool
    let entered: () -> Void
    @State private var isHovered = false

    var body: some View {
        let showsTitle = isPrimary || isOpen
        let shape = Capsule(style: .continuous)
        return HStack(spacing: 6) {
            configuration.label.font(.system(size: 13, weight: .semibold))
                // Symbols differ in width too.
                .frame(width: isOpen && !isPrimary ? 20 : nil)
            if showsTitle {
                ZStack {
                    if !isPrimary {
                        ForEach(names, id: \.self) { Text($0).hidden() }
                    }
                    Text(title)
                }
                .font(BananaIslandTheme.current.font(12, .semibold))
                .lineLimit(1)
                .fixedSize()
                .transition(.opacity)
            }
        }
        .foregroundStyle(Color.white.opacity(isPrimary || isHovered ? 1 : 0.78))
        .padding(.horizontal, showsTitle ? 12 : 0)
        .frame(maxWidth: isPrimary ? .infinity : nil)
        .frame(minWidth: 32, minHeight: 32, maxHeight: 32)
        // A dark wash and a fine rim keep it legible over any wallpaper behind the glass.
        .background {
            shape.fill(Color.black.opacity(isPrimary ? (isHovered ? 0.56 : 0.44) : (isHovered ? 0.48 : 0.32)))
                .overlay { shape.fill(Color.white.opacity(isPrimary ? (isHovered ? 0.18 : 0.11) : (isHovered ? 0.14 : 0.07))) }
                .overlay {
                    shape.strokeBorder(Color.white.opacity(isPrimary ? (isHovered ? 0.38 : 0.22) : (isHovered ? 0.30 : 0.14)),
                                       lineWidth: isHovered ? 0.8 : 0.5)
                }
        }
        .contentShape(shape)
        .scaleEffect(configuration.isPressed ? 0.97 : 1)
        .opacity(configuration.isPressed ? 0.86 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: isHovered)
        .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
        // The island never becomes key, so SwiftUI's onHover can stay silent.
        .background {
            BananaHoverTracker { inside in
                isHovered = inside
                if inside { entered() }
            }
        }
    }
}
#endif
