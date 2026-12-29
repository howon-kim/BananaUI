#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import BananaUI

@MainActor
final class IslandPanelTests: XCTestCase {
    func testValueHeightCanvasAndTopInset() {
        XCTAssertEqual(BananaIslandMetrics.valueHeight(lines: []), 16)
        XCTAssertEqual(BananaIslandMetrics.valueHeight(lines: [20]), 36)
        XCTAssertEqual(BananaIslandMetrics.valueHeight(lines: [20, 14]), 57)
        XCTAssertEqual(BananaIslandMetrics.topInset(for: 38), 38)
        XCTAssertEqual(BananaIslandMetrics.topInset(for: 0), 16)
        XCTAssertEqual(BananaIslandMetrics.barRadius(height: 30), 15)
        XCTAssertEqual(BananaIslandMetrics.barRadius(height: 46), 16)

        let geometry = BananaIslandGeometry(rest: .bar(showsLine: true), notch: CGSize(width: 185, height: 38),
                                            cardWidth: 356, screenWidth: 1800, valueHeight: 97)
        XCTAssertEqual(geometry.topInset, 38)
        XCTAssertEqual(geometry.canvas, CGSize(width: 356, height: 185 + BananaIslandMetrics.bezelOverflow))
        XCTAssertEqual(geometry.size(expanded: false), geometry.restSize)
        XCTAssertEqual(geometry.size(expanded: true), geometry.openSize)
        XCTAssertEqual(geometry.radius(expanded: true), BananaIslandMetrics.cornerRadius)
        XCTAssertEqual(geometry.restRadius, 16)

        let peek = BananaIslandGeometry(rest: .peek(valueHeight: 60), notch: .zero,
                                        cardWidth: 356, screenWidth: 1800, valueHeight: 97)
        XCTAssertEqual(peek.topInset, 16)
        XCTAssertEqual(peek.restRadius, BananaIslandMetrics.cornerRadius)
        XCTAssertEqual(peek.canvas.height, peek.openSize.height + BananaIslandMetrics.bezelOverflow)
    }

