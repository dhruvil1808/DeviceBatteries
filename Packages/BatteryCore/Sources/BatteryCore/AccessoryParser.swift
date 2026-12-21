import Foundation

/// Parses IOKit accessory power-source descriptions (what `pmset -g accps` shows).
/// Covers Bluetooth mice/keyboards that system_profiler lists without a battery level, and
/// charging status, which system_profiler never has.
public enum AccessoryParser {
    public static func parse(_ sources: [[String: Any]], now: Date) -> [DeviceReading] {
        let bluetooth = sources.filter {
            $0["Type"] as? String == "Accessory Source"
                && ($0["Transport Type"] as? String)?.hasPrefix("Bluetooth") == true
                && $0["Is Present"] as? Bool != false
        }
        func isCase(_ d: [String: Any]) -> Bool { d["Part Identifier"] as? String == "Case" }
        // The case is its own power source; attach it to the earbuds of the same group.
        var cases: [String: SubLevel] = [:]
        for d in bluetooth where isCase(d) {
            if let group = d["Group Identifier"] as? String, let level = level(d) {
                cases[group] = SubLevel(label: "Case", level: level, isCharging: d["Is Charging"] as? Bool)
            }
        }
        return bluetooth.filter { !isCase($0) }.compactMap { d in
            guard let name = d["Name"] as? String, !name.isEmpty, let level = level(d) else { return nil }
            let kind: DeviceKind
            switch d["Accessory Category"] as? String {
            case "Keyboard": kind = .keyboard
            case "Mouse": kind = .mouse
            case "Headset", "Headphone": kind = d["Vendor ID"] as? Int == 0x4C ? .airpods : .headphones
            default: kind = .other
            }
            var subs = (d["Combined Parts"] as? [[String: Any]] ?? []).compactMap { part -> SubLevel? in
                guard let id = part["Part Identifier"] as? String, let label = ["Left": "L", "Right": "R"][id],
                      let level = Self.level(part) else { return nil }
                return SubLevel(label: label, level: level, isCharging: part["Is Charging"] as? Bool)
            }
            if let c = (d["Group Identifier"] as? String).flatMap({ cases[$0] }) { subs.append(c) }
            return DeviceReading(id: "bt:" + name, name: name, kind: kind, level: level, subLevels: subs,
                                 isCharging: d["Is Charging"] as? Bool, isConnected: true,
                                 updatedAt: now, source: "bluetooth")
        }
    }

    private static func level(_ d: [String: Any]) -> Int? {
        guard let cap = d["Current Capacity"] as? Int, let maxCap = d["Max Capacity"] as? Int, maxCap > 0 else { return nil }
        return min(100, max(0, Int((Double(cap) / Double(maxCap) * 100).rounded())))
    }

    /// Accessories report live, so they win over system_profiler's rows, which may be cached.
    /// Parts only system_profiler knows about (say, the case) are kept.
    public static func merge(profiler: [DeviceReading], accessories: [DeviceReading]) -> [DeviceReading] {
        var live = Dictionary(accessories.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let updated = profiler.map { p -> DeviceReading in
            guard var r = live.removeValue(forKey: p.id) else { return p }
            r.kind = p.kind
            let extra = p.subLevels.filter { s in !r.subLevels.contains { $0.label == s.label } }
            // Without live L/R detail, the profiler's may be old: use it only if it matches the live combined level.
            let hasSides = r.subLevels.contains { $0.label != "Case" }
            let isCurrent = p.subLevels.filter { $0.label != "Case" }.map(\.level).min() == r.level
            r.subLevels = (hasSides || isCurrent ? extra : extra.filter { $0.label == "Case" }) + r.subLevels
            return r
        }
        return updated + accessories.filter { live.removeValue(forKey: $0.id) != nil }
    }
}
