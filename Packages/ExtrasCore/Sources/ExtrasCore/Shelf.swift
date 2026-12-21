import Foundation

/// Files put aside for later, newest first. They stay where they are; the shelf only remembers them, and follows them
/// when they're moved or renamed.
public struct Shelf: Codable, Equatable, Sendable {
    public struct File: Codable, Equatable, Identifiable, Sendable {
        public let id: UUID
        fileprivate(set) public var url: URL
        fileprivate var bookmark: Data
    }

    public private(set) var files: [File] = []

    public init() {}

    /// Returns whether anything was new.
    @discardableResult
    public mutating func add(_ urls: [URL]) -> Bool {
        var known = Set(files.map(\.url.standardizedFileURL.path)), new: [File] = []
        for url in urls where url.isFileURL && known.insert(url.standardizedFileURL.path).inserted {
            guard let bookmark = try? url.bookmarkData() else { continue }
            new.append(File(id: UUID(), url: url, bookmark: bookmark))
        }
        files.insert(contentsOf: new, at: 0)
        return !new.isEmpty
    }

    public mutating func remove(_ ids: Set<UUID>) { files.removeAll { ids.contains($0.id) } }

    /// Finds moved files again, and forgets those that were deleted.
    public mutating func refresh() {
        files = files.compactMap { file in
            var file = file
            if FileManager.default.fileExists(atPath: file.url.path) { return file }
            var isStale = false
            guard let url = try? URL(resolvingBookmarkData: file.bookmark, options: [.withoutUI, .withoutMounting], bookmarkDataIsStale: &isStale),
                  FileManager.default.fileExists(atPath: url.path), !url.pathComponents.contains(".Trash") else { return nil }
            file.url = url
            if isStale, let bookmark = try? url.bookmarkData() { file.bookmark = bookmark }
            return file
        }
    }
}
