#if os(macOS)
import XCTest
@testable import BananaUI

final class IslandTests: XCTestCase {
    private func geometry(_ rest: BananaIslandRest, notch: CGSize = CGSize(width: 185, height: 38),
                          cardWidth: CGFloat = 356, screenWidth: CGFloat = 1800) -> BananaIslandGeometry {
        BananaIslandGeometry(rest: rest, notch: notch, cardWidth: cardWidth, screenWidth: screenWidth, valueHeight: 97)
    }

    func testBarSitsBesideTheNotchAndLeavesRoomForTheLine() {
        XCTAssertEqual(geometry(.bar(showsLine: true)).restSize, CGSize(width: 356, height: 46))
        XCTAssertEqual(geometry(.bar(showsLine: false)).restSize, CGSize(width: 356, height: 38))
        XCTAssertEqual(geometry(.bar(showsLine: true)).openSize, CGSize(width: 356, height: 185))
    }

    func testBarWithoutANotchIsShort() {
        let bar = geometry(.bar(showsLine: true), notch: .zero)
        XCTAssertFalse(bar.hasNotch)
        XCTAssertEqual(bar.restSize, CGSize(width: 248, height: 30))
        XCTAssertEqual(bar.restRadius, 15)
    }

    func testPeekAndCardRest() {
        XCTAssertEqual(geometry(.peek(valueHeight: 60)).restSize.height, 98)
        XCTAssertEqual(geometry(.card).restSize, geometry(.card).openSize)
    }

    func testCardStaysWithinTheScreen() {
        XCTAssertEqual(geometry(.card, cardWidth: 580, screenWidth: 500).cardWidth, 484)
    }

    /// Turning play into pause must not replace the button under the pointer.
    func testPrimaryButtonKeepsItsIdentity() {
        let play = BananaIslandButton(title: "Play", symbol: "play.fill", role: .primary) {}
        let pause = BananaIslandButton(title: "Pause", symbol: "pause.fill", role: .primary) {}
        XCTAssertEqual(play.id, pause.id)
    }
}
#endif
