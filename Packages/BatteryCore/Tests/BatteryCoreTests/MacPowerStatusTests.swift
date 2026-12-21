import XCTest
@testable import BatteryCore

final class MacPowerStatusTests: XCTestCase {
    private func status(plugged: Bool = true, charging: Bool = false, level: Int = 90, toFull: Int? = nil) -> MacPowerStatus {
        MacPowerStatus(isPluggedIn: plugged, isCharging: charging, level: level, minutesToFull: toFull)
    }

    func testLines() {
        XCTAssertEqual(status(plugged: false).lines, ["Power Source: Battery"])
        XCTAssertEqual(status(charging: true, toFull: 66).lines, ["Power Source: Power Adapter", "1 hr 6 min until fully charged"])
        XCTAssertEqual(status(charging: true, toFull: 45).lines.last, "45 min until fully charged")
        XCTAssertEqual(status(charging: true, toFull: 120).lines.last, "2 hr until fully charged")
        XCTAssertEqual(status(charging: true, toFull: 700).lines.last, "More than 10 hours until fully charged")
        XCTAssertEqual(status(level: 100).lines.last, "Fully Charged")
        XCTAssertEqual(status(level: 80).lines.last, "Battery Is Not Charging")
    }

    // macOS reports -1 while it is still working the time out.
    func testUnknownTimeIsLeftOut() {
        XCTAssertEqual(status(charging: true, toFull: -1).lines, ["Power Source: Power Adapter"])
        XCTAssertEqual(status(charging: true, toFull: nil).lines, ["Power Source: Power Adapter"])
        XCTAssertEqual(status(charging: true, toFull: 0).lines, ["Power Source: Power Adapter"])
    }

    func testEnergyModeVisibility() {
        XCTAssertTrue(EnergyModeDisplay.always.isShown(isLowPower: false))
        XCTAssertFalse(EnergyModeDisplay.whenActive.isShown(isLowPower: false))
        XCTAssertTrue(EnergyModeDisplay.whenActive.isShown(isLowPower: true))
    }
}
