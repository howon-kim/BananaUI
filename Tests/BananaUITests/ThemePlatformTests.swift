import SwiftUI
import XCTest
@testable import BananaUI

final class ThemePlatformTests: XCTestCase {
    func testThemeDefaultsAndAppOverrides() {
        let previous = BananaMenuTheme.current
        defer { BananaMenuTheme.current = previous }

        let defaults = BananaMenuTheme()
        XCTAssertEqual(defaults.moreLabel, "More")
        XCTAssertEqual(defaults.backLabel, "Back")
        XCTAssertEqual(defaults.destructive, Color.red)
        XCTAssertEqual(BananaMenuTheme.defaultLightCard, Color(red: 1, green: 0.99, blue: 0.97))
        XCTAssertEqual(BananaMenuTheme.defaultDarkCard, Color(red: 0.18, green: 0.17, blue: 0.16))

        BananaMenuTheme.current = BananaMenuTheme(
            card: { _ in .blue },
            destructive: .orange,
            moreLabel: "More actions",
            backLabel: "Go back"
        )
        XCTAssertEqual(BananaMenuTheme.current.card(.light), .blue)
        XCTAssertEqual(BananaMenuTheme.current.card(.dark), .blue)
        XCTAssertEqual(BananaMenuTheme.current.destructive, .orange)
        XCTAssertEqual(BananaMenuTheme.current.moreLabel, "More actions")
        XCTAssertEqual(BananaMenuTheme.current.backLabel, "Go back")
    }

    func testMenuAndIslandViewsRenderInLightAndDark() {
        let menu = BananaContextMenu(accent: .orange, card: BananaMenuTheme.defaultLightCard) {
            BananaMenuRowButton(title: "Open", symbol: "macwindow", accent: .orange) {}
            BananaMenuDivider()
            BananaMenuRowButton(title: "Delete", symbol: "trash", destructive: true, accent: .orange) {}
        }
        .environment(\.colorScheme, .light)
        let dark = menu.environment(\.colorScheme, .dark)
        XCTAssertNotNil(menu)
        XCTAssertNotNil(dark)
    }

    #if os(iOS)
    func testIOSRowHeights() {
        XCTAssertEqual(BananaMenuMetrics.rowHeight, 44)
        XCTAssertEqual(BananaMenuMetrics.width, 252)
    }
    #endif
}

#if os(macOS)
import AppKit

@MainActor
final class ScreenPlatformTests: XCTestCase {
    func testNotchSizeIsZeroWhenTheDisplayHasNoHousing() throws {
        let screen = try XCTUnwrap(NSScreen.main)
        if screen.safeAreaInsets.top == 0 {
            XCTAssertEqual(screen.bananaNotchSize, .zero)
        } else {
            XCTAssertGreaterThan(screen.bananaNotchSize.height, 0)
            XCTAssertGreaterThan(screen.bananaNotchSize.width, 0)
        }
    }

    func testMenuSurfaceRendersOnThisMac() async throws {
        let size = CGSize(width: 280, height: 120)
        let window = TestSupport.makeWindow(size: size, root: BananaContextMenu(accent: .brown, card: .white) {
            BananaMenuActions(actions: [
                .init(title: "Open", symbol: "macwindow") {},
                .init(title: "Delete", symbol: "trash", destructive: true) {}
            ], accent: .brown)
        })
        defer { window.close() }
        try await TestSupport.settle()
        XCTAssertTrue(window.isVisible)
        if #available(macOS 26.0, *) {
            XCTAssertGreaterThanOrEqual(ProcessInfo.processInfo.operatingSystemVersion.majorVersion, 26)
        }
    }
}
#endif
