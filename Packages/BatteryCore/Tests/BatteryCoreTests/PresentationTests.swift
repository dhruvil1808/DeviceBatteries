import XCTest
@testable import BatteryCore

final class PresentationTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    // Apple's rule: green, red at 20 % and below.
    func testLevelBand() {
        XCTAssertEqual(LevelBand(level: 100), .good)
        XCTAssertEqual(LevelBand(level: 21), .good)
        XCTAssertEqual(LevelBand(level: 20), .low)
        XCTAssertEqual(LevelBand(level: 0), .low)
    }

    // Yellow in Low Power Mode, but a low battery always stays red.
    func testLowPowerBand() {
        XCTAssertEqual(LevelBand(level: 60, isLowPower: true), .lowPower)
        XCTAssertEqual(LevelBand(level: 21, isLowPower: true), .lowPower)
        XCTAssertEqual(LevelBand(level: 20, isLowPower: true), .low)
        XCTAssertEqual(LevelBand(level: 60, isLowPower: false), .good)
    }

    // Rows stored by older versions don't have the field.
    func testDecodesReadingWithoutLowPower() throws {
        let json = #"{"id":"mac","name":"Mac","kind":"mac","level":50,"subLevels":[],"isConnected":true,"updatedAt":0,"source":"iokit"}"#
        XCTAssertNil(try JSONDecoder().decode(DeviceReading.self, from: Data(json.utf8)).isLowPower)
    }

    func testSymbols() {
        XCTAssertEqual(DeviceKind.mac.symbolName, "laptopcomputer")
        XCTAssertEqual(DeviceKind.iphone.symbolName, "iphone")
        XCTAssertEqual(DeviceKind.ipad.symbolName, "ipad")
        XCTAssertEqual(DeviceKind.watch.symbolName, "applewatch")
        XCTAssertEqual(DeviceKind.airpods.symbolName, "airpodspro")
        XCTAssertEqual(DeviceKind.headphones.symbolName, "headphones")
        XCTAssertEqual(DeviceKind.keyboard.symbolName, "keyboard")
        XCTAssertEqual(DeviceKind.mouse.symbolName, "computermouse")
        XCTAssertEqual(DeviceKind.other.symbolName, "circle")
    }

    func reading(_ kind: DeviceKind = .iphone, level: Int = 50, age: TimeInterval = 0,
                 subs: [SubLevel] = [], charging: Bool? = false) -> DeviceReading {
        DeviceReading(id: "x", name: "Thing", kind: kind, level: level, subLevels: subs, isCharging: charging,
                      isConnected: true, updatedAt: now.addingTimeInterval(-age), source: "t")
    }

    // Ages are shown only once a reading is older than 15 min.
    func testShowsAgeOnlyWhenOld() {
        XCTAssertFalse(showsAge(reading(age: 900), now: now))
        XCTAssertTrue(showsAge(reading(age: 901), now: now))
        var unknown = reading(); unknown.updatedAt = .distantPast
        XCTAssertTrue(showsAge(unknown, now: now))
    }

    func testPlainDeviceIsOneItem() {
        let items = displayItems([reading(level: 64, charging: true)])
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].title, "Thing")
        XCTAssertEqual(items[0].level, 64)
        XCTAssertEqual(items[0].symbol, "iphone")
        XCTAssertEqual(items[0].isCharging, true)
    }

    // AirPods: buds (lower of L/R) and case as two items, like Apple's widget.
    func testAirPodsSplitIntoBudsAndCase() {
        let ap = reading(.airpods, level: 90, subs: [.init(label: "L", level: 100), .init(label: "R", level: 90),
                                                      .init(label: "Case", level: 74)], charging: nil)
        let items = displayItems([ap])
        XCTAssertEqual(items.map(\.title), ["Thing", "Case"])
        XCTAssertEqual(items.map(\.level), [90, 74])
        XCTAssertEqual(items.map(\.symbol), ["airpodspro", "airpodspro.chargingcase.wireless.fill"])
        XCTAssertEqual(Set(items.map(\.id)).count, 2)
        XCTAssertEqual(items[1].reading, ap)
    }

    func testAirPodsWithoutCaseIsOneItem() {
        let ap = reading(.airpods, level: 80, subs: [.init(label: "L", level: 80), .init(label: "R", level: 85)])
        XCTAssertEqual(displayItems([ap]).count, 1)
    }
}
