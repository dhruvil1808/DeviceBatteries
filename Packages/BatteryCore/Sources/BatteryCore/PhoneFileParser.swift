import Foundation

/// Parses the JSON file the "Report Battery" shortcut writes. Shortcuts formats values loosely,
/// so every field is accepted as number, bool or string.
public enum PhoneFileParser {
    public static func parse(_ data: Data, fileModified: Date) -> DeviceReading? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawName = obj["name"] as? String else { return nil }
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let level = level(obj["level"]) else { return nil }

        let model = (obj["model"] as? String ?? "").lowercased()
        let kind: DeviceKind = model.contains("ipad") ? .ipad : model.contains("watch") ? .watch : .iphone

        return DeviceReading(id: "file:" + name.lowercased(), name: name, kind: kind, level: level,
                             isCharging: charging(obj["charging"]), isConnected: true,
                             updatedAt: measured(date(obj["date"]), fileModified: fileModified), source: "icloud")
    }

    /// Measurement time from the file, unless it is more than 5 min ahead of the file's own
    /// timestamp (clock skew or a typo would otherwise look fresh forever).
    static func measured(_ d: Date?, fileModified: Date) -> Date {
        guard let d, d <= fileModified.addingTimeInterval(300) else { return fileModified }
        return d
    }

    static func number(_ v: Any?) -> Double? {
        if let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { return n.doubleValue }
        guard let s = v as? String else { return nil }
        let cleaned = s.replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }

    static func level(_ v: Any?) -> Int? {
        guard var x = number(v), x.isFinite else { return nil }
        if x > 0 && x < 1 { x *= 100 }          // Shortcuts sometimes gives a fraction
        let rounded = Int(x.rounded())
        return (0...100).contains(rounded) ? rounded : nil
    }

    static func charging(_ v: Any?) -> Bool? {
        if let n = v as? NSNumber { return n.boolValue }
        switch (v as? String)?.trimmingCharacters(in: .whitespaces).lowercased() {
        case "yes", "true", "1", "charging": return true
        case "no", "false", "0", "unplugged": return false
        default: return nil
        }
    }

    static func date(_ v: Any?) -> Date? {
        guard let s = v as? String else { return nil }
        let f = ISO8601DateFormatter()
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s)
    }
}
