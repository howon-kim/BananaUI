#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import BananaUI

@MainActor
final class MenuInteractionTests: XCTestCase {
    private var actions: [String] = []
    private var opens = 0

    override func setUp() {
        super.setUp()
        actions = []
        opens = 0
    }

    func testEscapeClosesTheMenu() async throws {
        let size = CGSize(width: 380, height: 540)
        let window = TestSupport.makeWindow(size: size, root: menuHost(size: size))
        defer { window.close() }
        try await TestSupport.settle()

        try await TestSupport.click(95, 40, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 1)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(window.contentView)
        TestSupport.pump(0.1)
        try XCTSkipUnless(window.isKeyWindow, "Escape needs a key window; this runner cannot activate the test app")
        window.sendEvent(Self.escapeEvent(in: window, down: true))
        window.sendEvent(Self.escapeEvent(in: window, down: false))
        TestSupport.pump()
        try await TestSupport.click(150, 40 + BananaMenuMetrics.inset + BananaMenuMetrics.rowHeight / 2, in: window)
        XCTAssertEqual(actions, [], "Escape closes the menu before a later click can choose a row")
    }

    func testResignActiveClosesTheMenu() async throws {
        let size = CGSize(width: 380, height: 540)
        let window = TestSupport.makeWindow(size: size, root: menuHost(size: size))
        defer { window.close() }
        try await TestSupport.settle()

        try await TestSupport.click(95, 40, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 1)
        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        TestSupport.pump()
        try await TestSupport.settle()
        try await TestSupport.click(150, 40 + BananaMenuMetrics.inset + BananaMenuMetrics.rowHeight / 2, in: window)
        XCTAssertEqual(actions, [], "Leaving the app closes the menu")
    }

    func testDropdownDismissRunsWhenTheAppResignsActive() async throws {
        let size = CGSize(width: 420, height: 320)
        var openStates: [Bool] = []
        let content = ZStack(alignment: .topLeading) {
            BananaDropdownMenu(accent: .orange, sections: {
                [.actions([.init(title: "Close", symbol: "xmark") { self.actions.append("close") }])]
            }) { isOpen in
                Text("Menu")
                    .frame(width: 120, height: 32)
                    .task(id: isOpen) { openStates.append(isOpen) }
            }
            .padding(12)
        }
        .bananaContextMenuHost()

        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()
        try await TestSupport.click(72, 28, in: window)
        try await TestSupport.settle()
        XCTAssertEqual(openStates.last, true)
        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        TestSupport.pump()
        try await TestSupport.settle()
        XCTAssertEqual(openStates.last, false, "The dropdown's onDismiss runs when the app resigns active")
    }

    func testMenusFallBackToAPopoverWithoutAHost() async throws {
        let size = CGSize(width: 380, height: 540)
        let content = ZStack(alignment: .topLeading) {
            Color.blue.opacity(0.14)
            Button("first") { self.actions.append("first-tap") }
                .frame(width: 150, height: 40)
                .bananaContextMenu(accent: .green) {
                    [.actions([.init(title: "Open", symbol: "macwindow") { self.actions.append("first-open") }])]
                }
                .padding(20)
        }
        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()

        let before = TestSupport.extraVisibleWindows(besides: window).count
        try await TestSupport.click(95, 40, .rightMouseDown, in: window)
        try await TestSupport.settle(400)
        let popovers = TestSupport.extraVisibleWindows(besides: window)
        XCTAssertGreaterThan(popovers.count, before, "Without a host the same menu opens in a popover")
        if let popover = popovers.last {
            popover.makeKeyAndOrderFront(nil)
            let bounds = popover.contentView?.bounds ?? .zero
            try await TestSupport.sendClick(bounds.midX, min(36, bounds.midY), in: popover)
            XCTAssertEqual(actions, ["first-open"])
        }
        popovers.forEach { $0.close() }
    }

    func testEmptySectionsDoNotOpenAMenuOrPopover() async throws {
        let size = CGSize(width: 380, height: 240)
        let hosted = Color.blue
            .bananaContextMenu(accent: .green, sections: { [] })
            .bananaContextMenuHost(onOpen: { self.opens += 1 })
        let hostedWindow = TestSupport.makeWindow(size: size, root: hosted)
        defer { hostedWindow.close() }
        try await TestSupport.settle()
        try await TestSupport.click(40, 40, .rightMouseDown, in: hostedWindow)
        XCTAssertEqual(opens, 0)

        let bare = Color.blue.bananaContextMenu(accent: .green, sections: { [.rows([])] })
        let bareWindow = TestSupport.makeWindow(size: size, root: bare, origin: NSPoint(x: 500, y: 80))
        defer { bareWindow.close() }
        try await TestSupport.settle()
        let before = TestSupport.extraVisibleWindows(besides: bareWindow).count
        try await TestSupport.click(40, 40, .rightMouseDown, in: bareWindow)
        try await TestSupport.settle()
        XCTAssertEqual(TestSupport.extraVisibleWindows(besides: bareWindow).count, before)
    }

