import XCTest
@testable import BatteryCore

final class EarbudTests: XCTestCase {
    private func pods(_ left: Int, _ right: Int, case caseLevel: Int? = 60, level: Int = 90) -> DisplayItem {
        let subs = [SubLevel(label: "L", level: left), SubLevel(label: "R", level: right)]
            + (caseLevel.map { [SubLevel(label: "Case", level: $0)] } ?? [])
        return displayItems([DeviceReading(id: "a", name: "Pods", kind: .airpods, level: level, subLevels: subs, isCharging: false,
                                           isConnected: true, updatedAt: .now, source: "t")])[0]
    }

    func testBothSidesAreShown() {
        XCTAssertEqual(pods(80, 45).level, 45)
        XCTAssertEqual(pods(80, 45).earbudText, "L 80% · R 45%")
        XCTAssertEqual(pods(80, 45, case: nil).level, 45)   // case not reported
        XCTAssertEqual(pods(80, 80).earbudText, "L 80% · R 80%")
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

    // macOS's live source sometimes has only a combined level; system_profiler's sides may be cached.
    func testProfilerSidesFillInOnlyWhenTheyMatchTheLiveLevel() {
        func row(_ level: Int, _ subs: [SubLevel]) -> DeviceReading {
            DeviceReading(id: "a", name: "Pods", kind: .airpods, level: level, subLevels: subs, isCharging: false,
                          isConnected: true, updatedAt: .distantFuture, source: "bluetooth")
        }
        let profiler = row(45, [.init(label: "L", level: 80), .init(label: "R", level: 45), .init(label: "Case", level: 60)])
        func merged(_ live: Int) -> [String] {
            AccessoryParser.merge(profiler: [profiler], accessories: [row(live, [])])[0].subLevels.map(\.label)
        }
        XCTAssertEqual(merged(45), ["L", "R", "Case"])
        XCTAssertEqual(merged(30), ["Case"])
    }
}
