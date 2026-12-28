import SwiftUI

/// Computes panel-clamped placement for a right-click context menu so it opens
/// directly from the clicked point without clipping any edge of the panel.
public struct BananaMenuPlacement: Equatable {
    public let leadingPadding: CGFloat
    public let verticalPadding: CGFloat
    public let opensLeft: Bool
    public let opensUp: Bool

    public var alignment: Alignment { opensUp ? .bottomLeading : .topLeading }
    public var scaleAnchor: UnitPoint {
        switch (opensLeft, opensUp) {
        case (false, false): .topLeading
        case (true, false): .topTrailing
        case (false, true): .bottomLeading
        case (true, true): .bottomTrailing
        }
    }

    public static func resolve(clickPoint: CGPoint, menuSize: CGSize,
                        containerSize: CGSize, margin: CGFloat = 8) -> Self {
        let maxLeading = max(margin, containerSize.width - menuSize.width - margin)
        let fitsRight = clickPoint.x + menuSize.width <= containerSize.width - margin
        let fitsLeft = clickPoint.x - menuSize.width >= margin
        let opensLeft: Bool
        let rawLeading: CGFloat
        if fitsRight {
            opensLeft = false
            rawLeading = clickPoint.x
        } else if fitsLeft {
            opensLeft = true
            rawLeading = clickPoint.x - menuSize.width
        } else {
            opensLeft = clickPoint.x > containerSize.width / 2
            rawLeading = opensLeft ? clickPoint.x - menuSize.width : clickPoint.x
        }
        let leading = min(maxLeading, max(margin, rawLeading))

        let maxVertical = max(margin, containerSize.height - menuSize.height - margin)
        let fitsBelow = clickPoint.y + menuSize.height <= containerSize.height - margin
        let fitsAbove = clickPoint.y - menuSize.height >= margin
        let opensUp: Bool
        if fitsBelow {
            opensUp = false
        } else if fitsAbove {
            opensUp = true
        } else {
            opensUp = clickPoint.y > containerSize.height / 2
        }
        let rawVertical = opensUp ? (containerSize.height - clickPoint.y) : clickPoint.y
        let vertical = min(maxVertical, max(margin, rawVertical))

        return Self(leadingPadding: leading, verticalPadding: vertical,
                    opensLeft: opensLeft, opensUp: opensUp)
    }

    /// Computes container-clamped placement for a dropdown menu anchored to a trigger's frame.
    /// Prefers opening below the anchor and flips above when there is not enough room below.
    public static func resolve(
        anchor: CGRect,
        menuSize: CGSize,
        containerSize: CGSize,
        alignment: HorizontalAlignment = .leading,
        gap: CGFloat = 6,
        margin: CGFloat = 8
    ) -> Self {
        let maxLeading = max(margin, containerSize.width - menuSize.width - margin)
        let rawLeading: CGFloat
        switch alignment {
        case .trailing:
            rawLeading = anchor.maxX - menuSize.width
        case .center:
            rawLeading = anchor.midX - menuSize.width / 2
        default:
            rawLeading = anchor.minX
        }
        let leading = min(maxLeading, max(margin, rawLeading))
        let opensLeft = alignment == .trailing || (alignment != .center && leading < anchor.minX)

        let maxVertical = max(margin, containerSize.height - menuSize.height - margin)
        let spaceBelow = containerSize.height - margin - (anchor.maxY + gap)
        let spaceAbove = (anchor.minY - gap) - margin
        let opensUp: Bool
        if spaceBelow >= menuSize.height {
            opensUp = false
        } else if spaceAbove >= menuSize.height {
            opensUp = true
        } else {
            opensUp = spaceAbove > spaceBelow
        }
        let rawVertical = opensUp ? (containerSize.height - (anchor.minY - gap)) : (anchor.maxY + gap)
        let vertical = min(maxVertical, max(margin, rawVertical))

        return Self(leadingPadding: leading, verticalPadding: vertical,
                    opensLeft: opensLeft, opensUp: opensUp)
    }
}
