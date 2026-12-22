import Foundation

/// The Mac battery's health, as System Settings shows it. Read from `system_profiler SPPowerDataType -json`.
public struct BatteryHealth: Equatable, Sendable {
    /// Percent of the charge it held when new.
    public let maximumCapacity: Int
    public let cycleCount: Int
    /// macOS says "Service Recommended".
    public let needsService: Bool

    public init(maximumCapacity: Int, cycleCount: Int, needsService: Bool) {
        self.maximumCapacity = maximumCapacity; self.cycleCount = cycleCount; self.needsService = needsService
    }

    public var text: String {
        needsService ? "Service recommended · \(maximumCapacity)%"
            : "\(maximumCapacity)% health · \(cycleCount) cycle\(cycleCount == 1 ? "" : "s")"
    }

    /// nil on Macs without a battery, or when something's missing.
    public static func parse(_ data: Data) -> BatteryHealth? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = root["SPPowerDataType"] as? [[String: Any]],
              let info = sections.lazy.compactMap({ $0["sppower_battery_health_info"] as? [String: Any] }).first,
              let cycles = info["sppower_battery_cycle_count"] as? Int,
              let capacity = (info["sppower_battery_health_maximum_capacity"] as? String)
                .flatMap({ Int($0.trimmingCharacters(in: CharacterSet.decimalDigits.inverted)) }) else { return nil }
        let condition = (info["sppower_battery_health"] as? String ?? "").lowercased()
        return BatteryHealth(maximumCapacity: capacity, cycleCount: cycles, needsService: condition.contains("service"))
    }
}
