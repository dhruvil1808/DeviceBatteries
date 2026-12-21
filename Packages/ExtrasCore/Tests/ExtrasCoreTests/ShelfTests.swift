import XCTest
@testable import ExtrasCore

final class ShelfTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "shelf-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: folder) }

    private func file(_ name: String) throws -> URL {
        let url = folder.appending(path: name)
        try Data(name.utf8).write(to: url)
        return url
    }

    private func names(_ shelf: Shelf) -> [String] { shelf.files.map(\.url.lastPathComponent) }

    func testNewestFirstAndOnlyOnce() throws {
        var shelf = Shelf()
        let a = try file("a"), b = try file("b"), c = try file("c")
        XCTAssertTrue(shelf.add([a]))
        XCTAssertTrue(shelf.add([b, c, a, b]))
        XCTAssertEqual(names(shelf), ["b", "c", "a"])
        XCTAssertFalse(shelf.add([a]))
        XCTAssertFalse(shelf.add([URL(string: "https://example.com")!, folder.appending(path: "missing")]))
        shelf.remove([shelf.files[0].id])
        XCTAssertEqual(names(shelf), ["c", "a"])
    }

    func testFollowsFilesAlsoAfterSaving() throws {
        var shelf = Shelf()
        let a = try file("a"), b = try file("b"), c = try file("c")
        shelf.add([a, b, c])
        try FileManager.default.moveItem(at: a, to: folder.appending(path: "renamed"))
        try FileManager.default.removeItem(at: b)
        shelf = try JSONDecoder().decode(Shelf.self, from: JSONEncoder().encode(shelf))
        shelf.refresh()
        XCTAssertEqual(names(shelf), ["renamed", "c"])
    }
}
