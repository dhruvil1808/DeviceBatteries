import XCTest
@testable import BatteryCore

final class MergeTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func bt(_ name: String, _ level: Int, connected: Bool, at: Date) -> DeviceReading {
        DeviceReading(id: "bt:" + name, name: name, kind: .airpods, level: level, isCharging: nil,
                      isConnected: connected, updatedAt: at, source: "bluetooth")
    }
    func mac(at: Date) -> DeviceReading {
        DeviceReading(id: "mac", name: "Mac", kind: .mac, level: 58, isCharging: false,
                      isConnected: true, updatedAt: at, source: "iokit")
    }

    // C1: before the first bluetooth poll, stored bluetooth rows must survive untouched.
    func testBluetoothNotYetPolledKeepsStoredRows() {
        let stored = [mac(at: t0), bt("AirPods", 90, connected: false, at: t0)]
        let out = mergeReadings(previous: stored, mac: mac(at: t0 + 60), bluetooth: nil, now: t0 + 60)
        XCTAssertEqual(out.map(\.id), ["mac", "bt:AirPods"])
        XCTAssertEqual(out.last?.updatedAt, t0)
    }

    // C1: a disconnected device never seen before has an unknown age, not "now".
    func testFirstSeenDisconnectedIsUnknownAge() {
        let out = mergeReadings(previous: [], mac: nil, bluetooth: [bt("AirPods", 90, connected: false, at: t0)], now: t0)
        XCTAssertEqual(out.first?.updatedAt, .distantPast)
        XCTAssertEqual(ageText(out[0], now: t0), "unknown")
        XCTAssertTrue(isStale(out[0], now: t0))
    }

    func testMacFirstThenByKind() {
        let kb = DeviceReading(id: "bt:KB", name: "KB", kind: .keyboard, level: 50, isCharging: nil,
                               isConnected: true, updatedAt: t0, source: "bluetooth")
        let out = mergeReadings(previous: [], mac: mac(at: t0), bluetooth: [kb, bt("AirPods", 90, connected: true, at: t0)], now: t0)
        XCTAssertEqual(out.map(\.id), ["mac", "bt:AirPods", "bt:KB"])
    }
}
