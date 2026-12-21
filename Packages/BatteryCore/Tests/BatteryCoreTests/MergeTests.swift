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
        let out = mergeReadings(previous: stored, mac: mac(at: t0 + 60), bluetooth: nil, files: nil, now: t0 + 60)
        XCTAssertEqual(out.map(\.id), ["mac", "bt:AirPods"])
        XCTAssertEqual(out.last?.updatedAt, t0)
    }

    // C1: a disconnected device never seen before has an unknown age, not "now".
    func testFirstSeenDisconnectedIsUnknownAge() {
        let out = mergeReadings(previous: [], mac: nil, bluetooth: [bt("AirPods", 90, connected: false, at: t0)], files: nil, now: t0)
        XCTAssertEqual(out.first?.updatedAt, .distantPast)
        XCTAssertEqual(ageText(out[0], now: t0), "unknown")
        XCTAssertTrue(isStale(out[0], now: t0))
    }

    func testMacFirstThenByKind() {
        let kb = DeviceReading(id: "bt:KB", name: "KB", kind: .keyboard, level: 50, isCharging: nil,
                               isConnected: true, updatedAt: t0, source: "bluetooth")
        let out = mergeReadings(previous: [], mac: mac(at: t0), bluetooth: [kb, bt("AirPods", 90, connected: true, at: t0)], files: nil, now: t0)
        XCTAssertEqual(out.map(\.id), ["mac", "bt:AirPods", "bt:KB"])
    }

    func phone(_ name: String, _ level: Int, kind: DeviceKind = .iphone, at: Date) -> DeviceReading {
        DeviceReading(id: "file:" + name.lowercased(), name: name, kind: kind, level: level, isCharging: false,
                      isConnected: true, updatedAt: at, source: "icloud")
    }

    func testFilesNotYetScannedKeepsStoredPhoneRows() {
        let stored = [phone("iPhone", 50, at: t0)]
        let out = mergeReadings(previous: stored, mac: nil, bluetooth: [], files: nil, now: t0 + 60)
        XCTAssertEqual(out, stored)
    }

    func testFilesReplacePhoneRows() {
        let out = mergeReadings(previous: [phone("iPhone", 50, at: t0)], mac: nil, bluetooth: [],
                                files: [phone("iPhone", 40, at: t0 + 60)], now: t0 + 60)
        XCTAssertEqual(out.map(\.level), [40])
    }

    func testDeletedFileRemovesRow() {
        let out = mergeReadings(previous: [phone("iPad", 50, kind: .ipad, at: t0)], mac: nil, bluetooth: [],
                                files: [], now: t0 + 60)
        XCTAssertEqual(out, [])
    }

    func testOrderMacPhoneIpadThenBluetooth() {
        let out = mergeReadings(previous: [], mac: mac(at: t0), bluetooth: [bt("AirPods", 90, connected: true, at: t0)],
                                files: [phone("iPad", 70, kind: .ipad, at: t0), phone("iPhone", 60, at: t0)], now: t0)
        XCTAssertEqual(out.map(\.id), ["mac", "file:iphone", "file:ipad", "bt:AirPods"])
    }

    func testPendingFileKeepsStoredRow() {
        let stored = [phone("iPhone", 50, at: t0), phone("iPad", 70, kind: .ipad, at: t0)]
        let out = mergeReadings(previous: stored, mac: nil, bluetooth: [], files: [],
                                pendingFileIDs: ["file:iphone"], now: t0 + 60)
        XCTAssertEqual(out.map(\.id), ["file:iphone"])
    }

    // After sleep, Bluetooth can answer with no devices before it's back up: keep what we had, with its age.
    func testEmptyBluetoothPollKeepsStoredRows() {
        let stored = [bt("AirPods", 100, connected: false, at: t0)]
        let out = mergeReadings(previous: stored, mac: nil, bluetooth: [], files: nil, now: t0 + 600)
        XCTAssertEqual(out, stored)
    }

    // macOS stops reporting AirPods when they're away, while a mouse still reports: keep the last known level.
    func testDeviceMissingFromPollKeepsLastKnownRow() {
        let stored = [bt("AirPods", 100, connected: true, at: t0)]
        let out = mergeReadings(previous: stored, mac: nil, bluetooth: [bt("Mouse", 65, connected: true, at: t0 + 600)],
                                files: nil, now: t0 + 600)
        XCTAssertEqual(out.map(\.id), ["bt:AirPods", "bt:Mouse"])
        XCTAssertEqual(out.first?.updatedAt, t0)
        XCTAssertEqual(out.first?.isConnected, false)
    }

    // Unpaired devices don't stay forever.
    func testDeviceMissingForAWeekIsDropped() {
        let week: TimeInterval = 7 * 86400
        let out = mergeReadings(previous: [bt("Old", 50, connected: false, at: t0)], mac: nil,
                                bluetooth: [bt("Mouse", 65, connected: true, at: t0 + week + 1)], files: nil, now: t0 + week + 1)
        XCTAssertEqual(out.map(\.id), ["bt:Mouse"])
    }
}
