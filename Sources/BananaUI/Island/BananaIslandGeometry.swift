#if os(macOS)
import AppKit
import SwiftUI

/// Sizes every notch island shares.
public enum BananaIslandMetrics {
    /// The island continues this far above the screen, so only its bottom corners show.
    public static let bezelOverflow: CGFloat = 20
    public static let cardWidth: CGFloat = 356
    public static let horizontalPadding: CGFloat = 16
    public static let cornerRadius: CGFloat = 20

    /// Below the notch, only on bars that show the time left.
    public static let barChin: CGFloat = 8
    /// The time left along the bottom of a bar.
    public static let lineHeight: CGFloat = 3.5
    /// The bar on displays without a notch.
    public static let barWidth: CGFloat = 248
    public static let barHeight: CGFloat = 30
    public static func barRadius(height: CGFloat) -> CGFloat { min(16, height / 2) }

    public static let topPadding: CGFloat = 6
    public static let titleSpacing: CGFloat = 4
    public static let lineSpacing: CGFloat = 7
    public static let bottomGap: CGFloat = 10
    public static let accentBarWidth: CGFloat = 3
    public static let accentBarGap: CGFloat = 9

    /// 32 pt buttons at the bottom of this band.
    public static let trayHeight: CGFloat = 36
    /// Glass below the buttons.
    public static let rimHeight: CGFloat = 14
    static let fadeOverlap: CGFloat = 14
    /// A faint tint left at the very bottom so the glass never reads as a hard cut.
    static let fadeEndOpacity: Double = 0.14
    static let collapseDelay: Duration = .milliseconds(160)

    public static func topInset(for notchHeight: CGFloat) -> CGFloat { notchHeight > 0 ? notchHeight : 16 }

    /// Height of a card's content from its line heights, top to bottom. Apps know
    /// it before layout, so the panel never resizes (flickers) after it appears.
    public static func valueHeight(lines: [CGFloat]) -> CGFloat {
        topPadding + lines.reduce(0, +) + lineSpacing * CGFloat(max(0, lines.count - 1)) + bottomGap
    }
}

/// What an island shows while the pointer is elsewhere.
public enum BananaIslandRest: Equatable {
    /// A bar as tall as the notch; hovering opens the card. `showsLine` leaves room for the time left.
    case bar(showsLine: Bool)
    /// The card without its buttons, with this much of its content.
    case peek(valueHeight: CGFloat)
    /// The whole card, buttons included.
    case card
}

extension NSScreen {
    /// The camera housing's size, or zero on a display without one.
    public var bananaNotchSize: CGSize {
        guard let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea,
              right.minX > left.maxX, safeAreaInsets.top > 0 else { return .zero }
        return CGSize(width: right.minX - left.maxX, height: safeAreaInsets.top)
    }
}

/// Sizes of the resting island and its open card on one display.
public struct BananaIslandGeometry: Equatable {
    public let rest: BananaIslandRest
    public let notch: CGSize
    public let cardWidth: CGFloat
    public let screenWidth: CGFloat
    /// The open card's content, without the buttons.
    public let valueHeight: CGFloat

    /// `cardWidth` is kept within the screen.
    public init(rest: BananaIslandRest, notch: CGSize, cardWidth: CGFloat, screenWidth: CGFloat, valueHeight: CGFloat) {
        self.rest = rest
        self.notch = notch
        self.cardWidth = min(cardWidth, screenWidth - 16)
        self.screenWidth = screenWidth
        self.valueHeight = valueHeight
    }

    public var hasNotch: Bool { notch.height > 0 }
    public var topInset: CGFloat { BananaIslandMetrics.topInset(for: notch.height) }

    public var openSize: CGSize {
        CGSize(width: cardWidth, height: topInset + valueHeight + BananaIslandMetrics.trayHeight + BananaIslandMetrics.rimHeight)
    }
    public var restSize: CGSize {
        switch rest {
        case .card: return openSize
        case .peek(let valueHeight): return CGSize(width: cardWidth, height: topInset + valueHeight)
        case .bar(let showsLine) where hasNotch:
            return CGSize(width: cardWidth, height: notch.height + (showsLine ? BananaIslandMetrics.barChin : 0))
        case .bar: return CGSize(width: min(cardWidth, BananaIslandMetrics.barWidth), height: BananaIslandMetrics.barHeight)
        }
    }
    public var restRadius: CGFloat {
        if case .bar = rest { return BananaIslandMetrics.barRadius(height: restSize.height) }
        return BananaIslandMetrics.cornerRadius
    }
    public func size(expanded: Bool) -> CGSize { expanded ? openSize : restSize }
    public func radius(expanded: Bool) -> CGFloat { expanded ? BananaIslandMetrics.cornerRadius : restRadius }
    /// The hosted view always has the open card's size; the mask shows part of it.
    public var canvas: CGSize { CGSize(width: openSize.width, height: openSize.height + BananaIslandMetrics.bezelOverflow) }
}

/// How an island opens. The width goes first, then the height follows like a menu
/// dropping from the menu bar. Closing is the same for all.
public struct BananaIslandMotion {
    let widthSpring: (stiffness: CGFloat, damping: CGFloat)
    let heightSpring: (stiffness: CGFloat, damping: CGFloat)
    let heightDelay: CFTimeInterval
    let card: Animation

    /// For islands opened often, to act on.
    public static let quick = BananaIslandMotion(widthSpring: (520, 45), heightSpring: (400, 37), heightDelay: 0.02,
                                                 card: .spring(response: 0.32, dampingFraction: 0.88).delay(0.03))
    /// For islands that bring something to read.
    public static let soft = BananaIslandMotion(widthSpring: (420, 40), heightSpring: (230, 28), heightDelay: 0.03,
                                                card: .spring(response: 0.42, dampingFraction: 0.86).delay(0.05))
}
#endif
