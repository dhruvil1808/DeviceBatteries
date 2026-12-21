import XCTest
@testable import ExtrasCore

final class MonitorMessagesTests: XCTestCase {
    private func reply(current: Int, max: Int, result: UInt8 = 0, code: UInt8 = 0x10) -> [UInt8] {
        let bytes: [UInt8] = [0x6E, 0x88, 0x02, result, code, 0, UInt8(max >> 8), UInt8(max & 255), UInt8(current >> 8), UInt8(current & 255)]
        return bytes + [bytes.reduce(0x50, ^)]
    }

    func testMessages() {
        XCTAssertEqual(MonitorMessages.setBrightness(50), [0x84, 0x03, 0x10, 0x00, 0x32, 0x9A])
        XCTAssertEqual(MonitorMessages.setBrightness(300)[3...4], [0x01, 0x2C])
        XCTAssertEqual(MonitorMessages.setBrightness(-5)[3...4], [0, 0])
        XCTAssertEqual(MonitorMessages.askForBrightness(checksumCoversOffset: true), [0x82, 0x01, 0x10, 0xAC])
        XCTAssertEqual(MonitorMessages.askForBrightness(checksumCoversOffset: false), [0x82, 0x01, 0x10, 0xFD])
    }

    func testReply() {
        XCTAssertEqual(MonitorMessages.level(from: reply(current: 75, max: 100)), .init(current: 75, max: 100))
        XCTAssertEqual(MonitorMessages.level(from: reply(current: 300, max: 1000)), .init(current: 300, max: 1000))
        XCTAssertEqual(MonitorMessages.level(from: reply(current: 120, max: 100)), .init(current: 100, max: 100))
    }

    func testBadReplies() {
        XCTAssertNil(MonitorMessages.level(from: []))
        XCTAssertNil(MonitorMessages.level(from: [UInt8](repeating: 0, count: 11)))
        XCTAssertNil(MonitorMessages.level(from: reply(current: 5, max: 0)))
        XCTAssertNil(MonitorMessages.level(from: reply(current: 5, max: 100, result: 1)))
        XCTAssertNil(MonitorMessages.level(from: reply(current: 5, max: 100, code: 0x12)))
        var damaged = reply(current: 5, max: 100); damaged[9] = 6
        XCTAssertNil(MonitorMessages.level(from: damaged))
    }

    func testIdentity() {
        let edid = Data([0, 255, 255, 255, 255, 255, 255, 0, 0x10, 0xAC, 0x34, 0x12, 1, 2, 0, 0, 9, 9])
        XCTAssertEqual(MonitorIdentity(edid: edid), .init(vendor: 0x10AC, model: 0x1234, serial: 0x0201))
        XCTAssertNil(MonitorIdentity(edid: Data([1, 2, 3])))
        XCTAssertNil(MonitorIdentity(edid: Data(count: 128)))
    }
}
