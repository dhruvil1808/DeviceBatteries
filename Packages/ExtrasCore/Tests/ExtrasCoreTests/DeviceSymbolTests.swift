import XCTest
@testable import ExtrasCore

final class DeviceSymbolTests: XCTestCase {
    func testSymbols() {
        func symbol(_ name: String, _ c: DeviceConnection = .other, mic: Bool = false) -> String {
            deviceSymbol(name: name, connection: c, isMicrophone: mic)
        }
        XCTAssertEqual(symbol("Someone’s AirPods Pro", .bluetooth), "airpodspro")
        XCTAssertEqual(symbol("AirPods", .bluetooth, mic: true), "airpods")
        XCTAssertEqual(symbol("MacBook Air Speakers", .builtIn), "laptopcomputer")
        XCTAssertEqual(symbol("Mac mini Speakers", .builtIn), "desktopcomputer")
        XCTAssertEqual(symbol("iPhone Microphone", mic: true), "iphone")
        XCTAssertEqual(symbol("WH-1000XM5", .bluetooth), "headphones")
        XCTAssertEqual(symbol("DELL U2720Q", .display), "display")
        XCTAssertEqual(symbol("USB Audio"), "hifispeaker.fill")
        XCTAssertEqual(symbol("USB Audio", mic: true), "mic.fill")
    }
}
