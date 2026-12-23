#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import BananaUI

@MainActor
final class ContextMenuTests: XCTestCase {
    private var actions: [String] = []
    private var opens = 0

    /// A real window and the same hit-test router as the event monitor.
    func testClicksOpenSwitchChooseAndDismiss() async throws {
        let size = CGSize(width: 380, height: 540)
        let content = ZStack(alignment: .topLeading) {
            Color.blue.opacity(0.14)
            VStack(spacing: 12) {
                row("first")
                row("second")
            }
            .buttonStyle(.plain)
            .padding(20)
        }
        .bananaContextMenuHost(onOpen: { self.opens += 1 })
        .frame(width: size.width, height: size.height)

        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: 80, y: 80), size: size),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content)
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        try await settle()

        try await click(95, 40, in: window)
        XCTAssertEqual(actions, ["first-tap"], "Rows keep their ordinary clicks")
        try await click(95, 40, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 1)
        try await click(350, 400, in: window)
        XCTAssertEqual(actions, ["first-tap"], "A click outside closes the menu and does nothing else")
        try await click(95, 92, .rightMouseDown, in: window)
        try await click(95, 40, .leftMouseDown, control: true, in: window)
        XCTAssertEqual(opens, 3, "Another row's menu replaces the open one")
        // The menu's corner is at the click, so its first row starts an inset below.
        try await click(150, 40 + BananaMenuMetrics.inset + BananaMenuMetrics.rowHeight / 2, in: window)
        XCTAssertEqual(actions, ["first-tap", "first-open"])
    }

    func testHeightCountsRowsDividersAndPages() {
        let action = BananaMenuAction(title: "Open", symbol: "macwindow") {}
        let delete = BananaMenuAction(title: "Delete", symbol: "trash", destructive: true) {}
        let rows = BananaMenuMetrics.rowHeight, line = BananaMenuMetrics.dividerHeight, inset = BananaMenuMetrics.inset * 2
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.actions([action, delete])]), rows * 2 + line + inset)
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.actions([action]), .rows([]), .actions([delete])]),
                       rows * 2 + line + inset, "Empty sections take no room")
        let page = BananaMenuPage(title: "Date", height: 340) { _, _ in AnyView(EmptyView()) }
        let row = BananaMenuRow(title: "Date", symbol: "calendar", command: .open(page))
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.rows([row])]), 340 + inset)
    }

    func testPlacementStaysInside() {
        let menu = CGSize(width: 200, height: 82), panel = CGSize(width: 380, height: 540)
        func place(_ x: CGFloat, _ y: CGFloat) -> BananaMenuPlacement {
            .resolve(clickPoint: CGPoint(x: x, y: y), menuSize: menu, containerSize: panel)
        }
        XCTAssertEqual(place(60, 120).leadingPadding, 60)
        XCTAssertTrue(place(320, 120).opensLeft)
        XCTAssertTrue(place(320, 490).opensUp)
        XCTAssertGreaterThanOrEqual(place(2, 120).leadingPadding, 8)
    }

    private func row(_ name: String) -> some View {
        Button(name) { self.actions.append(name + "-tap") }
            .frame(width: 150, height: 40)
            .bananaContextMenu(accent: .green) {
                [
                    BananaMenuAction(title: "Open", symbol: "macwindow") { self.actions.append(name + "-open") },
                    BananaMenuAction(title: "Delete", symbol: "trash", destructive: true) { self.actions.append(name + "-delete") }
                ]
            }
    }

    private func click(_ x: CGFloat, _ y: CGFloat, _ down: NSEvent.EventType = .leftMouseDown,
                       control: Bool = false, in window: NSWindow) async throws {
        let view = window.contentView!
        let point = view.convert(NSPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y), to: nil)
        for type in [down, down == .leftMouseDown ? .leftMouseUp : .rightMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: control ? .control : [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            if !SecondaryClickRouter.shared.route(event, in: window) { window.sendEvent(event) }
        }
        try await settle()
    }

    private func settle() async throws { try await Task.sleep(for: .milliseconds(300)) }
}
#endif
