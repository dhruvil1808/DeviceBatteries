import Foundation

/// iOS doesn't answer queries about Low Power Mode, but its home screen process logs the battery state of the
/// iPhone/iPad and the paired Watch whenever one changes. This picks the mode out of those messages.
public struct LowPowerLog: Codable, Equatable, Sendable {
    public let name: String
    public let isLowPower: Bool
    public init(name: String, isLowPower: Bool) { self.name = name; self.isLowPower = isLowPower }

    public static func parse(_ message: String) -> LowPowerLog? {
        guard message.contains("BCBatteryDevice"),
              let name = field("; name = ", in: message), !name.isEmpty,
              let active = field("; lowPowerModeActive = ", in: message) else { return nil }
        switch active {
        case "YES": return LowPowerLog(name: name, isLowPower: true)
        case "NO": return LowPowerLog(name: name, isLowPower: false)
        default: return nil
        }
    }

    /// Whether the message is about the iPhone or iPad that logged it, not something paired with it.
    public static func isDeviceItself(_ message: String) -> Bool {
        message.contains("BCBatteryDevice") && field("; internal = ", in: message) == "YES"
    }

    static func field(_ key: String, in s: String) -> String? {
        guard let start = s.range(of: key)?.upperBound, let end = s[start...].firstIndex(of: ";") else { return nil }
        return String(s[start..<end])
    }
}

/// Remembers each device's last known Low Power Mode between the infrequent log checks.
public struct LowPowerTracker: Sendable {
    private static let lifetime: TimeInterval = 3600
    private var known: [String: (value: Bool, at: Date)] = [:]
    /// `stored`: rows saved before a restart.
    public init(stored: [DeviceReading] = []) {
        for r in stored where r.id.hasPrefix(WiFiDeviceParser.idPrefix) {
            if let on = r.isLowPower { known[r.id] = (on, r.updatedAt) }
        }
    }

    /// Takes the DeviceReader helper's `--low-power` output (one JSON object per line). False if it had nothing.
    @discardableResult
    public mutating func record(_ output: Data, now: Date) -> Bool {
        var found = false
        for line in output.split(separator: UInt8(ascii: "\n")) {
            guard let e = try? JSONDecoder().decode(LowPowerLog.self, from: Data(line)) else { continue }
            known[WiFiDeviceParser.id(name: e.name)] = (e.isLowPower, now)
            found = true
        }
        return found
    }

    public func apply(to readings: [DeviceReading], now: Date) -> [DeviceReading] {
        readings.map {
            var r = $0
            r.isLowPower = known[r.id].flatMap { now.timeIntervalSince($0.at) <= Self.lifetime ? $0.value : nil }
            return r
        }
    }
}
