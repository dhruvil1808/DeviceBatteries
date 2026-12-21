import XCTest
@testable import ExtrasCore

final class SwitcherTests: XCTestCase {
    func testStartsAtThePreviousWindow() {
        XCTAssertEqual(SwitcherSelection(count: 5, backward: false).index, 1)
        XCTAssertEqual(SwitcherSelection(count: 5, backward: true).index, 4)
        XCTAssertEqual(SwitcherSelection(count: 1, backward: false).index, 0)
        XCTAssertEqual(SwitcherSelection(count: 0, backward: true).index, 0)
    }

    func testGoesAround() {
        var s = SwitcherSelection(count: 3, backward: false)
        s.move(by: 1); XCTAssertEqual(s.index, 2)
        s.move(by: 1); XCTAssertEqual(s.index, 0)
        s.move(by: -1); XCTAssertEqual(s.index, 2)
        var none = SwitcherSelection(count: 0, backward: false)
        none.move(by: 1); XCTAssertEqual(none.index, 0)
    }

    func testRows() {
        var s = SwitcherSelection(count: 7, backward: false)   // rows of 4 and 3
        s.select(3); s.moveRow(by: 1, columns: 4); XCTAssertEqual(s.index, 6)
        s.moveRow(by: 1, columns: 4); XCTAssertEqual(s.index, 6)
        s.moveRow(by: -1, columns: 4); XCTAssertEqual(s.index, 2)
        s.moveRow(by: -1, columns: 4); XCTAssertEqual(s.index, 2)
        s.select(9); XCTAssertEqual(s.index, 2)
    }

    func testColumns() {
        XCTAssertEqual(switcherColumns(count: 3, tile: 200, width: 1200), 3)
        XCTAssertEqual(switcherColumns(count: 6, tile: 200, width: 1200), 6)
        XCTAssertEqual(switcherColumns(count: 7, tile: 200, width: 1200), 4)
        XCTAssertEqual(switcherColumns(count: 13, tile: 200, width: 1200), 5)
        XCTAssertEqual(switcherColumns(count: 0, tile: 200, width: 1200), 1)
        XCTAssertEqual(switcherColumns(count: 3, tile: 200, width: 100), 1)
    }

    func testOrder() {
        XCTAssertEqual(switcherOrder([1, 2, 3, 4], frontToBack: [3, 9, 1]), [3, 1, 2, 4])
    }

    func testKeys() {
        XCTAssertEqual(keyAction(.tab, .option, enabled: [.windows], hasCutFiles: false), .switchWindows(backward: false))
        XCTAssertEqual(keyAction(.tab, [.option, .shift], enabled: [.windows], hasCutFiles: false), .switchWindows(backward: true))
        XCTAssertNil(keyAction(.tab, .command, enabled: [.windows], hasCutFiles: false))
        XCTAssertNil(keyAction(.tab, .option, enabled: [], hasCutFiles: false))
    }
}
