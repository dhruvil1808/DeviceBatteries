import Foundation

/// How many batteries each widget size shows, from the top of the user's order.
public enum WidgetCapacity {
    public static let small = 4
    public static let medium = 4
    public static let large = 6
}

/// The user's order: a list of `DisplayItem` ids, first = most important.
public enum DisplayOrder {
    /// Items in saved order; devices not in it yet follow in their default order.
    public static func apply(_ saved: [String], to items: [DisplayItem]) -> [DisplayItem] {
        let rank = Dictionary(saved.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        return items.enumerated().sorted {
            (rank[$0.element.id] ?? .max, $0.offset) < (rank[$1.element.id] ?? .max, $1.offset)
        }.map(\.element)
    }

    /// Where a card in a grid lands after being dragged `x` columns to the right and `y` rows down (negative: left and up).
    public static func dropIndex(from index: Int, x: Double, y: Double, columns: Int, count: Int) -> Int {
        guard columns > 0, count > 0 else { return 0 }
        let column = min(max(0, index % columns + Int(x.rounded())), columns - 1)
        let row = min(max(0, index / columns + Int(y.rounded())), (count - 1) / columns)
        return min(row * columns + column, count - 1)
    }

    /// New saved order after moving `id` to `index` among the visible items.
    /// Saved devices that aren't visible right now keep their place.
    public static func moving(_ id: String, to index: Int, visible: [String], saved: [String]) -> [String] {
        guard let from = visible.firstIndex(of: id) else { return saved }
        var moved = visible
        moved.remove(at: from)
        moved.insert(id, at: min(max(0, index), moved.count))
        let shown = Set(visible)
        var next = moved.makeIterator()
        var out = saved.compactMap { shown.contains($0) ? next.next() : $0 }
        while let rest = next.next() { out.append(rest) }
        return out
    }
}

/// Stores the order next to the readings, in the App Group shared with the widget.
public struct DisplayOrderStore: Sendable {
    public let url: URL
    public init(url: URL) { self.url = url }

    public static func shared(groupID: String) -> DisplayOrderStore? {
        ReadingsStore.sharedURL(groupID: groupID)
            .map { DisplayOrderStore(url: $0.deletingLastPathComponent().appendingPathComponent("order.json")) }
    }

    public func load() -> [String] {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
    }

    public func save(_ order: [String]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(order).write(to: url, options: .atomic)
    }
}
