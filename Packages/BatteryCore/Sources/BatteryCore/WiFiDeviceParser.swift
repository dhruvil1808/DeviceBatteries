import Foundation

/// Parses the DeviceReader helper's output: one JSON object per line, one line per iPhone/iPad.
public enum WiFiDeviceParser {
    /// Kept from when these readings came from files, so saved orders and stored rows still match.
    static let idPrefix = "file:"

    static func id(name: String) -> String {
        idPrefix + name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private struct Watch: Decodable { let name: String, model: String, level: Int, charging: Bool? }
    private struct Device: Decodable { let udid: String, name: String, model: String, level: Int, charging: Bool?, watches: [Watch]? }

    /// `udids` are the devices that gave a reading.
    public static func parse(_ data: Data, now: Date) -> (udids: [String], readings: [DeviceReading]) {
        var udids: [String] = [], readings: [DeviceReading] = []
        for line in data.split(separator: UInt8(ascii: "\n")) {
            guard let d = try? JSONDecoder().decode(Device.self, from: Data(line)),
                  let r = reading(d.name, d.model, d.level, d.charging, now) else { continue }
            udids.append(d.udid)
            readings.append(r)
            readings += (d.watches ?? []).compactMap { reading($0.name, $0.model, $0.level, $0.charging, now) }
        }
        return (udids, readings)
    }

    private static func reading(_ rawName: String, _ model: String, _ level: Int, _ charging: Bool?, _ now: Date) -> DeviceReading? {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, (0...100).contains(level) else { return nil }
        let kind: DeviceKind = model.hasPrefix("iPad") ? .ipad : model.hasPrefix("Watch") ? .watch : .iphone
        return DeviceReading(id: id(name: name), name: name, kind: kind, level: level, isCharging: charging,
                             isConnected: true, updatedAt: now, source: "wifi")
    }
}
