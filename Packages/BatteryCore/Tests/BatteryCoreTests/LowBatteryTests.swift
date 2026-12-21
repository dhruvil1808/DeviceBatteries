import XCTest
@testable import BatteryCore

final class LowBatteryTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func phone(_ level: Int, charging: Bool? = false, age: TimeInterval = 0) -> [DisplayItem] {
        displayItems([DeviceReading(id: "p", name: "Phone", kind: .iphone, level: level, isCharging: charging,
                                    isConnected: true, updatedAt: now - age, source: "t")])
    }

    func testRemindsOnceUntilCharged() {
        var r = LowBatteryReminder()
        XCTAssertEqual(r.due(phone(21), limit: .at20, now: now), [])
        XCTAssertEqual(r.due(phone(20), limit: .at20, now: now).map(\.id), ["p"])
        XCTAssertEqual(r.due(phone(19), limit: .at20, now: now), [])
        XCTAssertEqual(r.due(phone(22), limit: .at20, now: now), [])   // a wobbling level isn't a charge
        XCTAssertEqual(r.due(phone(20), limit: .at20, now: now), [])
        XCTAssertEqual(r.due(phone(80), limit: .at20, now: now), [])
        XCTAssertEqual(r.due(phone(20), limit: .at20, now: now).map(\.id), ["p"])
    }

    func testChargingIsNotReminded() {
        var r = LowBatteryReminder()
        XCTAssertEqual(r.due(phone(5, charging: true), limit: .at20, now: now), [])
        XCTAssertEqual(r.due(phone(6), limit: .at20, now: now).count, 1)          // unplugged while still low
        XCTAssertEqual(r.due(phone(5, charging: true), limit: .at20, now: now), [])
        XCTAssertEqual(r.due(phone(5, charging: nil), limit: .at20, now: now).count, 1)
    }

    func testOldReadingsAndOffAreIgnored() {
        var r = LowBatteryReminder()
        XCTAssertEqual(r.due(phone(5, age: 1000), limit: .at20, now: now), [])
        XCTAssertEqual(r.due(phone(5), limit: .off, now: now), [])
        XCTAssertEqual(r.due(phone(15), limit: .at10, now: now), [])
        XCTAssertEqual(r.due(phone(5), limit: .at10, now: now).count, 1)
    }

    func testRemembersAcrossRestarts() {
        var r = LowBatteryReminder(reminded: ["p"])
        XCTAssertEqual(r.due(phone(10), limit: .at20, now: now), [])
        XCTAssertEqual(r.reminded, ["p"])
    }

    func testBudsAndCaseAreSeparate() {
        let pods = displayItems([DeviceReading(id: "a", name: "Pods", kind: .airpods, level: 90,
                                               subLevels: [SubLevel(label: "Left", level: 90), SubLevel(label: "Case", level: 12)],
                                               isCharging: false, isConnected: true, updatedAt: now, source: "t")])
        var r = LowBatteryReminder()
        XCTAssertEqual(r.due(pods, limit: .at20, now: now).map(\.fullName), ["Pods Case"])
    }

    func testSavedLimit() {
        XCTAssertEqual(LowBatteryLimit(saved: nil), .at20)
        XCTAssertEqual(LowBatteryLimit(saved: 0), .off)
        XCTAssertEqual(LowBatteryLimit(saved: 17), .at20)
    }
}
