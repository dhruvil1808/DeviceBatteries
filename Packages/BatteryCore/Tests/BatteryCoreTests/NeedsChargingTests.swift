import XCTest
@testable import BatteryCore

final class NeedsChargingTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func needs(_ level: Int, charging: Bool? = false, lowPower: Bool = false, age: TimeInterval = 0) -> Bool {
        needsCharging(displayItems([DeviceReading(id: "k", name: "K", kind: .keyboard, level: level, isCharging: charging,
                                                  isLowPower: lowPower, isConnected: true, updatedAt: now - age, source: "t")])[0], now: now)
    }

    func testNeedsCharging() {
        XCTAssertTrue(needs(20))
        XCTAssertTrue(needs(15, charging: nil))
        XCTAssertTrue(needs(15, lowPower: true))
        XCTAssertFalse(needs(21))
        XCTAssertFalse(needs(10, charging: true))
        XCTAssertFalse(needs(10, age: 7200))   // too old to say
    }
}
