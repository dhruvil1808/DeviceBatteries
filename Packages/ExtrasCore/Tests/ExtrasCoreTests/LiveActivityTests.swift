import XCTest
@testable import ExtrasCore

final class LiveActivityTests: XCTestCase {
    func testVolumeMediaKeys() {
        XCTAssertEqual(VolumeKey(mediaKeyData: 0 << 16 | 0x0A << 8), VolumeKey(action: .up, isDown: true))
        XCTAssertEqual(VolumeKey(mediaKeyData: 1 << 16 | 0x0B << 8), VolumeKey(action: .down, isDown: false))
        XCTAssertEqual(VolumeKey(mediaKeyData: 7 << 16 | 0x0A << 8 | 1), VolumeKey(action: .mute, isDown: true))   // a repeat
        XCTAssertNil(VolumeKey(mediaKeyData: 2 << 16 | 0x0A << 8))   // brightness
        XCTAssertNil(VolumeKey(mediaKeyData: 16 << 16 | 0x0A << 8))   // play
    }

    func testVolumeOrdinaryKeys() {
        XCTAssertEqual(VolumeKey(keyCode: 72, isDown: true), VolumeKey(action: .up, isDown: true))
        XCTAssertEqual(VolumeKey(keyCode: 73, isDown: false), VolumeKey(action: .down, isDown: false))
        XCTAssertEqual(VolumeKey(keyCode: 74, isDown: true), VolumeKey(action: .mute, isDown: true))
        XCTAssertNil(VolumeKey(keyCode: 144, isDown: true))
    }

    func testTimerText() {
        XCTAssertEqual(timerText(0), "0:00")
        XCTAssertEqual(timerText(0.2), "0:01")   // a part of a second still left
        XCTAssertEqual(timerText(59), "0:59")
        XCTAssertEqual(timerText(299.5), "5:00")
        XCTAssertEqual(timerText(3600), "1:00:00")
        XCTAssertEqual(timerText(3725), "1:02:05")
        XCTAssertEqual(timerText(-4), "0:00")
    }

    func testAwakeText() {
        XCTAssertEqual(awakeText(remaining: nil), "On")
        XCTAssertEqual(awakeText(remaining: 30), "1m")
        XCTAssertEqual(awakeText(remaining: 59 * 60 + 1), "1h")
        XCTAssertEqual(awakeText(remaining: 42 * 60), "42m")
        XCTAssertEqual(awakeText(remaining: 3 * 3600), "3h")
    }
}
