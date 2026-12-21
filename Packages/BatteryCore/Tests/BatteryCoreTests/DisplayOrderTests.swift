import XCTest
@testable import BatteryCore

final class DisplayOrderTests: XCTestCase {
    func items(_ ids: [String]) -> [DisplayItem] {
        displayItems(ids.map { DeviceReading(id: $0, name: $0, kind: .other, level: 50, isCharging: nil,
                                             isConnected: true, updatedAt: .distantPast, source: "t") })
    }

    func testNoSavedOrderKeepsDefault() {
        XCTAssertEqual(DisplayOrder.apply([], to: items(["a", "b"])).map(\.id), ["a", "b"])
    }

    func testSavedOrderFirstThenNewDevices() {
        XCTAssertEqual(DisplayOrder.apply(["c", "gone", "a"], to: items(["a", "b", "c", "d"])).map(\.id), ["c", "a", "b", "d"])
    }

    func testMove() {
        XCTAssertEqual(DisplayOrder.moving("c", to: 0, visible: ["a", "b", "c"], saved: []), ["c", "a", "b"])
        XCTAssertEqual(DisplayOrder.moving("a", to: 1, visible: ["a", "b", "c"], saved: []), ["b", "a", "c"])
        XCTAssertEqual(DisplayOrder.moving("a", to: 9, visible: ["a", "b", "c"], saved: []), ["b", "c", "a"])
        XCTAssertEqual(DisplayOrder.moving("zz", to: 0, visible: ["a", "b"], saved: ["b"]), ["b"])
    }

    // A device that is temporarily missing keeps its place.
    func testMoveKeepsMissingDevicesInPlace() {
        XCTAssertEqual(DisplayOrder.moving("c", to: 0, visible: ["a", "b", "c"], saved: ["gone", "a", "b"]), ["gone", "c", "a", "b"])
    }

    // A dragged card lands on the slot its middle is over, and never outside the grid.
    func testDropIndex() {
        // 0 1 2 3
        // 4 5 6
        func drop(_ from: Int, _ x: Double, _ y: Double) -> Int { DisplayOrder.dropIndex(from: from, x: x, y: y, columns: 4, count: 7) }
        XCTAssertEqual(drop(1, 0, 0), 1)
        XCTAssertEqual(drop(1, 0.45, 0.45), 1)
        XCTAssertEqual(drop(1, 0.55, 0), 2)
        XCTAssertEqual(drop(1, 0, 0.55), 5)
        XCTAssertEqual(drop(6, -2, -1), 0)
        XCTAssertEqual(drop(1, -9, 0), 0)     // not onto the row before
        XCTAssertEqual(drop(4, -9, 0), 4)
        XCTAssertEqual(drop(1, 9, 0), 3)
        XCTAssertEqual(drop(3, 0, 1), 6)      // the empty place: the last card
        XCTAssertEqual(drop(2, 9, 9), 6)
        XCTAssertEqual(DisplayOrder.dropIndex(from: 0, x: 1, y: 1, columns: 0, count: 0), 0)
    }

    func testStoreRoundTripAndMissingFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = DisplayOrderStore(url: dir.appendingPathComponent("order.json"))
        XCTAssertEqual(store.load(), [])
        try store.save(["b", "a"])
        XCTAssertEqual(store.load(), ["b", "a"])
    }
}
