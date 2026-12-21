/// Something Home can show, in the standard order.
public enum HomePart: String, CaseIterable, Sendable {
    case batteries, sound, displays, microphone, awake, speakers, input, shelf

    /// One of the small buttons, which go two to a column.
    public var isSmall: Bool { [.microphone, .awake, .speakers, .input].contains(self) }
    /// Takes a whole row.
    public var isFullWidth: Bool { self == .batteries || self == .shelf }
    /// Not on Home until the user adds it.
    var isExtra: Bool { [.speakers, .input, .shelf].contains(self) }
    /// How much of a row it needs, in percent.
    public var share: Double { isFullWidth ? 100 : isSmall ? 23 : self == .sound ? 42 : 35 }
}

/// The user's order of Home's parts, and those turned off. Saved as text: "sound,-displays,…", where "-" means off.
public struct HomeLayout: RawRepresentable, Equatable, Sendable {
    public private(set) var order: [HomePart]
    public var hidden: Set<HomePart>

    public init() { self.init(rawValue: "") }

    /// Leaves out what it doesn't know, and adds missing parts at the end.
    public init(rawValue: String) {
        order = []
        hidden = []
        for word in rawValue.split(separator: ",") {
            guard let part = HomePart(rawValue: String(word.drop { $0 == "-" })), !order.contains(part) else { continue }
            order.append(part)
            if word.hasPrefix("-") { hidden.insert(part) }
        }
        for part in HomePart.allCases where !order.contains(part) {
            order.append(part)
            if part.isExtra { hidden.insert(part) }
        }
    }

    public var rawValue: String { order.map { (hidden.contains($0) ? "-" : "") + $0.rawValue }.joined(separator: ",") }

    /// Moves a part to `index` among the available ones; the others keep their places.
    public mutating func move(_ part: HomePart, to index: Int, among available: [HomePart]) {
        var moved = order.filter(available.contains)
        guard let from = moved.firstIndex(of: part), moved.indices.contains(index) else { return }
        moved.insert(moved.remove(at: from), at: index)
        var next = moved.makeIterator()
        order = order.map { available.contains($0) ? next.next()! : $0 }
    }

    /// What to show, in columns: two small parts next to each other share one.
    public func columns(of available: [HomePart]) -> [[HomePart]] {
        order.filter { available.contains($0) && !hidden.contains($0) }.reduce(into: []) { columns, part in
            if part.isSmall, let last = columns.last, last.count == 1, last[0].isSmall { columns[columns.count - 1].append(part) }
            else { columns.append([part]) }
        }
    }

    /// The same for the notch: as many columns side by side as there's room for.
    public func rows(of available: [HomePart]) -> [[[HomePart]]] {
        var room = 0.0
        return columns(of: available).reduce(into: []) { rows, column in
            let share = column[0].share
            if share <= room { rows[rows.count - 1].append(column); room -= share }
            else { rows.append([column]); room = 100 - share }
        }
    }
}

/// What to show of the things there are. Until the user has chosen, or when none of the chosen ones are there, the standard ones.
public func homeChoice(_ all: [String], chosen: Set<String>, standard: [String]) -> [String] {
    let found = all.filter(chosen.contains)
    return found.isEmpty ? standard : found
}
