import XCTest
@testable import ExtrasCore

final class AppVolumeTests: XCTestCase {
    func testSliderGivesMostRoomBelowTheAppsOwnVolume() {
        XCTAssertEqual(sliderPosition(forVolume: 0), 0)
        XCTAssertEqual(sliderPosition(forVolume: 0.5), 0.4, accuracy: 0.0001)
        XCTAssertEqual(sliderPosition(forVolume: 1), 0.8, accuracy: 0.0001)
        XCTAssertEqual(sliderPosition(forVolume: 2), 1, accuracy: 0.0001)
        XCTAssertEqual(sliderPosition(forVolume: 3), 1, accuracy: 0.0001)
    }

    func testSliderPositionsBackToVolumes() {
        XCTAssertEqual(appVolume(forSliderPosition: 0.4), 0.5, accuracy: 0.0001)
        XCTAssertEqual(appVolume(forSliderPosition: 0.9), 1.5, accuracy: 0.0001)
        XCTAssertEqual(appVolume(forSliderPosition: 1.2), 2, accuracy: 0.0001)
        XCTAssertEqual(appVolume(forSliderPosition: -1), 0)
    }

    func testFullVolumeIsEasyToHit() {
        XCTAssertEqual(appVolume(forSliderPosition: 0.79), 1)
        XCTAssertEqual(appVolume(forSliderPosition: 0.81), 1)
        XCTAssertNotEqual(appVolume(forSliderPosition: 0.76), 1)
    }

    func testLimiterLeavesQuietSoundAlone() {
        XCTAssertEqual(softLimit(0.5), 0.5)
        XCTAssertEqual(softLimit(-0.8), -0.8)
    }

    func testLimiterNeverClips() {
        for x in stride(from: Float(0.81), through: 8, by: 0.37) {
            XCTAssertLessThanOrEqual(softLimit(x), 1)   // only above 1 is clipping
            XCTAssertGreaterThan(softLimit(x), 0.8)
            XCTAssertEqual(softLimit(-x), -softLimit(x))
            XCTAssertLessThanOrEqual(softLimit(x), softLimit(x + 0.1))
        }
    }

    func testBoostedAppsPlayThroughThisApp() {
        XCTAssertEqual(speakersForApp(volume: 1.5, chosen: nil, connected: ["mac"], current: "mac"), "mac")
        XCTAssertNil(speakersForApp(volume: 1, chosen: nil, connected: ["mac"], current: "mac"))
    }
}
