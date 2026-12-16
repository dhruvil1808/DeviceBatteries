import XCTest
@testable import BatteryCore

final class CarryForwardTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func r(_ id: String, _ level: Int, connected: Bool, at: Date) -> DeviceReading {
        DeviceReading(id: id, name: id, kind: .airpods, level: level, isCharging: nil,
                      isConnected: connected, updatedAt: at, source: "bluetooth")
    }

    func testDisconnectedUnchangedKeepsOldTimestamp() {
        let out = carryForward(previous: [r("a", 90, connected: false, at: t0)],
                               current: [r("a", 90, connected: false, at: t0 + 7200)])
        XCTAssertEqual(out.first?.updatedAt, t0)
    }

    func testDisconnectedChangedTakesNewTimestamp() {
        let out = carryForward(previous: [r("a", 90, connected: false, at: t0)],
                               current: [r("a", 80, connected: false, at: t0 + 60)])
        XCTAssertEqual(out.first?.updatedAt, t0 + 60)
    }

    func testConnectedAlwaysFresh() {
        let out = carryForward(previous: [r("a", 90, connected: true, at: t0)],
                               current: [r("a", 90, connected: true, at: t0 + 7200)])
        XCTAssertEqual(out.first?.updatedAt, t0 + 7200)
    }

    func testJustDisconnectedKeepsLastConnectedTime() {
        let out = carryForward(previous: [r("a", 90, connected: true, at: t0)],
                               current: [r("a", 90, connected: false, at: t0 + 600)])
        XCTAssertEqual(out.first?.updatedAt, t0)
    }
}
