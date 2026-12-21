import XCTest
@testable import ExtrasCore

final class NewShortcutTests: XCTestCase {
    func testMicrophone() {
        XCTAssertEqual(keyAction(.m, .windows, enabled: [.microphone], hasCutFiles: false), .muteMicrophone)
        XCTAssertNil(keyAction(.m, .windows, enabled: [], hasCutFiles: false))
        XCTAssertNil(keyAction(.m, .command, enabled: [.microphone], hasCutFiles: false))
    }

    func testClipboardIsNotAPaste() {
        let all = Set(Shortcut.allCases)
        XCTAssertEqual(keyAction(.v, .windows, enabled: all, hasCutFiles: true), .openClipboard)
        XCTAssertEqual(keyAction(.v, .command, enabled: all, hasCutFiles: true), .moveFiles)
        XCTAssertNil(keyAction(.v, .command, enabled: all, hasCutFiles: false))
        XCTAssertNil(keyAction(.v, .windows, enabled: all.subtracting([.clipboard]), hasCutFiles: false))
    }
}
