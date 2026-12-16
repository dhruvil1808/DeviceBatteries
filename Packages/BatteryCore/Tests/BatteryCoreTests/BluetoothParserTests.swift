import XCTest
@testable import BatteryCore

final class BluetoothParserTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func fixture() throws -> [DeviceReading] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "bluetooth", withExtension: "json", subdirectory: "Fixtures"))
        return BluetoothParser.parse(try Data(contentsOf: url), now: now)
    }

    func testAirPodsFromNotConnected() throws {
        let r = try XCTUnwrap(try fixture().first { $0.name == "Alex’s AirPods Pro" })
        XCTAssertEqual(r.kind, .airpods)
        XCTAssertEqual(r.level, 100)
        XCTAssertEqual(r.subLevels, [SubLevel(label: "L", level: 100), SubLevel(label: "R", level: 100),
                                     SubLevel(label: "Case", level: 74)])
        XCTAssertFalse(r.isConnected)
        XCTAssertEqual(r.id, "bt:Alex’s AirPods Pro")
        XCTAssertEqual(r.source, "bluetooth")
        XCTAssertNil(r.isCharging)
    }

    func testKeyboardMain() throws {
        let r = try XCTUnwrap(try fixture().first { $0.name == "MX Keys Mini" })
        XCTAssertEqual(r.level, 57)
        XCTAssertEqual(r.kind, .keyboard)
        XCTAssertTrue(r.isConnected)
    }

    func testSkipsDevicesWithoutBattery() throws {
        let names = Set(try fixture().map(\.name))
        for n in ["Echo-26X", "Alex’s iPhone", "DUALSHOCK 4 Wireless Controller", "Logi M650 L"] {
            XCTAssertFalse(names.contains(n), n)
        }
    }

    func testLevelParsing() throws {
        let rs = try fixture()
        XCTAssertEqual(rs.first { $0.name == "Test Mouse" }?.level, 5)
        XCTAssertEqual(rs.first { $0.name == "Test Mouse" }?.kind, .mouse)
        XCTAssertNil(rs.first { $0.name == "Broken Pad" })
        XCTAssertNil(rs.first { $0.name == "Empty Pad" })
    }

    func testGarbageDataReturnsEmpty() {
        XCTAssertEqual(BluetoothParser.parse(Data("nope".utf8), now: now), [])
        XCTAssertEqual(BluetoothParser.parse(Data("{}".utf8), now: now), [])
    }

    // I2: same device in both sections → one row, connected wins.
    func testDuplicateIDsPreferConnected() throws {
        let json = #"{"SPBluetoothDataType":[{"device_connected":[{"Pad":{"device_batteryLevelMain":"40%"}}],"device_not_connected":[{"Pad":{"device_batteryLevelMain":"90%"}}]}]}"#
        let rs = BluetoothParser.parse(Data(json.utf8), now: now)
        XCTAssertEqual(rs.count, 1)
        XCTAssertEqual(rs.first?.level, 40)
        XCTAssertEqual(rs.first?.isConnected, true)
    }
}
