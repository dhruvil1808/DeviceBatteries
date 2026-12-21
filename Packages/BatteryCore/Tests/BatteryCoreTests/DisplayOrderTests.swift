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

    // A dragged row lands on the slot its middle is over, and never outside the list.
    func testDropIndex() {
        func drop(_ from: Int, _ distance: Double) -> Int {
            DisplayOrder.dropIndex(from: from, distance: distance, rowHeight: 40, count: 5)
        }
        XCTAssertEqual(drop(2, 0), 2)
        XCTAssertEqual(drop(2, 19), 2)
        XCTAssertEqual(drop(2, 21), 3)
        XCTAssertEqual(drop(2, -85), 0)
        XCTAssertEqual(drop(2, -900), 0)
        XCTAssertEqual(drop(2, 900), 4)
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
