import SwiftUI
import XCTest
@testable import BananaUI

final class MenuLayoutTests: XCTestCase {
    func testContextPlacementOpensLeftWhenOnlyTheLeftFits() {
        let menu = CGSize(width: 200, height: 82), panel = CGSize(width: 380, height: 540)
        let place = BananaMenuPlacement.resolve(clickPoint: CGPoint(x: 300, y: 120), menuSize: menu, containerSize: panel)
        XCTAssertTrue(place.opensLeft)
        XCTAssertFalse(place.opensUp)
        XCTAssertEqual(place.leadingPadding, 100)
        XCTAssertEqual(place.verticalPadding, 120)
    }

    func testContextPlacementPicksASideWhenNeitherFits() {
        let menu = CGSize(width: 200, height: 82), panel = CGSize(width: 220, height: 540)
        let right = BananaMenuPlacement.resolve(clickPoint: CGPoint(x: 160, y: 40), menuSize: menu, containerSize: panel)
        XCTAssertTrue(right.opensLeft, "A click on the right half opens left")
        XCTAssertGreaterThanOrEqual(right.leadingPadding, 8)
        XCTAssertLessThanOrEqual(right.leadingPadding + menu.width, panel.width - 8)

        let left = BananaMenuPlacement.resolve(clickPoint: CGPoint(x: 40, y: 40), menuSize: menu, containerSize: panel)
        XCTAssertFalse(left.opensLeft, "A click on the left half opens right")
        XCTAssertGreaterThanOrEqual(left.leadingPadding, 8)
    }

    func testContextPlacementClampsATallMenuAndOpensUpFromTheLowerHalf() {
        let menu = CGSize(width: 200, height: 400), panel = CGSize(width: 380, height: 300)
        let lower = BananaMenuPlacement.resolve(clickPoint: CGPoint(x: 40, y: 220), menuSize: menu, containerSize: panel)
        XCTAssertTrue(lower.opensUp)
        XCTAssertGreaterThanOrEqual(lower.verticalPadding, 8)

        let upper = BananaMenuPlacement.resolve(clickPoint: CGPoint(x: 40, y: 40), menuSize: menu, containerSize: panel)
        XCTAssertFalse(upper.opensUp)
        XCTAssertGreaterThanOrEqual(upper.verticalPadding, 8)
    }

    func testDropdownPlacementHonorsLeadingAndCenterAlignment() {
        let menu = CGSize(width: 200, height: 120), panel = CGSize(width: 480, height: 540)
        let trigger = CGRect(x: 140, y: 20, width: 80, height: 30)

        let leading = BananaMenuPlacement.resolve(anchor: trigger, menuSize: menu, containerSize: panel, alignment: .leading)
        XCTAssertEqual(leading.leadingPadding, trigger.minX)
        XCTAssertFalse(leading.opensLeft)
        XCTAssertEqual(leading.verticalPadding, trigger.maxY + 6)

        let center = BananaMenuPlacement.resolve(anchor: trigger, menuSize: menu, containerSize: panel, alignment: .center)
        XCTAssertEqual(center.leadingPadding, trigger.midX - menu.width / 2)
        XCTAssertFalse(center.opensUp)
    }

    func testDropdownPlacementPicksTheLargerSideWhenNeitherFits() {
        let menu = CGSize(width: 200, height: 300), panel = CGSize(width: 480, height: 360)
        let nearTop = CGRect(x: 40, y: 20, width: 80, height: 24)
        let below = BananaMenuPlacement.resolve(anchor: nearTop, menuSize: menu, containerSize: panel)
        XCTAssertFalse(below.opensUp, "More room below than above")
        XCTAssertGreaterThanOrEqual(below.verticalPadding, 8)

        let nearBottom = CGRect(x: 40, y: 310, width: 80, height: 24)
        let above = BananaMenuPlacement.resolve(anchor: nearBottom, menuSize: menu, containerSize: panel)
        XCTAssertTrue(above.opensUp, "More room above than below")
        XCTAssertGreaterThanOrEqual(above.verticalPadding, 8)
    }

    func testDaysOptionsAndDestructiveHeights() {
        let row = BananaMenuMetrics.rowHeight, line = BananaMenuMetrics.dividerHeight, inset = BananaMenuMetrics.inset * 2
        let day = BananaMenuChoice(title: "내일", number: "25", caption: "금", command: .perform {})
        let open = BananaMenuAction(title: "Open", symbol: "macwindow") {}
        let delete = BananaMenuAction(title: "Delete", symbol: "trash", destructive: true) {}

        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.days(title: "미루기", [day])]), 82 + inset)
        XCTAssertEqual(
            BananaMenuSection.maximumHeight(for: [
                .options(title: "Priority", symbol: "flag", [
                    .init(title: "Low", command: .perform {}),
                    .init(title: "High", command: .perform {})
                ]),
                .rows([.init(title: "Open", symbol: "macwindow", command: .perform {})])
            ]),
            34 + row + inset,
            "An options track sits with the rows below it and draws no divider"
        )
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.actions([delete])]), row + inset,
                       "A destructive-only group has no divider")
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.actions([open, delete])]), row * 2 + line + inset)
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.header(.init(title: "Session"))]), 30 + inset)
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.header(.init(title: "Session", subtitle: "~/repo"))]), 46 + inset)
        XCTAssertEqual(BananaMenuSection.maximumHeight(for: [.meters([
            .init(title: "5-hour", value: "29%", progress: 0.29),
            .init(title: "Weekly", value: "89%", progress: 0.89)
        ])]), 30 + 8 + 30 + 4 + inset)
    }

    func testDaysPageUnfoldsFromTheTitleRow() {
        let page = BananaMenuPage.options(title: "Date", [
            .init(id: "pick", title: "Pick", color: .orange, isSelected: false) {}
        ])
        let day = BananaMenuChoice(title: "내일", number: "25", caption: "금", command: .perform {})
        let pick = BananaMenuChoice(title: "날짜 선택", command: .open(page))
        let sections: [BananaMenuSection] = [.days(title: "미루기", [day, pick])]
        let expected = BananaMenuMetrics.inset + 12 - BananaSubmenuMetrics.collapsedHeight / 2 + page.panelHeight
        XCTAssertEqual(BananaMenuSection.unfoldedHeight(for: sections), max(BananaMenuSection.maximumHeight(for: sections), expected))
    }

    func testLongOptionAndDetailPagesCapTheirListHeight() {
        let options = BananaMenuPage.options(title: "Apps", (0..<20).map { index in
            .init(id: "\(index)", title: "App \(index)", color: .orange, isSelected: false) {}
        })
        XCTAssertEqual(options.height, 270 + 36)
        XCTAssertEqual(options.panelHeight, 270 + BananaMenuMetrics.rowHeight + BananaMenuMetrics.dividerHeight + BananaMenuMetrics.inset * 2)

        let details = BananaMenuPage.details(title: "Processes", (0..<20).map { index in
            .init(id: "\(index)", title: "p\(index)", value: "1%")
        }, footer: "+ 2 idle")
        XCTAssertEqual(details.height, 270 + 36)
    }

    func testMenuMetrics() {
        XCTAssertEqual(BananaMenuMetrics.width, 252)
        XCTAssertEqual(BananaMenuMetrics.inset, 10)
        XCTAssertEqual(BananaMenuMetrics.dividerHeight, 17)
        #if os(iOS)
        XCTAssertEqual(BananaMenuMetrics.rowHeight, 44)
        #else
        XCTAssertEqual(BananaMenuMetrics.rowHeight, 30)
        #endif
    }
}
