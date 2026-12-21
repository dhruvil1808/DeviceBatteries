import XCTest
@testable import BatteryCore

final class BatterySwitchTests: XCTestCase {
    func testOnUntilTurnedOff() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let s = BatterySwitch(marker: folder.appendingPathComponent("off"))
        XCTAssertTrue(s.isOn)
        try s.set(true)
        try s.set(false)
        try s.set(false)
        XCTAssertFalse(s.isOn)
        try s.set(true)
        XCTAssertTrue(s.isOn)
    }
}
