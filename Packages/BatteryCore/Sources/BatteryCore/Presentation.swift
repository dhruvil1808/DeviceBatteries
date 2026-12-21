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
}

public func displayItems(_ readings: [DeviceReading]) -> [DisplayItem] {
    readings.flatMap { r -> [DisplayItem] in
        let main = DisplayItem(id: r.id, title: r.name, symbol: r.kind.symbolName, level: r.level,
                               isCharging: r.isCharging, reading: r)
        guard r.kind == .airpods, let c = r.subLevels.first(where: { $0.label == "Case" }) else { return [main] }
        let buds = r.subLevels.filter { $0.label != "Case" }.map(\.level).min() ?? r.level
        return [
            DisplayItem(id: r.id, title: r.name, symbol: r.kind.symbolName, level: buds, isCharging: r.isCharging, reading: r),
            DisplayItem(id: r.id + "#case", title: "Case", symbol: "airpodspro.chargingcase.wireless.fill",
                        level: c.level, isCharging: c.isCharging, reading: r),
        ]
    }
}
