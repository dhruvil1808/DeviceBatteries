import Foundation

/// Battery colour rule: green, yellow in Low Power Mode, red at 20 % and below (red wins).
public enum LevelBand: Sendable {
    case good, lowPower, low
    public init(level: Int, isLowPower: Bool = false) {
        self = level <= 20 ? .low : isLowPower ? .lowPower : .good
    }
}

public extension DeviceKind {
    var symbolName: String {
        switch self {
        case .mac: "laptopcomputer"
        case .iphone: "iphone"
        case .ipad: "ipad"
        case .pencil: "applepencil"
        case .watch: "applewatch"
        case .airpods: "airpodspro"
        case .headphones: "headphones"
        case .keyboard: "keyboard"
        case .mouse: "computermouse"
        case .other: "circle"
        }
    }
}

/// Ages stay out of the way while readings are fresh, like Apple's widget; shown once > 15 min old.
public func showsAge(_ r: DeviceReading, now: Date) -> Bool {
    r.updatedAt == .distantPast || now.timeIntervalSince(r.updatedAt) > 900
}

/// One ring/row on screen. AirPods become two: the buds and the case.
public struct DisplayItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let symbol: String
    public let level: Int
    public let isCharging: Bool?
    /// The reading this item came from (for age / staleness / connection).
    public let reading: DeviceReading
    /// Left and right earbud, when both are known; `level` is the lower one.
    public var earbuds: (left: Int, right: Int)? {
        guard !id.hasSuffix(Self.caseSuffix),
              let left = reading.subLevels.first(where: { $0.label == "L" })?.level,
              let right = reading.subLevels.first(where: { $0.label == "R" })?.level else { return nil }
        return (left, right)
    }
    public var earbudText: String? { earbuds.map { "L \($0.left)% · R \($0.right)%" } }

    static let caseSuffix = "#case"
}

public func displayItems(_ readings: [DeviceReading]) -> [DisplayItem] {
    readings.flatMap { r -> [DisplayItem] in
        // Earbuds show the lower side: that's the one that runs out first.
        let buds = r.subLevels.filter { $0.label != "Case" }.map(\.level).min() ?? r.level
        let main = DisplayItem(id: r.id, title: r.name, symbol: r.kind.symbolName, level: buds,
                               isCharging: r.isCharging, reading: r)
        guard r.kind == .airpods, let c = r.subLevels.first(where: { $0.label == "Case" }) else { return [main] }
        return [
            main,
            DisplayItem(id: r.id + DisplayItem.caseSuffix, title: "Case", symbol: "airpodspro.chargingcase.wireless.fill",
                        level: c.level, isCharging: c.isCharging, reading: r),
        ]
    }
}

/// Names without their owner ("Alex’s iPhone" → "iPhone"), for small spaces. Those that would then look the same stay whole.
public func shortNames(_ names: [String]) -> [String] {
    let short = names.map { name -> String in
        guard let owner = name.firstRange(of: /^.+?['’]s\s+/), owner.upperBound < name.endIndex else { return name }
        return String(name[owner.upperBound...])
    }
    return zip(names, short).map { name, candidate in
        short.filter { $0.caseInsensitiveCompare(candidate) == .orderedSame }.count > 1 ? name : candidate
    }
}
