import XCTest
@testable import BatteryCore

final class LowPowerTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func message(_ name: String, _ active: String) -> String {
        "(<_BCPowerSourceController: 0x1>) Found device: <BCBatteryDevice: 0x2; vendor = Apple; productIdentifier = 0; parts = (null); identifier = 1; matchIdentifier = (null); name = \(name); groupName =InternalBattery-0; percentCharge = 67; lowBattery = NO; lowPowerModeActive = \(active); connected = YES; charging = YES; >"
    }

    func testParsesLogMessage() {
        XCTAssertEqual(LowPowerLog.parse(message("Alex’s iPhone", "YES")), .init(name: "Alex’s iPhone", isLowPower: true))
        XCTAssertEqual(LowPowerLog.parse(message("Alex’s Apple Watch", "NO")), .init(name: "Alex’s Apple Watch", isLowPower: false))
        XCTAssertNil(LowPowerLog.parse(message("Alex’s iPhone", "MAYBE")))
        XCTAssertNil(LowPowerLog.parse("low power mode='1'"))
    }

    func reading(_ name: String) -> DeviceReading {
        DeviceReading(id: "file:" + name.lowercased(), name: name, kind: .iphone, level: 60, isCharging: false,
                      isConnected: true, updatedAt: t0, source: "wifi")
    }

    func testTrackerAppliesByNameAndExpires() {
        var tracker = LowPowerTracker()
        let output = Data(#"{"name":"iPhone","isLowPower":true}"#.utf8) + Data("\n{\"na".utf8)
        XCTAssertTrue(tracker.record(output, now: t0))
        XCTAssertFalse(tracker.record(Data(), now: t0))
        XCTAssertEqual(tracker.apply(to: [reading("iPhone"), reading("iPad")], now: t0 + 60).map(\.isLowPower), [true, nil])
        // An hour without news: don't keep claiming it.
        XCTAssertEqual(tracker.apply(to: [reading("iPhone")], now: t0 + 3601).map(\.isLowPower), [nil])
    }

    // After a restart, stored rows say what was last known until the next check.
    func testTrackerRestoresStoredRows() {
        var stored = reading("iPhone"), mac = reading("Mac")
        stored.isLowPower = true
        mac.id = "mac"; mac.isLowPower = true
        let tracker = LowPowerTracker(stored: [stored, mac, reading("iPad")])
        XCTAssertEqual(tracker.apply(to: [reading("iPhone"), reading("iPad")], now: t0 + 60).map(\.isLowPower), [true, nil])
        XCTAssertEqual(tracker.apply(to: [reading("iPhone")], now: t0 + 3601).map(\.isLowPower), [nil])
    }

    private func pencil(_ percent: Int = 80, connected: String = "YES", category: String = "Pencil") -> String {
        "Found device: <BCBatteryDevice: 0x2; vendor = Apple; name = Apple Pencil; groupName =Apple Pencil; percentCharge = \(percent); lowBattery = NO; lowPowerModeActive = NO; connected = \(connected); charging = YES; internal = NO; accessoryCategory = \(category); >"
    }

    func testParsesPencil() {
        XCTAssertEqual(PencilLog.parse(pencil()), PencilLog(level: 80, isCharging: true))
        XCTAssertNil(PencilLog.parse(pencil(connected: "NO")))
        XCTAssertNil(PencilLog.parse(pencil(-1)))
        XCTAssertNil(PencilLog.parse(pencil(category: "Headphone")))
        XCTAssertNil(PencilLog.parse(message("Alex’s iPad", "YES")))
    }

    // Each iPad has its own Pencil row, kept across restarts like the iPad's.
    func testPencilReading() {
        let output = Data(#"{"name":"iPad","isLowPower":true}"#.utf8) + Data("\n".utf8)
            + Data(#"{"level":80,"isCharging":true,"iPad":"Alex’s iPad"}"#.utf8)
        let r = PencilLog.readings(output, now: t0)
        XCTAssertEqual(r.map(\.id), ["file:alex’s ipad pencil"])
        XCTAssertEqual(r.map(\.name), ["Apple Pencil"])
        XCTAssertEqual(r.map(\.kind), [.pencil])
        XCTAssertEqual(r.map(\.level), [80])
        XCTAssertEqual(r.map(\.isCharging), [true])
        XCTAssertEqual(mergeReadings(previous: r, mac: nil, bluetooth: nil, wifi: [], now: t0 + 60).map(\.id), r.map(\.id))
    }

    func testFindsTheIPadItself() {
        XCTAssertTrue(LowPowerLog.isDeviceItself("<BCBatteryDevice: 0x2; name = iPad; internal = YES; powerSource = YES; >"))
        XCTAssertFalse(LowPowerLog.isDeviceItself(pencil()))
    }
}
