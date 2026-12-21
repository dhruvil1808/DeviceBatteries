import XCTest
@testable import BatteryCore

final class FullBatteryTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func item(_ level: Int, charging: Bool?, kind: DeviceKind = .iphone, age: TimeInterval = 0) -> [DisplayItem] {
        displayItems([DeviceReading(id: "p", name: "Phone", kind: kind, level: level, isCharging: charging,
                                    isConnected: true, updatedAt: now - age, source: "t")])
    }

    func testRemindsOncePerCharge() {
        var r = FullBatteryReminder()
        XCTAssertEqual(r.due(item(99, charging: true), now: now), [])
        XCTAssertEqual(r.due(item(100, charging: true), now: now).map(\.id), ["p"])
        XCTAssertEqual(r.due(item(100, charging: true), now: now), [])
        XCTAssertEqual(r.due(item(60, charging: true), now: now), [])
        XCTAssertEqual(r.due(item(100, charging: false), now: now).count, 1)   // a full Mac says it isn't charging
    }

    func testNeedsToHaveBeenCharging() {
        var r = FullBatteryReminder()
        XCTAssertEqual(r.due(item(100, charging: true), now: now), [])         // already full when first seen
        XCTAssertEqual(r.due(item(97, charging: true), now: now), [])
        XCTAssertEqual(r.due(item(97, charging: false), now: now), [])         // unplugged before it was full
        XCTAssertEqual(r.due(item(100, charging: true), now: now), [])
    }

    func testOldReadingsAreIgnored() {
        var r = FullBatteryReminder(charging: ["p"])
        XCTAssertEqual(r.due(item(100, charging: true, age: 1000), now: now), [])
        XCTAssertEqual(r.charging, ["p"])
        XCTAssertEqual(r.due(item(100, charging: true), now: now).count, 1)
    }

    // Earbuds and Pencils charge whenever they're put away; topping up isn't news.
    func testTopUpsAreIgnored() {
        for kind in [DeviceKind.airpods, .pencil] {
            var r = FullBatteryReminder()
            _ = r.due(item(90, charging: true, kind: kind), now: now)
            XCTAssertEqual(r.due(item(100, charging: true, kind: kind), now: now), [])
            _ = r.due(item(80, charging: true, kind: kind), now: now)
            _ = r.due(item(95, charging: true, kind: kind), now: now)
            XCTAssertEqual(r.due(item(100, charging: true, kind: kind), now: now).count, 1)
        }
    }

    func testCaseIsNotATopUp() {
        func pods(_ level: Int) -> [DisplayItem] {
            displayItems([DeviceReading(id: "a", name: "Pods", kind: .airpods, level: 100,
                                        subLevels: [.init(label: "Case", level: level, isCharging: true)], isCharging: true,
                                        isConnected: true, updatedAt: now, source: "t")])
        }
        var r = FullBatteryReminder()
        _ = r.due(pods(95), now: now)
        XCTAssertEqual(r.due(pods(100), now: now).map(\.fullName), ["Pods Case"])
    }
}
