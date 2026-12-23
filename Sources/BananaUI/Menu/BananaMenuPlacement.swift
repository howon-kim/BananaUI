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
}
