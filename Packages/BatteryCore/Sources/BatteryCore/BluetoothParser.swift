import Foundation

/// Parses `system_profiler SPBluetoothDataType -json` into battery readings.
public enum BluetoothParser {
    public static func parse(_ data: Data, now: Date) -> [DeviceReading] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let roots = json["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        var out: [DeviceReading] = []
        for root in roots {
            for (section, connected) in [("device_connected", true), ("device_not_connected", false)] {
                for entry in root[section] as? [[String: Any]] ?? [] {
                    for (name, value) in entry {
                        guard let props = value as? [String: Any],
                              let r = reading(name: name, props: props, connected: connected, now: now) else { continue }
                        out.append(r)
                    }
                }
            }
        }
        // A device can appear in both sections; keep one row per id, preferring the connected one.
        var seen: [String: Int] = [:]
        var unique: [DeviceReading] = []
        for r in out {
            if let i = seen[r.id] {
                if r.isConnected && !unique[i].isConnected { unique[i] = r }
            } else {
                seen[r.id] = unique.count
                unique.append(r)
            }
        }
        return unique
    }

    static func level(_ s: Any?) -> Int? {
        guard let s = s as? String else { return nil }
        let digits = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "%", with: "")
        guard let v = Int(digits), (0...100).contains(v) else { return nil }
        return v
    }

    static func reading(name: String, props: [String: Any], connected: Bool, now: Date) -> DeviceReading? {
        let left = level(props["device_batteryLevelLeft"])
        let right = level(props["device_batteryLevelRight"])
        let caseLevel = level(props["device_batteryLevelCase"])
        let main = level(props["device_batteryLevelMain"])
        let buds = [left, right].compactMap { $0 }
        guard let lvl = main ?? buds.min() else { return nil }

        var subs: [SubLevel] = []
        if let left { subs.append(SubLevel(label: "L", level: left)) }
        if let right { subs.append(SubLevel(label: "R", level: right)) }
        if let caseLevel { subs.append(SubLevel(label: "Case", level: caseLevel)) }

        let minor = props["device_minorType"] as? String ?? ""
        let vendor = (props["device_vendorID"] as? String ?? "").lowercased()
        let kind: DeviceKind
        switch minor {
        case "Headphones": kind = vendor == "0x004c" ? .airpods : .headphones
        case "Keyboard": kind = .keyboard
        case "Mouse": kind = .mouse
        default: kind = .other
        }
        return DeviceReading(id: "bt:" + name, name: name, kind: kind, level: lvl, subLevels: subs,
                             isCharging: nil, isConnected: connected, updatedAt: now, source: "bluetooth")
    }
}
