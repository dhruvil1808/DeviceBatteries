import XCTest
@testable import BatteryCore

final class ModelStoreTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func reading(level: Int = 80, age: TimeInterval = 0, id: String = "mac") -> DeviceReading {
        DeviceReading(id: id, name: "MacBook", kind: .mac, level: level, subLevels: [],
                      isCharging: false, isConnected: true,
                      updatedAt: now.addingTimeInterval(-age), source: "test")
    }

    func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathComponent("readings.json")
    }

    func testAgeText() {
        XCTAssertEqual(ageText(reading(age: 30), now: now), "now")
        XCTAssertEqual(ageText(reading(age: 300), now: now), "5 min ago")
        XCTAssertEqual(ageText(reading(age: 7200), now: now), "2 h ago")
        XCTAssertEqual(ageText(reading(age: 3 * 86400), now: now), "3 d ago")
    }

    func testStale() {
        XCTAssertFalse(isStale(reading(age: 3599), now: now))
        XCTAssertTrue(isStale(reading(age: 3601), now: now))
    }

    func testStoreRoundTrip() throws {
        let store = ReadingsStore(url: tempURL())
        let rs = [reading(), reading(level: 40, id: "bt:AirPods")]
        XCTAssertTrue(try store.save(rs))
        XCTAssertEqual(store.load(), rs)
    }

    func testSaveUnchangedReturnsFalse() throws {
        let url = tempURL()
        let store = ReadingsStore(url: url)
        XCTAssertTrue(try store.save([reading(age: 60)]))
        let mtime = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
        XCTAssertFalse(try store.save([reading(age: 0)]))
        let mtime2 = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
        XCTAssertEqual(mtime, mtime2)
    }

    func testSaveUnchangedButHeartbeatDueWrites() throws {
        let store = ReadingsStore(url: tempURL())
        XCTAssertTrue(try store.save([reading(age: 601)]))
        XCTAssertTrue(try store.save([reading(age: 0)]))
        XCTAssertEqual(store.load().first?.updatedAt, now)
    }

    func testSaveChangedReturnsTrue() throws {
        let store = ReadingsStore(url: tempURL())
        XCTAssertTrue(try store.save([reading(level: 80)]))
        XCTAssertTrue(try store.save([reading(level: 79)]))
        XCTAssertEqual(store.load().first?.level, 79)
    }

    func testLoadCorruptReturnsEmpty() throws {
        let url = tempURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{".utf8).write(to: url)
        XCTAssertEqual(ReadingsStore(url: url).load(), [])
        XCTAssertEqual(ReadingsStore(url: tempURL()).load(), [])
    }
}
