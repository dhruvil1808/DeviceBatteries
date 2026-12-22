import XCTest
@testable import BatteryCore

final class BatteryHealthTests: XCTestCase {
    private func json(_ health: String) -> Data {
        Data(#"{"SPPowerDataType":[{"sppower_battery_charge_info":{}},{"sppower_battery_health_info":\#(health)}]}"#.utf8)
    }

    func testReadsWhatSystemSettingsShows() {
        let health = BatteryHealth.parse(json(#"{"sppower_battery_cycle_count":585,"sppower_battery_health":"Good","sppower_battery_health_maximum_capacity":"86%"}"#))
        XCTAssertEqual(health, BatteryHealth(maximumCapacity: 86, cycleCount: 585, needsService: false))
        XCTAssertEqual(health?.text, "86% health · 585 cycles")
    }

    func testServiceRecommended() {
        let health = BatteryHealth.parse(json(#"{"sppower_battery_cycle_count":1210,"sppower_battery_health":"Service Recommended","sppower_battery_health_maximum_capacity":"71%"}"#))
        XCTAssertEqual(health?.needsService, true)
        XCTAssertEqual(health?.text, "Service recommended · 71%")
    }

    func testOneCycle() {
        XCTAssertEqual(BatteryHealth(maximumCapacity: 100, cycleCount: 1, needsService: false).text, "100% health · 1 cycle")
    }

    func testMacsWithoutBatteryOrBrokenOutput() {
        XCTAssertNil(BatteryHealth.parse(Data(#"{"SPPowerDataType":[{"sppower_ac_charger_information":{}}]}"#.utf8)))
        XCTAssertNil(BatteryHealth.parse(Data("not json".utf8)))
        XCTAssertNil(BatteryHealth.parse(json(#"{"sppower_battery_cycle_count":5}"#)))
    }
}
