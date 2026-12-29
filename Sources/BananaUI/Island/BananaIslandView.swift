#if os(macOS)
import SwiftUI

/// What an app brings to its islands. Set it with `BananaMenuTheme`, before the first island.
public struct BananaIslandTheme {
    public static var current = BananaIslandTheme()
    /// Defaults to the menu's font.
    public var font: (CGFloat, Font.Weight) -> Font

    public init(font: @escaping (CGFloat, Font.Weight) -> Font = { BananaMenuTheme.current.font($0, $1) }) {
        self.font = font
    }
}

/// An island's body: a bar that turns into a card, over black melting into glass.
/// Hovering or VoiceOver asks to open it; pass that on to `BananaIslandPanel.requestExpansion`.
public struct BananaIslandView<Resting: View, Card: View, Ears: View>: View {
    @ObservedObject private var state: BananaIslandState
    private let geometry: BananaIslandGeometry
    private let motion: BananaIslandMotion
    private let expansionChanged: (_ expanded: Bool, _ animated: Bool) -> Void
    private let resting: Resting
    private let card: Card
    private let ears: Ears

    @State private var isHovered = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - resting: The bar's content, from the top of the screen.
    ///   - card: The card's content below the notch: `valueHeight` of text, then the buttons in a `trayHeight` band.
    ///   - ears: Drawn over both, from the top of the screen, such as an icon beside the notch.
    public init(state: BananaIslandState, geometry: BananaIslandGeometry, motion: BananaIslandMotion = .quick,
                expansionChanged: @escaping (_ expanded: Bool, _ animated: Bool) -> Void,
                @ViewBuilder resting: () -> Resting, @ViewBuilder card: () -> Card, @ViewBuilder ears: () -> Ears) {
        self.state = state
        self.geometry = geometry
        self.motion = motion
        self.expansionChanged = expansionChanged
        self.resting = resting()
        self.card = card()
        self.ears = ears()
    }

    private var showsCard: Bool {
        if case .bar = geometry.rest { return state.isExpanded }
        return true
    }

    public var body: some View {
        ZStack(alignment: .top) {
            BananaIslandBackdrop(geometry: geometry)
            // The bar's content leaves at once and returns once the card has closed.
            ZStack(alignment: .top) { resting }
                .offset(y: BananaIslandMetrics.bezelOverflow)
                .opacity(showsCard ? 0 : 1)
                .animation(reduceMotion ? nil : showsCard ? .easeOut(duration: 0.08) : .easeOut(duration: 0.18).delay(0.14),
                           value: showsCard)
                .accessibilityHidden(showsCard)
            // The card drops down from the menu bar as the island opens, and
            // slides back up into the notch first when it closes.
            card
                .frame(width: geometry.cardWidth)
                .padding(.top, BananaIslandMetrics.bezelOverflow + geometry.topInset)
                .opacity(showsCard ? 1 : 0)
                .offset(y: showsCard || reduceMotion ? 0 : -14)
                .animation(reduceMotion ? nil : showsCard ? motion.card : .easeIn(duration: 0.12), value: showsCard)
                .allowsHitTesting(showsCard)
                .accessibilityHidden(!showsCard)
            ZStack(alignment: .top) { ears }
                .offset(y: BananaIslandMetrics.bezelOverflow)
        }
        .frame(width: geometry.canvas.width, height: geometry.canvas.height, alignment: .top)
        .contentShape(Rectangle())
        .background {
            BananaIslandHoverTracker { hovered in
                isHovered = hovered
                expansionChanged(hovered || voiceOverEnabled, !reduceMotion)
            }
        }
        .onAppear {
            DispatchQueue.main.async { expansionChanged(isHovered || voiceOverEnabled, !reduceMotion) }
        }
        .onChange(of: voiceOverEnabled) { enabled in
            DispatchQueue.main.async { expansionChanged(isHovered || enabled, !reduceMotion) }
        }
    }
}

/// Solid black beside the hardware notch, melting into clear glass so only the
/// card's lower rim reads as glass. A resting bar lies wholly in the solid part.
struct BananaIslandBackdrop: View {
    let geometry: BananaIslandGeometry

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BananaIslandMetrics.cornerRadius, style: .continuous)
        ZStack {
            if #available(macOS 26.0, *) {
                Color.clear.glassEffect(.clear, in: shape)
            } else {
                shape.fill(.ultraThinMaterial)
            }
            LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                .clipShape(shape)
                .allowsHitTesting(false)
        }
        .frame(width: geometry.canvas.width, height: geometry.canvas.height)
        .accessibilityHidden(true)
    }

    /// One long fade from just above the last line to the bottom edge.
    private var stops: [Gradient.Stop] {
        let solid = BananaIslandMetrics.bezelOverflow + geometry.topInset
        let start = max(solid, solid + geometry.valueHeight - BananaIslandMetrics.fadeOverlap) / geometry.canvas.height
        let samples = 32
        return [.init(color: .black, location: 0)] + (0...samples).map { step in
            let u = Double(step) / Double(samples)
            // Half linear, half smoothstep: flat where it leaves the black, without visible bands.
            let eased = 0.5 * u + 0.5 * u * u * (3 - 2 * u)
            return .init(color: .black.opacity(1 - (1 - BananaIslandMetrics.fadeEndOpacity) * eased),
                         location: start + (1 - start) * u)
        }
    }
}

/// A title over its details, with a color bar beside them.
public struct BananaIslandTitleBlock<Detail: View>: View {
    private let title: String
    private let accent: Color?
    private let height: CGFloat?
    private let detail: Detail

    /// `height` fixes the block's height to what the card reserved for it.
    public init(title: String, accent: Color?, height: CGFloat? = nil, @ViewBuilder detail: () -> Detail) {
        self.title = title
        self.accent = accent
        self.height = height
        self.detail = detail()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BananaIslandMetrics.titleSpacing) {
            Text(verbatim: title)
                .font(BananaIslandTheme.current.font(15, .bold))
                .foregroundStyle(.white)
            detail
        }
        .lineLimit(1)
        .truncationMode(.tail)
        .padding(.leading, accent == nil ? 0 : BananaIslandMetrics.accentBarWidth + BananaIslandMetrics.accentBarGap)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .overlay(alignment: .leading) {
            if let accent {
                Capsule(style: .continuous).fill(accent)
                    .frame(width: BananaIslandMetrics.accentBarWidth)
                    .padding(.vertical, 2)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// A thin line that empties as time runs out.
public struct BananaIslandLine: View {
    private let fraction: Double
    private let color: Color

    public init(fraction: Double, color: Color) {
        self.fraction = fraction
        self.color = color
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                Capsule().fill(color).frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
