import XCTest
@testable import BatteryCore

final class ShortNamesTests: XCTestCase {
    func testLeavesOutTheOwner() {
        XCTAssertEqual(shortNames(["Alex’s MacBook Air", "Alex's iPhone", "Mary Ann’s Apple Watch", "Case", "MX Keys Mini"]),
                       ["MacBook Air", "iPhone", "Apple Watch", "Case", "MX Keys Mini"])
    }

    func testKeepsNamesThatWouldLookTheSame() {
        XCTAssertEqual(shortNames(["Alex’s iPhone", "Sam’s iPhone", "Alex’s iPad"]), ["Alex’s iPhone", "Sam’s iPhone", "iPad"])
        XCTAssertEqual(shortNames(["Alex’s iPhone", "iPhone"]), ["Alex’s iPhone", "iPhone"])
    }

    func testOddNames() {
        XCTAssertEqual(shortNames(["", "’s iPhone", "Alex’s ", "Levi’s"]), ["", "’s iPhone", "Alex’s ", "Levi’s"])
    }
}
