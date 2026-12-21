import Foundation

/// An iPad lists its Apple Pencil in the same log messages as its own battery (see `LowPowerLog`).
public struct PencilLog: Codable, Equatable, Sendable {
    public let level: Int
    public let isCharging: Bool
    /// Name of the iPad it belongs to; filled in by the DeviceReader helper.
    public var iPad: String?

    public init(level: Int, isCharging: Bool, iPad: String? = nil) {
        self.level = level; self.isCharging = isCharging; self.iPad = iPad
    }

    public static func parse(_ message: String) -> PencilLog? {
        guard message.contains("BCBatteryDevice"),
              LowPowerLog.field("; accessoryCategory = ", in: message) == "Pencil",
              LowPowerLog.field("; connected = ", in: message) == "YES",
              let level = LowPowerLog.field("; percentCharge = ", in: message).flatMap({ Int($0) }),
              (0...100).contains(level) else { return nil }
        return PencilLog(level: level, isCharging: LowPowerLog.field("; charging = ", in: message) == "YES")
    }

    /// Takes the DeviceReader helper's `--low-power` output, which has other lines too.
    public static func readings(_ output: Data, now: Date) -> [DeviceReading] {
        output.split(separator: UInt8(ascii: "\n")).compactMap { line in
            guard let p = try? JSONDecoder().decode(PencilLog.self, from: Data(line)), let iPad = p.iPad else { return nil }
            return DeviceReading(id: WiFiDeviceParser.id(name: iPad + " pencil"), name: "Apple Pencil", kind: .pencil,
                                 level: p.level, isCharging: p.isCharging, isConnected: true, updatedAt: now, source: "wifi")
        }
    }
}
