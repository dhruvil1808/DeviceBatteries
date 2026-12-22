import XCTest
@testable import ExtrasCore

final class ShortcutTests: XCTestCase {
    private let all = Set(Shortcut.allCases)
    private func act(_ k: Key, _ m: Modifiers, _ e: Set<Shortcut>? = nil, cut: Bool = false) -> KeyAction? {
        keyAction(k, m, enabled: e ?? all, hasCutFiles: cut)
    }

    func testFileKeys() {
        XCTAssertEqual(act(.x, .command), .cutFiles)
        XCTAssertNil(act(.v, .command))                       // a normal paste stays a copy
        XCTAssertEqual(act(.v, .command, cut: true), .moveFiles)
        XCTAssertEqual(act(.enter, []), .openFiles)
        XCTAssertEqual(act(.f2, []), .renameFile)
        XCTAssertEqual(act(.delete, []), .trashFiles)
        XCTAssertNil(act(.delete, .command))
        XCTAssertNil(act(.x, [.command, .shift]))
    }

    func testCommandKeys() {
        XCTAssertEqual(act(.left, .command), .snap(.left))
        XCTAssertEqual(act(.down, .command), .snap(.down))
        XCTAssertNil(act(.left, [.command, .shift]))          // selecting to the start of the line stays
        XCTAssertNil(act(.left, .windows))
        XCTAssertEqual(act(.e, .command), .openFinder)
        XCTAssertEqual(act(.d, .command), .showDesktop)
        XCTAssertEqual(act(.l, .command), .lockScreen)
        XCTAssertEqual(act(.s, [.command, .shift]), .takeScreenshot)
        XCTAssertNil(act(.s, .command))                       // Save stays
        XCTAssertEqual(act(.escape, .command), .openActivityMonitor)
        XCTAssertNil(act(.escape, [.command, .option]))       // Force Quit stays
    }

    func testPasteAndMinimizeStayWithMacOS() {
        XCTAssertNil(act(.v, .command))
        XCTAssertEqual(act(.v, .windows), .openClipboard)
        XCTAssertNil(act(.m, .command))
        XCTAssertEqual(act(.m, .windows), .muteMicrophone)
    }

    func testEachCanBeTurnedOff() {
        XCTAssertNil(act(.x, .command, all.subtracting([.cut])))
        XCTAssertNil(act(.v, .command, all.subtracting([.cut]), cut: true))
        XCTAssertNil(act(.l, .command, all.subtracting([.lock])))
        XCTAssertNil(act(.left, .command, all.subtracting([.snap])))
        XCTAssertEqual(act(.e, .command, [.finder]), .openFinder)
    }

    func testCutLastsUntilSomethingElseIsCopied() {
        var s = CutState()
        XCTAssertFalse(s.isReady(changeCount: 5, hasFiles: true))
        s.cut(changeCount: 5)
        XCTAssertFalse(s.isReady(changeCount: 5, hasFiles: true))   // old files on the clipboard don't count
        XCTAssertTrue(s.isReady(changeCount: 6, hasFiles: true))
        XCTAssertTrue(s.isReady(changeCount: 6, hasFiles: true))
        XCTAssertFalse(s.isReady(changeCount: 7, hasFiles: true))
    }

    func testCutWithoutFilesAndClear() {
        var s = CutState()
        s.cut(changeCount: 1)
        XCTAssertFalse(s.isReady(changeCount: 2, hasFiles: false))
        s.cut(changeCount: 2)
        XCTAssertTrue(s.isReady(changeCount: 3, hasFiles: true))
        s.clear()
        XCTAssertFalse(s.isReady(changeCount: 3, hasFiles: true))
    }
}

final class SnappingTests: XCTestCase {
    private let area = CGRect(x: 100, y: 25, width: 1441, height: 875)

