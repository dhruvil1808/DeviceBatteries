import XCTest
@testable import BatteryCore

final class CheckFrequencyTests: XCTestCase {
    func testLowPowerCheckFrequency() {
        XCTAssertEqual(LowPowerCheck.every10.interval, 600)
        XCTAssertNil(LowPowerCheck.off.interval)
        XCTAssertEqual(LowPowerCheck.allCases.filter(\.usesMoreBattery), [.every3, .every5])
        // Nothing saved yet, or a value this version doesn't know.
        XCTAssertEqual(LowPowerCheck(saved: nil), .every10)
        XCTAssertEqual(LowPowerCheck(saved: 7), .every10)
        XCTAssertEqual(LowPowerCheck(saved: 0), .off)
    }

    func testBatteryCheckFrequency() {
        XCTAssertEqual(BatteryCheck.minute.interval, 60)
        XCTAssertEqual(BatteryCheck.allCases.filter(\.usesMoreBattery), [.seconds15, .seconds30])
        XCTAssertEqual(BatteryCheck(saved: nil), .minute)
        XCTAssertEqual(BatteryCheck(saved: 1), .minute)
        XCTAssertEqual(BatteryCheck(saved: 300), .minutes5)
    }
}
