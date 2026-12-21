import Foundation

/// Parses IOKit accessory power-source descriptions (what `pmset -g accps` shows).
/// Covers Bluetooth mice/keyboards that system_profiler lists without a battery level.
public enum AccessoryParser {
    public static func parse(_ sources: [[String: Any]], now: Date) -> [DeviceReading] {
        sources.compactMap { d in
            guard d["Type"] as? String == "Accessory Source",
                  (d["Transport Type"] as? String)?.hasPrefix("Bluetooth") == true,
                  d["Is Present"] as? Bool != false,
                  d["Part Identifier"] as? String != "Case",   // not a device of its own
                  let name = d["Name"] as? String, !name.isEmpty,
                  let cap = d["Current Capacity"] as? Int,
                  let maxCap = d["Max Capacity"] as? Int, maxCap > 0 else { return nil }
            let level = Int((Double(cap) / Double(maxCap) * 100).rounded())
            let kind: DeviceKind
            switch d["Accessory Category"] as? String {
            case "Keyboard": kind = .keyboard
            case "Mouse": kind = .mouse
            case "Headset", "Headphone": kind = d["Vendor ID"] as? Int == 0x4C ? .airpods : .headphones
            default: kind = .other
            }
            return DeviceReading(id: "bt:" + name, name: name, kind: kind, level: min(100, max(0, level)),
                                 isCharging: d["Is Charging"] as? Bool, isConnected: true,
                                 updatedAt: now, source: "bluetooth")
        }
    }

    /// Adds accessories system_profiler had no level for; its own rows (with L/R/case detail) win.
    public static func fillMissing(in profiler: [DeviceReading], from accessories: [DeviceReading]) -> [DeviceReading] {
        var seen = Set(profiler.map(\.id))
        return profiler + accessories.filter { seen.insert($0.id).inserted }
    }
}
