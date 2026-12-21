import XCTest
@testable import BatteryCore

final class EarbudTests: XCTestCase {
    private func pods(_ left: Int, _ right: Int, case caseLevel: Int? = 60, level: Int = 90) -> DisplayItem {
        let subs = [SubLevel(label: "L", level: left), SubLevel(label: "R", level: right)]
            + (caseLevel.map { [SubLevel(label: "Case", level: $0)] } ?? [])
        return displayItems([DeviceReading(id: "a", name: "Pods", kind: .airpods, level: level, subLevels: subs, isCharging: false,
                                           isConnected: true, updatedAt: .now, source: "t")])[0]
    }

    func testDifferentLevelsAreShown() {
        XCTAssertEqual(pods(80, 45).level, 45)
        XCTAssertEqual(pods(80, 45).earbudText, "L 80% · R 45%")
        XCTAssertEqual(pods(80, 45, case: nil).level, 45)   // case not reported
        XCTAssertNil(pods(80, 80).earbudText)
    }

    func testReminderNamesTheLowerSide() {
        XCTAssertEqual(pods(80, 20).reminderText, "Right earbud: 20% left. Charge it soon.")
        XCTAssertEqual(pods(15, 40).reminderText, "Left earbud: 15% left. Charge it soon.")
        XCTAssertEqual(pods(20, 20).reminderText, "20% left. Charge it soon.")
    }

    func testCaseHasNoEarbudText() {
        let r = DeviceReading(id: "a", name: "Pods", kind: .airpods, level: 45,
                              subLevels: [.init(label: "L", level: 80), .init(label: "R", level: 45), .init(label: "Case", level: 12)],
                              isCharging: false, isConnected: true, updatedAt: .now, source: "t")
        let chargingCase = displayItems([r])[1]
        XCTAssertNil(chargingCase.earbudText)
        XCTAssertEqual(chargingCase.reminderText, "12% left. Charge it soon.")
    }
}
