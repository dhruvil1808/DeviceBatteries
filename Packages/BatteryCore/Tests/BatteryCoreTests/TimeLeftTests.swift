import XCTest
@testable import BatteryCore

final class TimeLeftTests: XCTestCase {
    func testText() {
        XCTAssertEqual(TimeLeft(minutesToEmpty: 0, minutesToFull: 290, isCharging: true, isPluggedIn: true)?.text, "4h 50m to full")
        XCTAssertEqual(TimeLeft(minutesToEmpty: 300, minutesToFull: 0, isCharging: false, isPluggedIn: false)?.text, "5h left")
        XCTAssertEqual(TimeLeft(minutesToEmpty: 42, minutesToFull: nil, isCharging: false, isPluggedIn: false)?.text, "42m left")
    }

    func testNothingToSay() {
        XCTAssertNil(TimeLeft(minutesToEmpty: -1, minutesToFull: 0, isCharging: false, isPluggedIn: false))   // still working it out
        XCTAssertNil(TimeLeft(minutesToEmpty: 0, minutesToFull: 65_535, isCharging: true, isPluggedIn: true))
        XCTAssertNil(TimeLeft(minutesToEmpty: 300, minutesToFull: 60, isCharging: false, isPluggedIn: true))   // full, or paused at a limit
        XCTAssertNil(TimeLeft(minutesToEmpty: nil, minutesToFull: nil, isCharging: true, isPluggedIn: true))
    }
}
