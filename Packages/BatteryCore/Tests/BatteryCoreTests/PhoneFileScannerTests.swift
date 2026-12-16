import XCTest
@testable import BatteryCore

final class PhoneFileScannerTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func write(_ name: String, level: Int, date: String = "2026-12-16T16:40:00Z", in folder: URL? = nil) throws {
        let json = #"{"name":"\#(name)","model":"iPhone","level":\#(level),"charging":"No","date":"\#(date)"}"#
        try Data(json.utf8).write(to: (folder ?? dir).appendingPathComponent("\(name).json"))
    }

    func testReadsJSONFiles() throws {
        try write("iPhone", level: 42)
        let rs = PhoneFileScanner(folders: [dir]).scan().readings
        XCTAssertEqual(rs.map(\.level), [42])
    }

    func testMissingFolderGivesEmpty() {
        XCTAssertEqual(PhoneFileScanner(folders: [dir.appendingPathComponent("nope")]).scan().readings, [])
    }

    func testPlaceholderKeepsLastGoodReading() throws {
        let scanner = PhoneFileScanner(folders: [dir])
        try write("iPhone", level: 42)
        XCTAssertEqual(scanner.scan().readings.first?.level, 42)
        try FileManager.default.removeItem(at: dir.appendingPathComponent("iPhone.json"))
        try Data().write(to: dir.appendingPathComponent(".iPhone.json.icloud"))
        XCTAssertEqual(scanner.scan().readings.first?.level, 42)
    }

    func testCorruptFileKeepsLastGoodReading() throws {
        let scanner = PhoneFileScanner(folders: [dir])
        try write("iPhone", level: 42)
        _ = scanner.scan()
        try Data("{\"name\":".utf8).write(to: dir.appendingPathComponent("iPhone.json"))
        XCTAssertEqual(scanner.scan().readings.first?.level, 42)
    }

    func testDeletedFileDropsRow() throws {
        let scanner = PhoneFileScanner(folders: [dir])
        try write("iPhone", level: 42)
        _ = scanner.scan()
        try FileManager.default.removeItem(at: dir.appendingPathComponent("iPhone.json"))
        XCTAssertEqual(scanner.scan().readings, [])
    }

    func testSameDeviceInTwoFoldersKeepsNewest() throws {
        let other = dir.appendingPathComponent("other")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        try write("iPhone", level: 42, date: "2026-12-16T16:40:00Z")
        try write("iPhone", level: 30, date: "2026-12-16T17:40:00Z", in: other)
        let rs = PhoneFileScanner(folders: [dir, other]).scan().readings
        XCTAssertEqual(rs.map(\.level), [30])
    }

    // Review I2: after a relaunch there is no in-memory last-good; the device must be reported as pending.
    func testPlaceholderOnFreshScannerIsPending() throws {
        try Data().write(to: dir.appendingPathComponent(".Alex’s iPhone.json.icloud"))
        let result = PhoneFileScanner(folders: [dir]).scan()
        XCTAssertEqual(result.readings, [])
        XCTAssertEqual(result.pendingIDs, ["file:alex’s iphone"])
    }

    func testCorruptFileOnFreshScannerIsPending() throws {
        try Data("{".utf8).write(to: dir.appendingPathComponent("iPad.json"))
        XCTAssertEqual(PhoneFileScanner(folders: [dir]).scan().pendingIDs, ["file:ipad"])
    }
}
