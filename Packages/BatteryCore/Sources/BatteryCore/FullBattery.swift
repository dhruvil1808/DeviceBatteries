import Foundation

/// Decides which batteries just finished charging. Only counts ones that were seen charging on the way up,
/// so a device that is already full isn't announced.
public struct FullBatteryReminder {
    /// Batteries on their way to full; save these so a restart in between doesn't miss one.
    public private(set) var charging: Set<String>

    public init(charging: Set<String> = []) { self.charging = charging }

    public mutating func due(_ items: [DisplayItem], now: Date) -> [DisplayItem] {
        // Old readings say nothing about the battery now.
        items.filter { !showsAge($0.reading, now: now) }.filter { item in
            // Some devices, such as a Mac, no longer report charging once they're full.
            if item.level >= 100 { return charging.remove(item.id) != nil }
            if item.isCharging != true { charging.remove(item.id) }
            else if !item.chargesWhenPutAway || item.level <= 80 { charging.insert(item.id) }
            return false
        }
    }
}

private extension DisplayItem {
    /// Earbuds and Pencils top up many times a day, which isn't worth a reminder.
    var chargesWhenPutAway: Bool {
        reading.kind == .pencil || (reading.kind == .airpods && !id.hasSuffix(Self.caseSuffix))
    }
}
