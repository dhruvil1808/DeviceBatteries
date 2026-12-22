/// Something Home can show, in the standard order.
public enum HomePart: String, CaseIterable, Sendable {
    case batteries, sound, displays, microphone, awake, timer, cleaning, speakers, input, shelf

    /// One of the small parts, which go two to a column.
    public var isSmall: Bool { isButton || [.speakers, .input].contains(self) }
    /// A square button with only a symbol; two of them share a column, and a row of columns makes a block.
    public var isButton: Bool { [.microphone, .awake, .timer, .cleaning].contains(self) }
    /// Added after other parts existed: in layouts saved before, it goes after this one instead of at the end.
    var comesAfter: HomePart? { self == .timer ? .awake : self == .cleaning ? .timer : nil }
    /// Takes a whole row.
    public var isFullWidth: Bool { self == .batteries || self == .shelf }
    /// Not on Home until the user adds it.
    var isExtra: Bool { [.speakers, .input, .shelf].contains(self) }
    /// How much of a row it needs, in percent.
    public var share: Double { isFullWidth ? 100 : isButton ? 10 : isSmall ? 23 : self == .sound ? 42 : 35 }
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
            if let before = part.comesAfter, let index = order.firstIndex(of: before) { order.insert(part, at: index + 1) }
            else { order.append(part) }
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
            if part.isSmall, let last = columns.last, last.count == 1, last[0].isSmall, last[0].isButton == part.isButton {
                columns[columns.count - 1].append(part)
            }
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

/// How Home shows the song.
public enum HomeSong: Equatable, Sendable {
    case none
    /// In its own row.
    case alone
    /// In its player's volume row.
    case withVolume
}

/// The song and the apps for Home's sound part. `apps` are bundle ids in volume order, `player` the song's player when
/// the song is shown, `count` how many app rows the user wants, nil for Automatic. A song in its player's row counts as
/// that app's row.
public func homeSoundRows(apps: [String], player: String?, count: Int?) -> (song: HomeSong, apps: [String]) {
    guard let player else { return (.none, Array(apps.prefix(count ?? 2))) }
    if count == 0 { return (.alone, []) }
    guard apps.contains(player) else { return (.alone, Array(apps.prefix(count ?? 1))) }
    return (.withVolume, Array(apps.filter { $0 != player }.prefix((count ?? 1) - 1)))
}
