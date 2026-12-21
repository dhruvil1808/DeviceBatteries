import Foundation

/// How often to read levels and charging status (they come together). Raw value: seconds.
/// The Mac itself isn't covered: it reports changes as they happen.
public enum BatteryCheck: Int, CaseIterable, Sendable {
    case seconds15 = 15, seconds30 = 30, minute = 60, minutes5 = 300

    public static let standard = BatteryCheck.minute

    public init(saved: Int?) { self = saved.flatMap(BatteryCheck.init(rawValue:)) ?? .standard }

    public var interval: TimeInterval { TimeInterval(rawValue) }
    public var usesMoreBattery: Bool { rawValue < Self.standard.rawValue }
}

/// How often to check the Low Power Mode of iPhones, iPads and Watches. Raw value: minutes, 0 = never.
public enum LowPowerCheck: Int, CaseIterable, Sendable {
    case every3 = 3, every5 = 5, every10 = 10, every30 = 30, off = 0

    public static let standard = LowPowerCheck.every10

    public init(saved: Int?) { self = saved.flatMap(LowPowerCheck.init(rawValue:)) ?? .standard }

    public var interval: TimeInterval? { self == .off ? nil : TimeInterval(rawValue * 60) }
    public var usesMoreBattery: Bool { self != .off && rawValue < Self.standard.rawValue }
}
