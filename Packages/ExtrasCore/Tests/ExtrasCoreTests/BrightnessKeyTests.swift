import XCTest
@testable import ExtrasCore

final class BrightnessKeyTests: XCTestCase {
    func testMediaKeys() {
        XCTAssertEqual(BrightnessKey(mediaKeyData: 2 << 16 | 0x0A00), .init(isUp: true, isDown: true))
        XCTAssertEqual(BrightnessKey(mediaKeyData: 3 << 16 | 0x0B00), .init(isUp: false, isDown: false))
        XCTAssertEqual(BrightnessKey(mediaKeyData: 3 << 16 | 0x0A01), .init(isUp: false, isDown: true))   // held
        XCTAssertNil(BrightnessKey(mediaKeyData: 0 << 16 | 0x0A00))   // volume up
        XCTAssertNil(BrightnessKey(mediaKeyData: 2 << 16))
    }

    func testOrdinaryKeys() {
        XCTAssertEqual(BrightnessKey(keyCode: 144, isDown: true), .init(isUp: true, isDown: true))
        XCTAssertEqual(BrightnessKey(keyCode: 145, isDown: false), .init(isUp: false, isDown: false))
        XCTAssertNil(BrightnessKey(keyCode: 0, isDown: true))
    }

    func testSteps() {
        XCTAssertEqual(brightnessStep(from: 0.5, up: true, isFine: false), 9 / 16)
        XCTAssertEqual(brightnessStep(from: 0.5, up: false, isFine: false), 7 / 16)
        XCTAssertEqual(brightnessStep(from: 0.5, up: true, isFine: true), 33 / 64)
        XCTAssertEqual(brightnessStep(from: 1, up: true, isFine: false), 1)
        XCTAssertEqual(brightnessStep(from: 0, up: false, isFine: false), 0)
        XCTAssertEqual(brightnessStep(from: 0.02, up: false, isFine: false), 0)
    }

    func testEveryStepIsReachedOnAMonitorWithWholePercents() {
        for isFine in [false, true] {
            for up in [true, false] {
                var level = up ? 0.0 : 1.0, presses = 0
                while level != (up ? 1 : 0), presses < 100 {
                    level = (brightnessStep(from: level, up: up, isFine: isFine) * 100).rounded() / 100
                    presses += 1
                }
                XCTAssertEqual(presses, isFine ? 64 : 16)
            }
        }
    }

    func testMicrophoneShortcut() {
        XCTAssertEqual(keyAction(.m, .windows, enabled: [.microphone], hasCutFiles: false), .muteMicrophone)
        XCTAssertNil(keyAction(.m, .windows, enabled: [], hasCutFiles: false))
        XCTAssertNil(keyAction(.m, .command, enabled: [.microphone], hasCutFiles: false))
    }
}
