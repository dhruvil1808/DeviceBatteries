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
        let rs = PhoneFileScanner(folders: [dir], looseFolders: []).scan().readings
        XCTAssertEqual(rs.map(\.level), [42])
    }

    func testMissingFolderGivesEmpty() {
        XCTAssertEqual(PhoneFileScanner(folders: [dir.appendingPathComponent("nope")], looseFolders: []).scan().readings, [])
    }

    func testPlaceholderKeepsLastGoodReading() throws {
        let scanner = PhoneFileScanner(folders: [dir], looseFolders: [])
        try write("iPhone", level: 42)
        XCTAssertEqual(scanner.scan().readings.first?.level, 42)
        try FileManager.default.removeItem(at: dir.appendingPathComponent("iPhone.json"))
        try Data().write(to: dir.appendingPathComponent(".iPhone.json.icloud"))
        XCTAssertEqual(scanner.scan().readings.first?.level, 42)
    }

    func testCorruptFileKeepsLastGoodReading() throws {
        let scanner = PhoneFileScanner(folders: [dir], looseFolders: [])
        try write("iPhone", level: 42)
        _ = scanner.scan()
        try Data("{\"name\":".utf8).write(to: dir.appendingPathComponent("iPhone.json"))
        XCTAssertEqual(scanner.scan().readings.first?.level, 42)
    }

    func testDeletedFileDropsRow() throws {
        let scanner = PhoneFileScanner(folders: [dir], looseFolders: [])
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
        let rs = PhoneFileScanner(folders: [dir, other], looseFolders: []).scan().readings
        XCTAssertEqual(rs.map(\.level), [30])
    }

    // Review I2: after a relaunch there is no in-memory last-good; the device must be reported as pending.
    func testPlaceholderOnFreshScannerIsPending() throws {
        try Data().write(to: dir.appendingPathComponent(".Alex’s iPhone.json.icloud"))
        let result = PhoneFileScanner(folders: [dir], looseFolders: []).scan()
        XCTAssertEqual(result.readings, [])
        XCTAssertEqual(result.pendingIDs, ["file:alex’s iphone"])
    }

    func testCorruptFileOnFreshScannerIsPending() throws {
        try Data("{".utf8).write(to: dir.appendingPathComponent("iPad.json"))
        XCTAssertEqual(PhoneFileScanner(folders: [dir], looseFolders: []).scan().pendingIDs, ["file:ipad"])
    }

    // A shortcut saved without the subfolder lands in the Shortcuts root, among unrelated files.
    func testLooseFolderAcceptsBatteryFilesOnly() throws {
        try write("DeviceBattery", level: 35)
        try Data(#"{"some":"other shortcut data"}"#.utf8).write(to: dir.appendingPathComponent("Other.json"))
        try Data("{".utf8).write(to: dir.appendingPathComponent("Broken.json"))
        let result = PhoneFileScanner(folders: [], looseFolders: [dir]).scan()
        XCTAssertEqual(result.readings.map(\.level), [35])
        XCTAssertEqual(result.pendingIDs, [])
    }

    // Wherever the shortcut saves inside the Shortcuts folder (e.g. Shortcuts/Shortcuts/X.json), find it.
    func testLooseFolderSearchesSubfolders() throws {
        let nested = dir.appendingPathComponent("Shortcuts/Deeper")
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        try write("DeviceBatteries", level: 35, in: dir.appendingPathComponent("Shortcuts"))
        try write("iPad", level: 70, in: nested)
        let levels = PhoneFileScanner(folders: [], looseFolders: [dir]).scan().readings.map(\.level).sorted()
        XCTAssertEqual(levels, [35, 70])
    }

    // Security: never read big or non-regular files from the shared iCloud folder.
    func testOversizeFileIgnored() throws {
        let pad = String(repeating: " ", count: 70_000)
        let json = #"{"name":"Big","model":"iPhone","level":50,\#(pad)"date":"2026-12-16T16:40:00Z"}"#
        try Data(json.utf8).write(to: dir.appendingPathComponent("Big.json"))
        let result = PhoneFileScanner(folders: [dir], looseFolders: []).scan()
        XCTAssertEqual(result.readings, [])
        XCTAssertEqual(result.pendingIDs, [])
    }

    func testSymlinkIgnored() throws {
        let target = dir.appendingPathComponent("real.txt")
        try Data(#"{"name":"Linked","model":"iPhone","level":50}"#.utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: dir.appendingPathComponent("Linked.json"), withDestinationURL: target)
        XCTAssertEqual(PhoneFileScanner(folders: [dir], looseFolders: []).scan().readings, [])
    }
}
