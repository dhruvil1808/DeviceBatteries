import Foundation

/// What macOS's own battery menu says about this Mac's power, in the same words.
public struct MacPowerStatus: Equatable, Sendable {
    public var isPluggedIn: Bool
    public var isCharging: Bool
    public var level: Int
    /// nil or not positive while macOS is still working it out.
    public var minutesToFull: Int?

    public init(isPluggedIn: Bool, isCharging: Bool, level: Int, minutesToFull: Int?) {
        self.isPluggedIn = isPluggedIn; self.isCharging = isCharging; self.level = level; self.minutesToFull = minutesToFull
    }

    public var lines: [String] {
        guard isPluggedIn else { return ["Power Source: Battery"] }
        return ["Power Source: Power Adapter"] + (chargeLine.map { [$0] } ?? [])
    }

    private var chargeLine: String? {
        guard isCharging else { return level >= 100 ? "Fully Charged" : "Battery Is Not Charging" }
        guard let minutes = minutesToFull, minutes > 0 else { return nil }
        if minutes > 600 { return "More than 10 hours until fully charged" }
        let parts = [(minutes / 60, "hr"), (minutes % 60, "min")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }
        return parts.joined(separator: " ") + " until fully charged"
    }
}

/// When the panel shows this Mac's energy mode; the same choices as macOS's battery options.
public enum EnergyModeDisplay: String, CaseIterable, Sendable {
    case always, whenActive

    public func isShown(isLowPower: Bool) -> Bool { self == .always || isLowPower }
}
