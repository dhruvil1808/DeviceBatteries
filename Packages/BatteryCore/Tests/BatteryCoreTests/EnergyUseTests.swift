import XCTest
@testable import BatteryCore

final class EnergyUseTests: XCTestCase {
    private let top = """
    Processes: 600 total
    PID    POWER
    10     99.0
    11     99.0

    Processes: 600 total
    PID    POWER
    10     15.5
    11     9.0
    12*    30.0
    13     4.0
    junk
    """

    // The first sample has no interval to measure over.
    func testReadsLastSample() {
        XCTAssertEqual(EnergyUse.parse(top: top), [10: 15.5, 11: 9, 12: 30, 13: 4])
        XCTAssertEqual(EnergyUse.parse(top: ""), [:])
    }

    func testAddsUpHelpersAndKeepsHeavyApps() {
        let paths: [Int32: String] = [
            10: "/Applications/Chrome.app/Contents/MacOS/Chrome",
            11: "/Applications/Chrome.app/Contents/Frameworks/Helper.app/Contents/MacOS/Helper",
            12: "/usr/libexec/daemon",
            13: "/Applications/Notes.app/Contents/MacOS/Notes",
        ]
        XCTAssertEqual(EnergyUse.heavyApps(EnergyUse.parse(top: top), path: { paths[$0] }), ["/Applications/Chrome.app"])
    }

    func testHeaviestFirst() {
        let paths: [Int32: String] = [1: "/A.app/Contents/MacOS/A", 2: "/B.app/Contents/MacOS/B"]
        XCTAssertEqual(EnergyUse.heavyApps([1: 25, 2: 60], path: { paths[$0] }), ["/B.app", "/A.app"])
    }
}
