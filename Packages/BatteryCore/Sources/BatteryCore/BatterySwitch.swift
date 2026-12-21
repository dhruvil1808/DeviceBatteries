import Foundation

/// Tells the widget that batteries are turned off in the app. The saved readings stay, for when they're turned on again.
public struct BatterySwitch: Sendable {
    /// Exists while batteries are off.
    public let marker: URL
    public init(marker: URL) { self.marker = marker }

    public static func shared(groupID: String) -> BatterySwitch? {
        ReadingsStore.sharedURL(groupID: groupID)
            .map { BatterySwitch(marker: $0.deletingLastPathComponent().appendingPathComponent("batteries-off")) }
    }

    public var isOn: Bool { !FileManager.default.fileExists(atPath: marker.path) }

    public func set(_ on: Bool) throws {
        guard on != isOn else { return }
        if on { return try FileManager.default.removeItem(at: marker) }
        try FileManager.default.createDirectory(at: marker.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: marker)
    }
}
