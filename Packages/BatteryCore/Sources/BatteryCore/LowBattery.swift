import Foundation

/// The level at which to remind about a low battery. Raw value: percent, 0 = never.
public enum LowBatteryLimit: Int, CaseIterable, Sendable {
    case at10 = 10, at20 = 20, at30 = 30, off = 0

    public init(saved: Int?) { self = saved.flatMap(LowBatteryLimit.init(rawValue:)) ?? .at20 }
}

/// Decides which batteries need a reminder: once each time one runs low, then not until it has been charged.
public struct LowBatteryReminder {
    /// Batteries already reminded about; save these so a restart doesn't repeat them.
    public private(set) var reminded: Set<String>

    public init(reminded: Set<String> = []) { self.reminded = reminded }

    public mutating func due(_ items: [DisplayItem], limit: LowBatteryLimit, now: Date) -> [DisplayItem] {
        guard limit != .off else { return [] }
        // Old readings say nothing about the battery now.
        return items.filter { !showsAge($0.reading, now: now) }.filter { item in
            // The margin keeps a level that wobbles around the limit from reminding twice.
            if item.isCharging == true || item.level > limit.rawValue + 5 { reminded.remove(item.id) }
            guard item.isCharging != true, item.level <= limit.rawValue else { return false }
            return reminded.insert(item.id).inserted
        }
    }
}

public extension DisplayItem {
    /// A name that makes sense on its own: "AirPods Pro Case" instead of "Case".
    var fullName: String { title == reading.name ? title : "\(reading.name) \(title)" }

    var reminderText: String {
        let side = earbuds.map { $0.left < $0.right ? "Left earbud: " : $0.right < $0.left ? "Right earbud: " : "" } ?? ""
        return "\(side)\(level)% left. Charge it soon."
    }
}

/// Whether to point out a battery in the list: red, not charging, and read recently enough to act on.
public func needsCharging(_ item: DisplayItem, now: Date) -> Bool {
    LevelBand(level: item.level, isLowPower: false) == .low && item.isCharging != true && !isStale(item.reading, now: now)
}
