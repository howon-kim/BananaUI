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
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.rows([row])]), 340 - 36 + rows + line + inset)
    }

    /// A page unfolds over the row that opens it, and its rows and title are clickable
    /// even where the panel reaches past the menu.
    func testSubmenuOpensOverItsRowAndGoesBack() async throws {
        let size = CGSize(width: 380, height: 540)
        let page = BananaMenuPage.options(title: "Apps", (0..<6).map { index in
            .init(id: "\(index)", title: "App \(index)", color: .orange, isSelected: index == 1) {
                self.actions.append("app-\(index)")
            }
        })
        let content = LinearGradient(colors: [.blue, .orange], startPoint: .leading, endPoint: .trailing)
            .bananaContextMenu(accent: .brown, sections: {
                [
                    .rows([
                        .init(title: "All captures", symbol: "square.grid.2x2", command: .perform { self.actions.append("all") }),
                        .init(title: "Tags", symbol: "number", command: .open(page)),
                        .init(title: "Apps", symbol: "macwindow", command: .open(page))
                    ]),
                    .actions([.init(title: "Delete", symbol: "trash", destructive: true) {}])
                ]
            })
            .bananaContextMenuHost()
            .frame(width: size.width, height: size.height)

        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: 80, y: 80), size: size),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content)
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        try await settle()

        let row = BananaMenuMetrics.rowHeight
        let apps = 60 + BananaMenuMetrics.inset + row * 2.5
        func option(_ index: CGFloat) -> CGFloat { apps + row / 2 + BananaMenuMetrics.dividerHeight + row * (index + 0.5) }

        try await click(40, 60, .rightMouseDown, in: window)
        try await click(150, apps, in: window)
        try await settle()
        try snapshot(window, "submenu")
        try await click(150, apps, in: window)
        try await settle()
        try await click(150, 60 + BananaMenuMetrics.inset + row / 2, in: window)
        XCTAssertEqual(actions, ["all"], "The title goes back to the menu")

        try await click(40, 60, .rightMouseDown, in: window)
        try await click(150, apps, in: window)
        try await settle()
        try await click(150, 60 + BananaMenuMetrics.inset + row / 2, in: window)
        XCTAssertEqual(actions, ["all"], "The menu behind only closes the page")
        try await settle()
        try await click(150, apps, in: window)
        try await settle()
        try await click(150, option(5), in: window)
        XCTAssertEqual(actions, ["all", "app-5"], "Rows past the menu's edge work")
    }

    /// Near the window's bottom edge the page moves up just enough to fit.
    func testSubmenuMovesUpAtTheBottomEdge() async throws {
        let size = CGSize(width: 380, height: 540)
        let page = BananaMenuPage.options(title: "Apps", (0..<8).map { index in
            .init(id: "\(index)", title: "App \(index)", color: .orange, isSelected: false) { self.actions.append("app-\(index)") }
        })
        let content = Color.blue
            .bananaContextMenu(accent: .brown, sections: { [.rows([.init(title: "Apps", symbol: "macwindow", command: .open(page))])] })
            .bananaContextMenuHost()
            .frame(width: size.width, height: size.height)

        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: 80, y: 80), size: size),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content)
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        try await settle()

        let half = BananaMenuMetrics.rowHeight / 2
        try await click(40, 520, .rightMouseDown, in: window)
        try await click(150, 520 - BananaMenuMetrics.inset - half, in: window)
        try await settle()
        try snapshot(window, "submenu-bottom")
        try await click(150, 540 - 8 - BananaMenuMetrics.inset - half, in: window)
        XCTAssertEqual(actions, ["app-7"], "The last row sits at the window's bottom margin")
    }

    /// An app's own menu window: the last row's page unfolds below it, leaving the menu in view.
    func testSubmenuUnfoldsInAnAppsOwnWindow() async throws {
        let page = BananaMenuPage.options(title: "Move to Group", (0..<3).map { index in
            .init(id: "\(index)", title: "Group \(index)", color: .orange, isSelected: false) { self.actions.append("group-\(index)") }
        })
        let sections: [BananaMenuSection] = [
            .actions([.init(title: "Select All", symbol: "checkmark") { self.actions.append("all") }, .init(title: "Clear", symbol: "xmark") {}]),
            .rows([.init(title: "Move to Group", symbol: "arrow.right.square", command: .open(page))])
        ]
        let row = BananaMenuMetrics.rowHeight, line = BananaMenuMetrics.dividerHeight, inset = BananaMenuMetrics.inset
        let height = BananaMenuSection.unfoldedHeight(for: sections)
        XCTAssertEqual(height, row * 2 + line + page.panelHeight)
        let content = BananaContextMenu(accent: .brown, card: .white) {
            BananaMenuSections(sections: sections, accent: .brown, card: .white) {}
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .bananaMenuBounds(margin: 0)
        .frame(width: BananaMenuMetrics.width, height: height)

        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 80, y: 80, width: BananaMenuMetrics.width, height: height),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content)
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        try await settle()
        for x in [3, 150, BananaMenuMetrics.width - 3] { try await click(x, inset + row / 2, in: window) }
        XCTAssertEqual(actions, ["all", "all", "all"])
        actions = []
        try await click(3, inset + row * 2.5 + line, in: window)
        try await settle()
        try snapshot(window, "own-window")
        // Rows reach the menu's edges, past their highlight.
        try await click(3, height - inset - row / 2, in: window)
        try await click(BananaMenuMetrics.width - 3, height - inset - row * 1.5, in: window)
        XCTAssertEqual(actions, ["group-2", "group-1"])
    }

    func testSubmenuStaysInside() {
        let bounds = BananaMenuBounds(height: 500)
        func top(_ rowMidY: CGFloat, menuTop: CGFloat, _ height: CGFloat, _ bounds: BananaMenuBounds?) -> CGFloat {
            BananaSubmenuMetrics.top(rowMidY: rowMidY, height: height, allowed: BananaSubmenuMetrics.allowed(
                menuTop: menuTop, menuHeight: 200, panelHeight: height, bounds: bounds))
        }
        let title = BananaSubmenuMetrics.collapsedHeight / 2
        XCTAssertEqual(top(100, menuTop: 50, 250, bounds), 100 - title, "Its title covers the row")
        XCTAssertEqual(top(150, menuTop: 280, 250, bounds), 500 - 8 - 280 - 250, "It moves up to fit")
        XCTAssertEqual(top(100, menuTop: 50, 900, bounds), 8 - 50, "Too tall starts at the top edge")
        XCTAssertEqual(top(150, menuTop: 0, 250, nil), 0, "Without bounds it stays within the menu's room")
    }

    /// Set BANANA_SNAPSHOTS to a folder to look at the menus.
    private func snapshot(_ window: NSWindow, _ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["BANANA_SNAPSHOTS"] else { return }
        // The composited window: an offscreen drawing has no glass.
        let capture = Process()
        capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        capture.arguments = ["-x", "-o", "-l\(window.windowNumber)", folder + "/" + name + ".png"]
        try capture.run()
        capture.waitUntilExit()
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

    func testDropdownPlacementAnchorsBelowAndFlipsAbove() {
        let menu = CGSize(width: 276, height: 220), panel = CGSize(width: 480, height: 540)
        let topTrigger = CGRect(x: 160, y: 12, width: 180, height: 34)
        let trailing = BananaMenuPlacement.resolve(anchor: topTrigger, menuSize: menu, containerSize: panel,
                                                   alignment: .trailing, gap: 6, margin: 8)
        XCTAssertFalse(trailing.opensUp)
        XCTAssertTrue(trailing.opensLeft)
        XCTAssertEqual(trailing.leadingPadding, topTrigger.maxX - menu.width)
        XCTAssertEqual(trailing.verticalPadding, topTrigger.maxY + 6)

        let clampedLeft = BananaMenuPlacement.resolve(anchor: CGRect(x: 20, y: 12, width: 80, height: 30),
                                                      menuSize: menu, containerSize: panel, alignment: .trailing)
        XCTAssertEqual(clampedLeft.leadingPadding, 8)

        let bottomTrigger = CGRect(x: 120, y: 480, width: 120, height: 32)
        let flipped = BananaMenuPlacement.resolve(anchor: bottomTrigger, menuSize: menu, containerSize: panel,
                                                  alignment: .leading, gap: 6, margin: 8)
        XCTAssertTrue(flipped.opensUp)
        XCTAssertEqual(flipped.verticalPadding, panel.height - (bottomTrigger.minY - 6))
    }

    func testHeaderMetersAndDetailsHeights() {
        let row = BananaMenuMetrics.rowHeight, line = BananaMenuMetrics.dividerHeight, inset = BananaMenuMetrics.inset * 2
        let header = BananaMenuHeader(title: "Session", subtitle: "~/repo", badge: "running")
        let meters = [
            BananaMenuMeter(title: "5-hour", detail: "1h 39m", value: "29%", progress: 0.29),
            BananaMenuMeter(title: "Weekly", detail: "6d 4h", value: "89%", progress: 0.89)
        ]
        let details = BananaMenuPage.details(title: "Processes", [
            .init(id: "1", title: "claude", value: "8.2% · 184 MB", color: .orange, monospacedTitle: true),
            .init(id: "2", title: "node", value: "3.4% · 89 MB", color: .gray, monospacedTitle: true)
        ], footer: "+ 6 idle")
        let sections: [BananaMenuSection] = [
            .header(header),
            .meters(meters),
            .rows([.init(title: "Processes", symbol: "cpu", value: "14%", command: .open(details))]),
            .actions([.init(title: "Close", symbol: "xmark.circle", destructive: true) {}])
        ]
        // header (46) + meters (72) + 1 row (30) + 1 action (30) + 3 dividers + inset*2
        let expectedMain: CGFloat = 46 + 72 + row + row + line * 3 + inset
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: sections), expectedMain)
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.header(.init(title: "")), .meters([])]), inset,
                       "Empty header and meters take no room")
        XCTAssertGreaterThan(BananaMenuSection.unfoldedHeight(for: sections), expectedMain,
                             "Details submenu below header and meters reserves room to unfold")
    }

    func testDropdownOpensUnfoldsDetailsAndDismisses() async throws {
        let size = CGSize(width: 420, height: 520)
        var openStates: [Bool] = []
        let detailsPage = BananaMenuPage.details(title: "Processes (10)", [
            .init(id: "claude", title: "claude", value: "8.2% · 184 MB", color: .orange, monospacedTitle: true) {
                self.actions.append("inspect-claude")
            },
            .init(id: "node", title: "node", value: "3.4% · 89 MB", color: .gray, monospacedTitle: true)
        ], footer: "+ 8 idle")

        let content = ZStack(alignment: .topTrailing) {
            Color(red: 0.12, green: 0.12, blue: 0.11)
            BananaDropdownMenu(accent: .orange, width: 276, alignment: .trailing, gap: 6, sections: {
                [
                    .header(.init(
                        title: "Fullscreen controls",
                        subtitle: "~/Github/_iOS/livetranslate",
                        symbol: "sparkle",
                        badge: "running",
                        badgeColor: .green,
                        monospacedSubtitle: true,
                        subtitleAction: { self.actions.append("copy-subtitle") }
                    )),
                    .meters([
                        .init(title: "5-hour", detail: "1h 39m", value: "29%", progress: 0.29, tint: .orange),
                        .init(title: "Weekly", detail: "6d 4h", value: "89%", progress: 0.89)
                    ]),
                    .rows([
                        .init(title: "Processes", symbol: "cpu", value: "14% · 331 MB", command: .open(detailsPage)),
                        .init(title: "Copy Path", symbol: "doc.on.doc", value: "⌘C", command: .perform { self.actions.append("copy-path") })
                    ]),
                    .actions([
                        .init(title: "Close Session", symbol: "xmark.circle", destructive: true) { self.actions.append("close") }
                    ])
                ]
            }) { isOpen in
                Text("5h 29% · CPU 21%")
                    .padding(.horizontal, 10)
                    .frame(width: 160, height: 34)
                    .background(isOpen ? Color.orange.opacity(0.2) : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                    .task(id: isOpen) { openStates.append(isOpen) }
            }
            .padding(.top, 12)
            .padding(.trailing, 16)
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

        // Open the dropdown by left-clicking the top-right trigger (x: 420-16-80 = 324, y: 12+17 = 29).
        try await click(324, 29, in: window)
        try await settle()
        XCTAssertEqual(opens, 1)
        XCTAssertEqual(openStates.last, true)
        try snapshot(window, "dropdown")

        // Menu top = 12 + 34 + 6 = 52; leading = 420 - 16 - 276 = 128.
        let menuTop: CGFloat = 52
        let menuX: CGFloat = 240
        let inset = BananaMenuMetrics.inset
        let line = BananaMenuMetrics.dividerHeight
        let row = BananaMenuMetrics.rowHeight

        // Unfold the Processes details submenu: header(46) + divider + meters(72) + divider + 0.5*row.
        let processesY = menuTop + inset + 46 + line + 72 + line + row / 2
        try await click(menuX, processesY, in: window)
        try await settle()
        try snapshot(window, "dropdown-details")

        // Click the first detail row ("claude") inside the unfolded sheet.
        let firstDetailY = processesY + row / 2 + line + 13
        try await click(menuX, firstDetailY, in: window)
        try await settle()
        XCTAssertEqual(actions, ["inspect-claude"])
        XCTAssertEqual(openStates.last, false, "Selecting a detail action closes the dropdown")

        // Reopen and dismiss via outside click.
        try await click(324, 29, in: window)
        try await settle()
        XCTAssertEqual(openStates.last, true)
        try await click(30, 480, in: window)
        try await settle()
        XCTAssertEqual(openStates.last, false, "Clicking outside dismisses the dropdown")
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
