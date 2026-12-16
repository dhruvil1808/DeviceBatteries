import XCTest
@testable import BatteryCore

final class PresentationTests: XCTestCase {
    func testLevelBand() {
        XCTAssertEqual(LevelBand(level: 100), .good)
        XCTAssertEqual(LevelBand(level: 21), .good)
        XCTAssertEqual(LevelBand(level: 20), .low)
        XCTAssertEqual(LevelBand(level: 11), .low)
        XCTAssertEqual(LevelBand(level: 10), .critical)
        XCTAssertEqual(LevelBand(level: 0), .critical)
    }

    func testSymbols() {
        XCTAssertEqual(DeviceKind.mac.symbolName, "laptopcomputer")
        XCTAssertEqual(DeviceKind.iphone.symbolName, "iphone")
        XCTAssertEqual(DeviceKind.ipad.symbolName, "ipad")
        XCTAssertEqual(DeviceKind.watch.symbolName, "applewatch")
        XCTAssertEqual(DeviceKind.airpods.symbolName, "airpodspro")
        XCTAssertEqual(DeviceKind.headphones.symbolName, "headphones")
        XCTAssertEqual(DeviceKind.keyboard.symbolName, "keyboard")
        XCTAssertEqual(DeviceKind.mouse.symbolName, "computermouse")
        XCTAssertEqual(DeviceKind.other.symbolName, "circle")
    }
}
