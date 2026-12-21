import XCTest
@testable import BatteryCore

final class AccessoryParserTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func source(_ name: String, category: String, level: Int, extra: [String: Any] = [:]) -> [String: Any] {
        ["Name": name, "Accessory Category": category, "Current Capacity": level, "Max Capacity": 100,
         "Type": "Accessory Source", "Transport Type": "Bluetooth LE"].merging(extra) { _, b in b }
    }

    func testKeyboardAndMouse() {
        let rs = AccessoryParser.parse([source("MX Keys Mini", category: "Keyboard", level: 35),
                                        source("Logi M650 L", category: "Mouse", level: 65)], now: now)
        XCTAssertEqual(rs.map(\.id), ["bt:MX Keys Mini", "bt:Logi M650 L"])
        XCTAssertEqual(rs.map(\.level), [35, 65])
        XCTAssertEqual(rs.map(\.kind), [.keyboard, .mouse])
        XCTAssertTrue(rs.allSatisfy { $0.isConnected && $0.source == "bluetooth" && $0.updatedAt == now })
    }

    func testSkipsNonBluetoothCasesAndInvalid() {
        let rs = AccessoryParser.parse([
            source("InternalBattery-0", category: "", level: 68, extra: ["Type": "InternalBattery", "Transport Type": "Internal"]),
            source("AirPods Pro Case", category: "Audio Battery Case", level: 24, extra: ["Part Identifier": "Case"]),
            source("Bad Max", category: "Mouse", level: 50, extra: ["Max Capacity": 0]),
            source("Absent", category: "Mouse", level: 50, extra: ["Is Present": false]),
        ], now: now)
        XCTAssertEqual(rs, [])
    }

    // macOS 27: system_profiler lists connected mice/keyboards without any battery level.
    func testAddsDevicesProfilerHasNoLevelFor() {
        let mouse = AccessoryParser.parse([source("Logi M650 L", category: "Mouse", level: 65)], now: now)
        XCTAssertEqual(AccessoryParser.merge(profiler: [airpods], accessories: mouse), [airpods] + mouse)
    }

    var airpods: DeviceReading {
        DeviceReading(id: "bt:AirPods Pro", name: "AirPods Pro", kind: .airpods, level: 90,
                      subLevels: [SubLevel(label: "L", level: 90), SubLevel(label: "R", level: 95), SubLevel(label: "Case", level: 20)],
                      isCharging: nil, isConnected: false, updatedAt: now - 60, source: "bluetooth")
    }

    func liveAirPods(budsCharging: Bool, caseCharging: Bool) -> [DeviceReading] {
        AccessoryParser.parse([
            source("AirPods Pro Case", category: "Audio Battery Case", level: 31,
                   extra: ["Part Identifier": "Case", "Group Identifier": "G", "Is Charging": caseCharging]),
            source("AirPods Pro", category: "Headset", level: 100,
                   extra: ["Part Identifier": "Combined", "Group Identifier": "G", "Is Charging": budsCharging, "Vendor ID": 0x4C]),
        ], now: now)
    }

    // Buds and case report charging separately; live values replace system_profiler's cached ones.
    func testAirPodsAndCaseCharging() {
        let out = AccessoryParser.merge(profiler: [airpods], accessories: liveAirPods(budsCharging: false, caseCharging: true))
        XCTAssertEqual(out.count, 1)
        XCTAssertTrue(out[0].isConnected)
        XCTAssertEqual(out[0].updatedAt, now)
        let items = displayItems(out)
        XCTAssertEqual(items.map(\.level), [100, 31])
        XCTAssertEqual(items.map(\.isCharging), [false, true])
        XCTAssertEqual(displayItems(liveAirPods(budsCharging: true, caseCharging: false)).map(\.isCharging), [true, false])
    }

    // Once they stop reporting we can't know whether they still charge; the level's age is kept.
    func testChargingClearedWhenNoLongerReported() {
        let live = AccessoryParser.merge(profiler: [airpods], accessories: liveAirPods(budsCharging: true, caseCharging: true))
        let mouse = AccessoryParser.parse([source("Mouse", category: "Mouse", level: 65)], now: now + 60)
        var cached = live[0]
        cached.isConnected = false; cached.isCharging = nil; cached.updatedAt = now + 60
        cached.subLevels = cached.subLevels.map { SubLevel(label: $0.label, level: $0.level) }
        for poll in [mouse, mouse + [cached]] {
            let row = mergeReadings(previous: live, mac: nil, bluetooth: poll, wifi: [], now: now + 60).first { $0.kind == .airpods }
            XCTAssertEqual(row.map { displayItems([$0]).map(\.isCharging) }, [nil, nil])
            XCTAssertEqual(row?.updatedAt, now)
        }
    }
}
