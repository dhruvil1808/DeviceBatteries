import Foundation

/// Which window the switcher will go to.
public struct SwitcherSelection: Equatable, Sendable {
    public private(set) var index: Int
    public let count: Int

    /// Starts at the window used before this one, or with Shift at the last.
    public init(count: Int, backward: Bool) {
        self.count = count
        index = count < 2 ? 0 : backward ? count - 1 : 1
    }

    public mutating func move(by steps: Int) {
        guard count > 0 else { return }
        index = ((index + steps) % count + count) % count
    }

    /// Up or down in the grid. Stays where it is when there's nothing there, except that the last row can be shorter.
    public mutating func moveRow(by rows: Int, columns: Int) {
        guard columns > 0, count > 0 else { return }
        let row = index / columns + rows
        guard row >= 0, row <= (count - 1) / columns else { return }
        index = min(row * columns + index % columns, count - 1)
    }

    public mutating func select(_ new: Int) { if (0..<count).contains(new) { index = new } }
}

/// Columns for the switcher's grid: as few rows as fit, about evenly filled.
public func switcherColumns(count: Int, tile: Double, width: Double) -> Int {
    let most = max(Int(width / tile), 1)
    guard count > most else { return max(count, 1) }
    let rows = (count + most - 1) / most
    return min((count + rows - 1) / rows, most)
}

/// Most recently used first: those on screen from front to back, then the rest in the order they came.
public func switcherOrder<ID: Hashable>(_ windows: [ID], frontToBack: [ID]) -> [ID] {
    let place = Dictionary(frontToBack.enumerated().map { ($1, $0) }, uniquingKeysWith: min)
    return windows.enumerated().sorted {
        (place[$0.element] ?? .max, $0.offset) < (place[$1.element] ?? .max, $1.offset)
    }.map(\.element)
}
