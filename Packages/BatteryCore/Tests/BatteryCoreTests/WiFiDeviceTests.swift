import XCTest
@testable import BatteryCore

final class WiFiDeviceTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testParsesPhoneAndWatch() {
        let out = """
        {"udid":"U1","name":"Alex’s iPhone","model":"iPhone17,2","level":63,"charging":true,"watches":[{"name":"Alex’s Apple Watch","model":"Watch7,18","level":81,"charging":false}]}
        """
        let r = WiFiDeviceParser.parse(Data(out.utf8), now: t0)
        XCTAssertEqual(r.udids, ["U1"])
        // Changing these ids would lose saved orders.
        XCTAssertEqual(r.readings.map(\.id), ["file:alex’s iphone", "file:alex’s apple watch"])
        XCTAssertEqual(r.readings.map(\.kind), [.iphone, .watch])
        XCTAssertEqual(r.readings.map(\.level), [63, 81])
        XCTAssertEqual(r.readings.map(\.isCharging), [true, false])
        XCTAssertTrue(r.readings.allSatisfy { $0.source == "wifi" && $0.updatedAt == t0 })
    }

    // The helper may be killed mid-line: keep the complete lines.
    func testSkipsBrokenLinesAndBadLevels() {
        let out = """
        {"udid":"U1","name":"iPad","model":"iPad14,1","level":40}
        {"udid":"U2","name":"X","model":"iPhone1,1","level":140}
        {"udid":"U3","na
        """
        let r = WiFiDeviceParser.parse(Data(out.utf8), now: t0)
        XCTAssertEqual(r.readings.map(\.name), ["iPad"])
        XCTAssertEqual(r.readings.first?.kind, .ipad)
        XCTAssertNil(r.readings.first?.isCharging)
        XCTAssertEqual(r.udids, ["U1"])
    }

    func row(_ level: Int, _ source: String, at: Date) -> DeviceReading {
        DeviceReading(id: "file:iphone", name: "iPhone", kind: .iphone, level: level, isCharging: false,
                      isConnected: true, updatedAt: at, source: source)
    }

    func testNewReadingReplacesStoredRow() {
        let new = row(40, "wifi", at: t0 + 60)
        XCTAssertEqual(mergeReadings(previous: [row(50, "wifi", at: t0)], mac: nil, bluetooth: nil, wifi: [new], now: t0 + 60), [new])
    }

    // The last reading (also one stored by an older version) survives until the device answers, for up to a week.
    func testStoredRowKeptThenExpires() {
        for source in ["wifi", "icloud"] {
            let stored = row(40, source, at: t0)
            XCTAssertEqual(mergeReadings(previous: [stored], mac: nil, bluetooth: nil, wifi: [], now: t0 + 600), [stored])
            XCTAssertEqual(mergeReadings(previous: [stored], mac: nil, bluetooth: nil, wifi: [stored], now: t0 + 8 * 86400), [])
        }
    }
}