    func testQuartersFillTheScreen() {
        let quarters = [SnapPosition.topLeft, .topRight, .bottomLeft, .bottomRight].map { $0.frame(in: area) }
        XCTAssertEqual(quarters.reduce(CGRect.null) { $0.union($1) }, area)
        XCTAssertEqual(quarters.reduce(0) { $0 + $1.width * $1.height }, area.width * area.height)
    }

    func testRecognizesPositions() {
        for p in SnapPosition.allCases { XCTAssertEqual(SnapPosition.current(p.frame(in: area), in: area), p) }
        XCTAssertEqual(SnapPosition.current(SnapPosition.left.frame(in: area).insetBy(dx: 0, dy: 5), in: area), .left)
        XCTAssertNil(SnapPosition.current(CGRect(x: 300, y: 200, width: 500, height: 400), in: area))
    }

    func testLikeWindows() {
        XCTAssertEqual(snap(from: nil, .left), .move(.left))
        XCTAssertEqual(snap(from: .left, .up), .move(.topLeft))
        XCTAssertEqual(snap(from: .topLeft, .right), .move(.topRight))
        XCTAssertEqual(snap(from: .topRight, .down), .move(.right))
        XCTAssertEqual(snap(from: nil, .up), .move(.full))
        XCTAssertEqual(snap(from: .full, .down), .restore)
        XCTAssertEqual(snap(from: nil, .down), .minimize)
    }
}

final class DeviceOrderTests: XCTestCase {
    private let order = DeviceOrder(["usb", "mac", "pods"].map { KnownDevice(id: $0, name: $0) })
    private func use(_ connected: Set<String>, added: Set<String> = [], was: String?, now: String?) -> String? {
        deviceToUse(order: order, connected: connected, added: added, previous: was, current: now)
    }

    func testAirPodsDontTakeTheMicrophone() {
        XCTAssertEqual(use(["mac", "pods"], added: ["pods"], was: "mac", now: "pods"), "mac")
        XCTAssertNil(use(["mac", "pods"], added: ["pods"], was: "mac", now: "mac"))
    }

    func testBetterDeviceIsUsedWhenConnected() {
        XCTAssertEqual(use(["mac", "usb"], added: ["usb"], was: "mac", now: "mac"), "usb")
    }

    func testFallsBackWhenTheDeviceIsGone() {
        XCTAssertEqual(use(["mac", "pods"], was: "usb", now: "pods"), "mac")
        XCTAssertNil(use([], was: "usb", now: nil))
    }

    func testChoiceMadeByHandStays() {
        XCTAssertNil(use(["mac", "pods"], was: "pods", now: "pods"))   // something unrelated was disconnected
    }

    func testSpeakersForApp() {
        func use(_ volume: Double, _ chosen: String?, _ connected: Set<String> = ["mac", "pods"]) -> String? {
            speakersForApp(volume: volume, chosen: chosen, connected: connected, current: "mac")
        }
        XCTAssertNil(use(1, nil))
        XCTAssertNil(use(1, "mac"))
        XCTAssertEqual(use(0.5, nil), "mac")
        XCTAssertEqual(use(1, "pods"), "pods")
        XCTAssertNil(use(1, "pods", ["mac"]))                  // disconnected: back to the Mac's speakers
        XCTAssertEqual(use(0.5, "pods", ["mac"]), "mac")
    }

    func testAddingAndMoving() {
        var o = DeviceOrder([.init(id: "a", name: "A")])
        o.add([.init(id: "a", name: "A2"), .init(id: "b", name: "B")], newOnTop: true)
        XCTAssertEqual(o.devices.map(\.name), ["B", "A2"])
        o.add([.init(id: "c", name: "C")], newOnTop: false)
        o.move("c", to: 0)
        o.move("c", to: 9)
        XCTAssertEqual(o.devices.map(\.id), ["c", "b", "a"])
        XCTAssertEqual(dropIndex(from: 1, distance: -500, rowHeight: 40, count: 3), 0)
    }
}