    func testPanelNeverBecomesKeyAndHideResetsExpansion() throws {
        let screen = try XCTUnwrap(NSScreen.main)
        let panel = BananaIslandPanel()
        defer { panel.hide() }
        XCTAssertFalse(panel.canBecomeKey)
        XCTAssertFalse(panel.canBecomeMain)

        let geometry = islandGeometry(on: screen)
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen)
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.frame.midX, screen.frame.midX, accuracy: 0.5)
        XCTAssertEqual(panel.frame.maxY, screen.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(screen.bananaNotchSize, .zero, "This display has no camera housing")

        panel.requestExpansion(true, animated: false)
        XCTAssertTrue(panel.state.isExpanded)
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen)
        XCTAssertTrue(panel.state.isExpanded, "Presenting again keeps the island open or closed")

        panel.hide()
        XCTAssertFalse(panel.isVisible)
        XCTAssertFalse(panel.state.isExpanded)
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen)
        XCTAssertFalse(panel.state.isExpanded, "The next present starts at rest")
    }

    func testExpansionOpensAtOnceAndClosesAfterTheDelay() async throws {
        let screen = try XCTUnwrap(NSScreen.main)
        let panel = BananaIslandPanel()
        defer { panel.hide() }
        let geometry = islandGeometry(on: screen)
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen)

        panel.requestExpansion(true, animated: false)
        XCTAssertTrue(panel.state.isExpanded)
        XCTAssertEqual(panel.frame.size, geometry.openSize)

        panel.requestExpansion(false, animated: true)
        XCTAssertTrue(panel.state.isExpanded, "Closing waits so a crossing edge does not flicker")
        try await TestSupport.settle(80)
        XCTAssertTrue(panel.state.isExpanded)
        panel.requestExpansion(true, animated: true)
        try await TestSupport.settle(200)
        XCTAssertTrue(panel.state.isExpanded, "Coming back cancels the pending close")

        panel.requestExpansion(false, animated: true)
        try await TestSupport.settle(220)
        XCTAssertFalse(panel.state.isExpanded)
    }

    func testOpenIslandKeepsItsWindowSizeAfterLayout() async throws {
        let screen = try XCTUnwrap(NSScreen.main)
        let panel = BananaIslandPanel()
        defer { panel.hide() }
        let geometry = islandGeometry(on: screen, rest: .card)
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen)
        panel.requestExpansion(true, animated: false)
        let opened = panel.frame
        try await TestSupport.settle(400)
        XCTAssertEqual(panel.frame, opened, "The card is drawn at a fixed canvas size, so the window does not grow again")
        XCTAssertEqual(panel.frame.size, geometry.openSize)
    }

    func testHoverOpensTheIslandAndLeavingClosesIt() async throws {
        let screen = try XCTUnwrap(NSScreen.main)
        let panel = BananaIslandPanel()
        defer {
            panel.hide()
            TestSupport.warpMouse(to: CGPoint(x: 10, y: 10))
        }
        let geometry = islandGeometry(on: screen)
        TestSupport.warpMouse(to: CGPoint(x: 10, y: 10))
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen)
        try await TestSupport.settle(200)
        XCTAssertFalse(panel.state.isExpanded)

        let tracker = try XCTUnwrap(TestSupport.findView(BananaIslandHoverTracker.TrackingView.self, in: panel.contentView))
        tracker.mouseEntered(with: try XCTUnwrap(Self.mouseEvent(.mouseMoved, in: panel)))
        try await TestSupport.settle(200)
        XCTAssertTrue(panel.state.isExpanded, "Hovering the resting bar opens the card")

        tracker.mouseExited(with: try XCTUnwrap(Self.mouseEvent(.mouseMoved, in: panel)))
        try await TestSupport.settle(80)
        XCTAssertTrue(panel.state.isExpanded)
        try await TestSupport.settle(250)
        XCTAssertFalse(panel.state.isExpanded, "Leaving closes after the collapse delay")
    }

    func testHorizontalSwipeReportsOneStepAndIgnoresMomentum() throws {
        let screen = try XCTUnwrap(NSScreen.main)
        let panel = BananaIslandPanel()
        defer { panel.hide() }
        var swipes: [Int] = []
        let geometry = islandGeometry(on: screen)
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen,
                      swiped: { swipes.append($0) })
        let surface = try XCTUnwrap(panel.contentView)

        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: 0, phase: 1)))
        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: 20, phase: 2)))
        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: 20, phase: 2)))
        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: 20, phase: 2)))
        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: 0, phase: 4)))
        XCTAssertEqual(swipes, [-1], "A rightward swipe reports -1 once")

        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: 0, phase: 1)))
        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: -40, phase: 2)))
        XCTAssertEqual(swipes, [-1, 1])

        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: -40, phase: 2, momentum: 1)))
        surface.scrollWheel(with: try XCTUnwrap(TestSupport.scrollEvent(deltaX: 0, deltaY: 40, phase: 1)))
        XCTAssertEqual(swipes, [-1, 1], "Momentum and mostly vertical scrolls are ignored")
    }

    func testHoverTrackerStartsFromThePointerAfterLayout() async throws {
        var changes: [Bool] = []
        let size = CGSize(width: 200, height: 80)
        TestSupport.warpMouse(to: CGPoint(x: 10, y: 10))
        let window = TestSupport.makeWindow(size: size, root: Color.clear.background {
            BananaHoverTracker { changes.append($0) }
        })
        defer { window.close() }
        try await TestSupport.settle(200)
        XCTAssertFalse(changes.contains(true), "A freshly shown control does not start hovered")

        let tracker = try XCTUnwrap(TestSupport.findView(BananaHoverTracker.TrackingView.self, in: window.contentView))
        tracker.mouseEntered(with: try XCTUnwrap(Self.mouseEvent(.mouseMoved, in: window)))
        XCTAssertEqual(changes.last, true)
        tracker.mouseExited(with: try XCTUnwrap(Self.mouseEvent(.mouseMoved, in: window)))
        XCTAssertEqual(changes.last, false)
    }

    func testFooterButtonsRunAndSecondaryIdentityFollowsTheSymbol() async throws {
        var pressed: [String] = []
        let open = BananaIslandButton(title: "Open", symbol: "calendar", role: .primary) { pressed.append("open") }
        let close = BananaIslandButton(title: "Close", symbol: "xmark", help: "Dismiss") { pressed.append("close") }
        XCTAssertEqual(open.id, "primary")
        XCTAssertEqual(close.id, "xmark")

        let screen = try XCTUnwrap(NSScreen.main)
        let panel = BananaIslandPanel()
        defer { panel.hide() }
        let geometry = islandGeometry(on: screen, rest: .card)
        let view = BananaIslandView(state: panel.state, geometry: geometry, expansionChanged: { expanded, animated in
            panel.requestExpansion(expanded, animated: animated)
        }) {
            EmptyView()
        } card: {
            VStack(spacing: 0) {
                BananaIslandTitleBlock(title: "Standup", accent: .orange) { Text("Now") }
                    .frame(height: geometry.valueHeight)
                BananaIslandFooter([open, close])
                    .frame(height: BananaIslandMetrics.trayHeight, alignment: .bottom)
            }
            .padding(.horizontal, BananaIslandMetrics.horizontalPadding)
        } ears: {
            EmptyView()
        }
        panel.present(view, geometry: geometry, on: screen)
        panel.requestExpansion(true, animated: false)
        try await TestSupport.settle(200)

        // The island sits at the top of the screen; click the primary button in window coordinates.
        let primaryX = panel.frame.width / 2 - 40
        let buttonY = geometry.openSize.height - BananaIslandMetrics.rimHeight - 16
        try await clickIsland(panel, x: primaryX, yFromTop: buttonY)
        XCTAssertEqual(pressed, ["open"])
    }

    func testIslandLineClampsAndUnanimatedExpansionKeepsTheOpenSize() async throws {
        let line = BananaIslandLine(fraction: 1.8, color: .orange)
        let host = NSHostingView(rootView: line.frame(width: 120, height: 4))
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(host.fittingSize.width, 120, accuracy: 1)

        let screen = try XCTUnwrap(NSScreen.main)
        let panel = BananaIslandPanel()
        defer { panel.hide() }
        let geometry = islandGeometry(on: screen)
        panel.present(islandView(panel: panel, geometry: geometry), geometry: geometry, on: screen)
        panel.requestExpansion(true, animated: false)
        XCTAssertTrue(panel.state.isExpanded)
        XCTAssertEqual(panel.frame.size, geometry.openSize)
    }

    func testIslandThemeDefaultsToTheMenuFontAndCanBeReplaced() {
        let previousMenu = BananaMenuTheme.current
        let previousIsland = BananaIslandTheme.current
        defer {
            BananaMenuTheme.current = previousMenu
            BananaIslandTheme.current = previousIsland
        }
        var used: [CGFloat] = []
        BananaMenuTheme.current = BananaMenuTheme(font: { size, _ in
            used.append(size)
            return .system(size: size)
        })
        BananaIslandTheme.current = BananaIslandTheme()
        _ = BananaIslandTheme.current.font(15, .bold)
        XCTAssertEqual(used, [15])

        BananaIslandTheme.current = BananaIslandTheme(font: { size, _ in
            used.append(size + 100)
            return .system(size: size)
        })
        _ = BananaIslandTheme.current.font(12, .semibold)
        XCTAssertEqual(used, [15, 112])
    }

    private static func mouseEvent(_ type: NSEvent.EventType, in window: NSWindow) -> NSEvent? {
        NSEvent.mouseEvent(
            with: type, location: NSPoint(x: 8, y: 8), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 0, pressure: 0)
    }

    private func islandGeometry(on screen: NSScreen, rest: BananaIslandRest = .bar(showsLine: true)) -> BananaIslandGeometry {
        BananaIslandGeometry(rest: rest, notch: screen.bananaNotchSize, cardWidth: BananaIslandMetrics.cardWidth,
                             screenWidth: screen.frame.width,
                             valueHeight: BananaIslandMetrics.valueHeight(lines: [20, 14]))
    }

    private func islandView(panel: BananaIslandPanel, geometry: BananaIslandGeometry) -> BananaIslandView<BananaIslandLine, some View, EmptyView> {
        BananaIslandView(state: panel.state, geometry: geometry, expansionChanged: { [weak panel] expanded, animated in
            panel?.requestExpansion(expanded, animated: animated)
        }) {
            BananaIslandLine(fraction: 0.4, color: .orange)
        } card: {
            VStack(spacing: 0) {
                BananaIslandTitleBlock(title: "Standup", accent: .orange) { Text("Now") }
                    .frame(height: geometry.valueHeight)
                BananaIslandFooter([
                    .init(title: "Open", symbol: "calendar", role: .primary) {},
                    .init(title: "Close", symbol: "xmark") {}
                ])
                .frame(height: BananaIslandMetrics.trayHeight, alignment: .bottom)
            }
            .padding(.horizontal, BananaIslandMetrics.horizontalPadding)
        } ears: {
            EmptyView()
        }
    }

    private func clickIsland(_ panel: NSPanel, x: CGFloat, yFromTop: CGFloat) async throws {
        let view = try XCTUnwrap(panel.contentView)
        let y = view.isFlipped ? yFromTop : view.bounds.height - yFromTop
        let point = view.convert(NSPoint(x: x, y: y), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            panel.sendEvent(event)
        }
        try await TestSupport.settle()
    }
}
#endif
