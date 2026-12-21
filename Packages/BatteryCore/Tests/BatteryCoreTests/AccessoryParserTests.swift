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
    func testFillsOnlyDevicesProfilerHasNoLevelFor() {
        let airpods = DeviceReading(id: "bt:AirPods Pro", name: "AirPods Pro", kind: .airpods, level: 90,
                                    subLevels: [SubLevel(label: "L", level: 90)], isCharging: nil,
                                    isConnected: false, updatedAt: now, source: "bluetooth")
        let accessories = AccessoryParser.parse([source("AirPods Pro", category: "Headset", level: 100),
                                                 source("Logi M650 L", category: "Mouse", level: 65)], now: now)
        let out = AccessoryParser.fillMissing(in: [airpods], from: accessories)
        XCTAssertEqual(out.first, airpods)
        XCTAssertEqual(out.map(\.id), ["bt:AirPods Pro", "bt:Logi M650 L"])
    }
}