    func testDropdownWithoutAHostOpensAPopoverAndEmptySectionsStayClosed() async throws {
        let size = CGSize(width: 360, height: 240)
        var opened = false
        let content = VStack(alignment: .leading, spacing: 12) {
            BananaDropdownMenu(accent: .orange, sections: {
                [.actions([.init(title: "Copy", symbol: "doc.on.doc") { self.actions.append("copy") }])]
            }) {
                Text("Open").frame(width: 80, height: 28)
            }
            BananaDropdownMenu(accent: .orange, sections: { [] }) {
                Text("Empty").frame(width: 80, height: 28)
                    .onAppear { opened = true }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()
        XCTAssertTrue(opened)

        try await TestSupport.click(56, 30, in: window)
        try await TestSupport.settle(400)
        let popovers = TestSupport.extraVisibleWindows(besides: window)
        XCTAssertFalse(popovers.isEmpty, "A dropdown without a host uses a popover")
        popovers.forEach { $0.close() }

        let before = TestSupport.extraVisibleWindows(besides: window).count
        try await TestSupport.click(56, 70, in: window)
        try await TestSupport.settle()
        XCTAssertEqual(TestSupport.extraVisibleWindows(besides: window).count, before, "Empty dropdown sections stay closed")
    }

    func testCoveredRowDoesNotOpenAMenu() async throws {
        let size = CGSize(width: 380, height: 240)
        let content = ZStack(alignment: .topLeading) {
            Button("first") { self.actions.append("first-tap") }
                .frame(width: 150, height: 40)
                .bananaContextMenu(accent: .green) {
                    [.actions([.init(title: "Open", symbol: "macwindow") { self.actions.append("first-open") }])]
                }
                .padding(20)
            Color.black.opacity(0.4)
                .frame(width: 220, height: 90)
        }
        .bananaContextMenuHost(onOpen: { self.opens += 1 })

        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()
        try await TestSupport.click(95, 40, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 0, "A covered row never opens a menu")
        XCTAssertEqual(actions, [])
    }

    func testDaysOptionsAndDeleteFollowTheMenuRules() async throws {
        let size = CGSize(width: 380, height: 540)
        let page = BananaMenuPage.options(title: "Date", [
            .init(id: "pick", title: "Pick", color: .orange, isSelected: false) { self.actions.append("picked") }
        ])
        let content = Color.blue
            .bananaContextMenu(accent: .brown, sections: {
                [
                    .days(title: "미루기", [
                        .init(title: "내일", number: "25", caption: "금", command: .perform { self.actions.append("tomorrow") }),
                        .init(title: "날짜 선택", command: .open(page))
                    ]),
                    .options(title: "Priority", symbol: "flag", [
                        .init(title: "Low", command: .perform { self.actions.append("low") }),
                        .init(title: "High", isSelected: true, command: .perform { self.actions.append("high") })
                    ]),
                    .rows([.init(title: "Open", symbol: "macwindow", command: .perform { self.actions.append("open") })]),
                    .actions([.init(title: "Delete", symbol: "trash", destructive: true) { self.actions.append("delete") }])
                ]
            })
            .bananaContextMenuHost(onOpen: { self.opens += 1 })

        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()

        let clickPoint = CGPoint(x: 40, y: 60)
        try await TestSupport.click(clickPoint.x, clickPoint.y, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 1)

        let inset = BananaMenuMetrics.inset
        let row = BananaMenuMetrics.rowHeight
        let line = BananaMenuMetrics.dividerHeight
        // days 82, options 34 with no divider, then a divider, one row, divider, delete.
        let daysTop = clickPoint.y + inset
        try await TestSupport.click(90, daysTop + 24 + 4 + 27, in: window)
        XCTAssertEqual(actions, ["tomorrow"])

        try await TestSupport.click(clickPoint.x, clickPoint.y, .rightMouseDown, in: window)
        try await TestSupport.click(250, daysTop + 12, in: window)
        try await TestSupport.settle()
        try await TestSupport.click(150, daysTop + 12 + row / 2 + line + row / 2, in: window)
        XCTAssertEqual(actions, ["tomorrow", "picked"], "The date page sits on the title row")

        try await TestSupport.click(clickPoint.x, clickPoint.y, .rightMouseDown, in: window)
        // Days draw a divider after them; the options track itself has no divider before the next rows.
        let optionsY = daysTop + 82 + line + 17
        try await TestSupport.click(150, optionsY, in: window)
        XCTAssertEqual(actions.last, "low")

        try await TestSupport.click(clickPoint.x, clickPoint.y, .rightMouseDown, in: window)
        let deleteY = daysTop + 82 + 34 + line + row + line + row / 2
        try await TestSupport.click(150, deleteY, in: window)
        XCTAssertEqual(actions.last, "delete", "Delete stays last, below a hairline")
    }

    func testDisabledRowsAndSelectedOptionsDoNotRunAgain() async throws {
        let size = CGSize(width: 380, height: 540)
        let page = BananaMenuPage.options(title: "Apps", [
            .init(id: "mail", title: "Mail", color: .orange, isSelected: true) { self.actions.append("mail") },
            .init(id: "notes", title: "Notes", color: .blue, isSelected: false) { self.actions.append("notes") }
        ])
        let content = Color.blue
            .bananaContextMenu(accent: .brown, sections: {
                [
                    .rows([
                        .init(title: "Locked", symbol: "lock", enabled: false, command: .perform { self.actions.append("locked") }),
                        .init(title: "Apps", symbol: "macwindow", command: .open(page))
                    ]),
                    .actions([.init(title: "Open", symbol: "macwindow", enabled: false) { self.actions.append("open") }])
                ]
            })
            .bananaContextMenuHost()

        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()

        let row = BananaMenuMetrics.rowHeight
        try await TestSupport.click(40, 60, .rightMouseDown, in: window)
        try await TestSupport.click(150, 60 + BananaMenuMetrics.inset + row / 2, in: window)
        XCTAssertEqual(actions, [], "A disabled row does nothing")
        try await TestSupport.click(150, 60 + BananaMenuMetrics.inset + row * 1.5, in: window)
        try await TestSupport.settle()
        let selectedY = 60 + BananaMenuMetrics.inset + row * 1.5 + row / 2 + BananaMenuMetrics.dividerHeight + row / 2
        try await TestSupport.click(150, selectedY, in: window)
        XCTAssertEqual(actions, [], "Choosing the already selected option only closes the menu")
    }

    func testHeaderSubtitleMetersAndReadonlyDetails() async throws {
        let size = CGSize(width: 420, height: 520)
        var openStates: [Bool] = []
        let details = BananaMenuPage.details(title: "Processes", [
            .init(id: "idle", title: "idle", value: "0%", color: .gray),
            .init(id: "claude", title: "claude", value: "8%", color: .orange) { self.actions.append("inspect") }
        ])
        let content = ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.2)
            BananaDropdownMenu(accent: .orange, width: 276, alignment: .trailing, sections: {
                [
                    .header(.init(title: "Session", subtitle: "~/repo", badge: "running",
                                  subtitleAction: { self.actions.append("copy-subtitle") })),
                    .meters([
                        .init(title: "5-hour", value: "29%", progress: 1.4, tint: .orange),
                        .init(title: "Weekly", value: "0%", progress: -0.2)
                    ]),
                    .rows([.init(title: "Processes", symbol: "cpu", command: .open(details))])
                ]
            }) { isOpen in
                Text("Status")
                    .frame(width: 120, height: 32)
                    .task(id: isOpen) { openStates.append(isOpen) }
            }
            .padding(.top, 12)
            .padding(.trailing, 16)
        }
        .bananaContextMenuHost(onOpen: { self.opens += 1 })

        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()

        try await TestSupport.click(344, 28, in: window)
        XCTAssertEqual(opens, 1)
        let menuTop: CGFloat = 12 + 32 + 6
        let menuLeading: CGFloat = 420 - 16 - 276
        try await TestSupport.click(menuLeading + 48, menuTop + BananaMenuMetrics.inset + 34, in: window)
        XCTAssertEqual(actions, ["copy-subtitle"])
        XCTAssertEqual(openStates.last, true, "Copying the subtitle leaves the dropdown open")

        let processesY = menuTop + BananaMenuMetrics.inset + 46 + BananaMenuMetrics.dividerHeight
            + 72 + BananaMenuMetrics.dividerHeight + BananaMenuMetrics.rowHeight / 2
        try await TestSupport.click(menuLeading + 80, processesY, in: window)
        try await TestSupport.settle()
        let firstDetailY = processesY + BananaMenuMetrics.rowHeight / 2 + BananaMenuMetrics.dividerHeight + 13
        try await TestSupport.click(menuLeading + 80, firstDetailY, in: window)
        XCTAssertEqual(actions, ["copy-subtitle"], "A detail without an action is not a button")
        XCTAssertEqual(openStates.last, true)
        try await TestSupport.click(menuLeading + 80, firstDetailY + 26, in: window)
        XCTAssertEqual(actions, ["copy-subtitle", "inspect"])
        XCTAssertEqual(openStates.last, false)
    }

