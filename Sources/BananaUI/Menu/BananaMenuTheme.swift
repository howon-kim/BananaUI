import SwiftUI

/// What an app brings to the menus. Set it once, before the first window:
///
///     BananaMenuTheme.current = BananaMenuTheme(font: { size, weight in .myFont(size, weight) })
///
/// A plain value rather than an environment value: closures in the environment
/// never compare equal, so every row with a menu would redraw with its host.
public struct BananaMenuTheme {
    public static var current = BananaMenuTheme()

    public var font: (CGFloat, Font.Weight) -> Font
    /// Behind the menu's names, and the text on a selected option.
    public var card: (ColorScheme) -> Color
    public var destructive: Color
    /// What VoiceOver calls the action that opens the menu.
    public var moreLabel: String
    public var backLabel: String

    public init(
        font: @escaping (CGFloat, Font.Weight) -> Font = { .system(size: $0, weight: $1) },
        card: @escaping (ColorScheme) -> Color = { $0 == .dark ? defaultDarkCard : defaultLightCard },
        destructive: Color = .red,
        moreLabel: String = "More",
        backLabel: String = "Back"
    ) {
        self.font = font
        self.card = card
        self.destructive = destructive
        self.moreLabel = moreLabel
        self.backLabel = backLabel
    }

    public static let defaultLightCard = Color(red: 1, green: 0.99, blue: 0.97)
    public static let defaultDarkCard = Color(red: 0.18, green: 0.17, blue: 0.16)
}

extension Font {
    static func bananaMenu(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        BananaMenuTheme.current.font(size, weight)
    }
}
