import Foundation

public enum DeviceKind: String, Codable, Sendable {
    case mac, iphone, ipad, pencil, watch, airpods, headphones, keyboard, mouse, other
}

public struct SubLevel: Codable, Equatable, Sendable {
    public let label: String
    public let level: Int
    public let isCharging: Bool?
    public init(label: String, level: Int, isCharging: Bool? = nil) {
        self.label = label; self.level = level; self.isCharging = isCharging
    }
}

public struct DeviceReading: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var kind: DeviceKind
    public var level: Int
    public var subLevels: [SubLevel]
    public var isCharging: Bool?
    /// Low Power Mode; nil when unknown.
    public var isLowPower: Bool?
    public var isConnected: Bool
    public var updatedAt: Date
    public var source: String

    public init(id: String, name: String, kind: DeviceKind, level: Int, subLevels: [SubLevel] = [],
                isCharging: Bool?, isLowPower: Bool? = nil, isConnected: Bool, updatedAt: Date, source: String) {
        self.id = id; self.name = name; self.kind = kind; self.level = level
        self.subLevels = subLevels; self.isCharging = isCharging; self.isLowPower = isLowPower; self.isConnected = isConnected
        self.updatedAt = updatedAt; self.source = source
    }
}