    func testHostEnabledFalseBlocksAndClosesMenus() async throws {
        let size = CGSize(width: 380, height: 240)
        let flag = HostEnabledFlag()
        let content = EnabledHost(flag: flag, onOpen: { self.opens += 1 }) {
            Color.blue
                .bananaContextMenu(accent: .green) {
                    [.actions([.init(title: "Open", symbol: "macwindow") { self.actions.append("open") }])]
                }
        }
        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()

        try await TestSupport.click(40, 40, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 1)
        flag.enabled = false
        try await TestSupport.settle()
        try await TestSupport.click(150, 40 + BananaMenuMetrics.inset + BananaMenuMetrics.rowHeight / 2, in: window)
        XCTAssertEqual(actions, [], "Turning the host off closes the open menu")

        try await TestSupport.click(40, 40, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 1, "A disabled host does not open another menu")
    }

    func testLongOptionListOpensAndKeepsItsFirstRowsClickable() async throws {
        let size = CGSize(width: 380, height: 540)
        let page = BananaMenuPage.options(title: "Apps", (0..<16).map { index in
            .init(id: "\(index)", title: "App \(index)", color: .orange, isSelected: false) {
                self.actions.append("app-\(index)")
            }
        })
        XCTAssertEqual(page.height, 270 + 36)
        let content = Color.blue
            .bananaContextMenu(accent: .brown, sections: {
                [.rows([.init(title: "Apps", symbol: "macwindow", command: .open(page))])]
            })
            .bananaContextMenuHost()
        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()

        try await TestSupport.click(40, 60, .rightMouseDown, in: window)
        try await TestSupport.click(150, 60 + BananaMenuMetrics.inset + BananaMenuMetrics.rowHeight / 2, in: window)
        try await TestSupport.settle()
        let firstOptionY = 60 + BananaMenuMetrics.inset + BananaMenuMetrics.rowHeight
            + BananaMenuMetrics.dividerHeight + BananaMenuMetrics.rowHeight / 2
        try await TestSupport.click(150, firstOptionY, in: window)
        XCTAssertEqual(actions, ["app-0"])
    }

