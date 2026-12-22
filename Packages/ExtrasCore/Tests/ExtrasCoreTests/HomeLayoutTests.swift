import XCTest
@testable import ExtrasCore

final class HomeLayoutTests: XCTestCase {
    private let all = HomePart.allCases

    func testStandardLayout() {
        XCTAssertEqual(HomeLayout().rows(of: all), [[[.batteries]], [[.sound], [.displays], [.microphone, .awake], [.timer, .cleaning]]])
        XCTAssertEqual(HomeLayout().hidden, [.speakers, .input, .shelf])
    }

    func testSavingKeepsOrderAndHidden() {
        var layout = HomeLayout()
        layout.move(.awake, to: 0, among: all)
        layout.hidden = [.sound]
        XCTAssertEqual(layout.rawValue, "awake,batteries,-sound,displays,microphone,timer,cleaning,speakers,input,shelf")
        XCTAssertEqual(HomeLayout(rawValue: layout.rawValue), layout)
        XCTAssertEqual(HomeLayout(rawValue: HomeLayout().rawValue), HomeLayout())
    }

    // Saved by another version, or damaged.
    func testUnknownMissingAndRepeatedParts() {
        let layout = HomeLayout(rawValue: "displays,weather,-sound,displays")
        XCTAssertEqual(layout.order, [.displays, .sound, .batteries, .microphone, .awake, .timer, .cleaning, .speakers, .input, .shelf])
        XCTAssertEqual(layout.hidden, [.sound, .speakers, .input, .shelf])
    }

    // Saved before the timer and cleaning existed: they join the other buttons, not the end.
    func testNewButtonsJoinTheOthers() {
        let layout = HomeLayout(rawValue: "sound,-displays,microphone,awake,speakers,shelf,batteries,input")
        XCTAssertEqual(layout.order, [.sound, .displays, .microphone, .awake, .timer, .cleaning, .speakers, .shelf, .batteries, .input])
        XCTAssertEqual(layout.hidden, [.displays])
        XCTAssertEqual(HomeLayout(rawValue: "-awake,sound").hidden, [.awake, .speakers, .input, .shelf])
    }

    // Parts of a feature that's turned off aren't in the list, but come back where they were.
    func testMovingSkipsUnavailableParts() {
        var layout = HomeLayout()
        layout.move(.awake, to: 0, among: [.batteries, .displays, .awake])
        XCTAssertEqual(layout.order.prefix(5), [.awake, .sound, .batteries, .microphone, .displays])
        let before = layout
        layout.move(.awake, to: 99, among: all)
        layout.move(.sound, to: 0, among: [.awake])
        XCTAssertEqual(layout, before)
    }

    func testRows() {
        func rows(_ text: String) -> [[[HomePart]]] {
            var layout = HomeLayout(rawValue: text)
            layout.hidden.formUnion(all.filter { !text.contains($0.rawValue) })
            return layout.rows(of: all)
        }
        XCTAssertEqual(rows("sound,batteries,microphone,displays"), [[[.sound]], [[.batteries]], [[.microphone], [.displays]]])
        XCTAssertEqual(rows("sound,microphone,displays,awake"), [[[.sound], [.microphone], [.displays], [.awake]]])
        // Buttons pair with buttons, and the wider small parts with each other.
        XCTAssertEqual(rows("speakers,microphone,input"), [[[.speakers], [.microphone], [.input]]])
        XCTAssertEqual(rows("microphone,awake,speakers,input"), [[[.microphone, .awake], [.speakers, .input]]])
        XCTAssertEqual(rows("sound,displays,microphone,awake,speakers,shelf"),
                       [[[.sound], [.displays], [.microphone, .awake]], [[.speakers]], [[.shelf]]])
        XCTAssertEqual(rows(""), [])
    }

    func testChoice() {
        XCTAssertEqual(homeChoice(["a", "b", "c"], chosen: [], standard: ["a", "b"]), ["a", "b"])
        XCTAssertEqual(homeChoice(["a", "b", "c"], chosen: ["c", "a", "gone"], standard: ["b"]), ["a", "c"])
        XCTAssertEqual(homeChoice(["a", "b"], chosen: ["gone"], standard: ["a"]), ["a"])   // away from the chosen monitor
    }

    func testSongMergesWithItsPlayer() {
        let rows = homeSoundRows(apps: ["safari", "spotify"], player: "spotify", count: nil)
        XCTAssertEqual(rows.song, .withVolume)
        XCTAssertEqual(rows.apps, [])
        let three = homeSoundRows(apps: ["safari", "spotify", "zoom"], player: "spotify", count: 3)
        XCTAssertEqual(three.song, .withVolume)
        XCTAssertEqual(three.apps, ["safari", "zoom"])
    }

    func testNoSong() {
        let rows = homeSoundRows(apps: ["a", "b", "c"], player: nil, count: nil)
        XCTAssertEqual(rows.song, .none)
        XCTAssertEqual(rows.apps, ["a", "b"])
    }

    func testPlayerNotPlayingSound() {
        let rows = homeSoundRows(apps: ["safari", "zoom"], player: "spotify", count: nil)
        XCTAssertEqual(rows.song, .alone)
        XCTAssertEqual(rows.apps, ["safari"])
    }

    func testNoneKeepsSongAlone() {
        let rows = homeSoundRows(apps: ["spotify"], player: "spotify", count: 0)
        XCTAssertEqual(rows.song, .alone)
        XCTAssertEqual(rows.apps, [])
    }
}
