import XCTest
@testable import ExtrasCore

final class KeyboardLightTests: XCTestCase {
    func testTurnedAllTheWayDownIsNotKeptOff() {
        // macOS calls the light suppressed at 0 even in a dim room; the slider must stay usable.
        XCTAssertFalse(keyboardIsKeptOff(isAutomatic: true, isSuppressed: true, isBrightRoom: false, level: 0))
    }

    func testBrightRoomKeepsItOff() {
        XCTAssertTrue(keyboardIsKeptOff(isAutomatic: true, isSuppressed: true, isBrightRoom: true, level: 0))
        XCTAssertTrue(keyboardIsKeptOff(isAutomatic: true, isSuppressed: false, isBrightRoom: true, level: 0))
        XCTAssertTrue(keyboardIsKeptOff(isAutomatic: true, isSuppressed: true, isBrightRoom: false, level: 0.4))
    }

    func testWithoutAutoNothingKeepsItOff() {
        XCTAssertFalse(keyboardIsKeptOff(isAutomatic: false, isSuppressed: true, isBrightRoom: true, level: 0))
    }
}