    func testHostedMenuStillOpensAndChoosesWithoutWaitingOnMotion() async throws {
        let size = CGSize(width: 380, height: 240)
        let content = Color.blue
            .bananaContextMenu(accent: .green) {
                [.actions([.init(title: "Open", symbol: "macwindow") { self.actions.append("open") }])]
            }
            .bananaContextMenuHost(onOpen: { self.opens += 1 })
        let window = TestSupport.makeWindow(size: size, root: content)
        defer { window.close() }
        try await TestSupport.settle()
        try await TestSupport.click(40, 40, .rightMouseDown, in: window)
        XCTAssertEqual(opens, 1)
        try await TestSupport.click(150, 40 + BananaMenuMetrics.inset + BananaMenuMetrics.rowHeight / 2, in: window)
        XCTAssertEqual(actions, ["open"])
    }

    func testVoiceOverMoreActionNameComesFromTheTheme() {
        let previous = BananaMenuTheme.current
        defer { BananaMenuTheme.current = previous }
        BananaMenuTheme.current = BananaMenuTheme(moreLabel: "더 보기", backLabel: "뒤로")
        XCTAssertEqual(BananaMenuTheme.current.moreLabel, "더 보기")
        XCTAssertEqual(BananaMenuTheme.current.backLabel, "뒤로")
        XCTAssertEqual(BananaMenuTheme().moreLabel, "More")
        XCTAssertEqual(BananaMenuTheme().backLabel, "Back")
    }

    private func menuHost(size: CGSize) -> some View {
        Color.blue
            .bananaContextMenu(accent: .green) {
                [.actions([.init(title: "Open", symbol: "macwindow") { self.actions.append("open") }])]
            }
            .bananaContextMenuHost(onOpen: { self.opens += 1 })
            .frame(width: size.width, height: size.height)
    }

    private static func escapeEvent(in window: NSWindow, down: Bool) -> NSEvent {
        NSEvent.keyEvent(
            with: down ? .keyDown : .keyUp,
            location: .zero,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "\u{1b}",
            charactersIgnoringModifiers: "\u{1b}",
            isARepeat: false,
            keyCode: 53
        )!
    }
}
#endif
