import Foundation

public enum SaveResult: Sendable, Equatable {
    /// Nothing written.
    case unchanged
    /// Same levels, timestamps refreshed — widget picks this up on its own timeline (no reload needed).
    case heartbeat
    /// Levels/charging/devices changed — reload the widget.
    case changed
}

public struct ReadingsStore: Sendable {
    public let url: URL
    public init(url: URL) { self.url = url }

    public static func sharedURL(groupID: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?
            .appendingPathComponent("readings.json")
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.prettyPrinted, .sortedKeys]; return e
    }
    private static var decoder: JSONDecoder {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }

    public func load() -> [DeviceReading] {
        guard let data = try? Data(contentsOf: url),
              let rs = try? Self.decoder.decode([DeviceReading].self, from: data) else { return [] }
        return rs
    }

    /// Writes when something other than `updatedAt` changed, or when the stored data is
    /// `heartbeat` seconds older than the new data (keeps ages honest). Returns whether it wrote.
    @discardableResult
    public func save(_ readings: [DeviceReading], heartbeat: TimeInterval = 600) throws -> SaveResult {
        func strip(_ rs: [DeviceReading]) -> [DeviceReading] {
            rs.map { var r = $0; r.updatedAt = .distantPast; return r }
        }
        var result = SaveResult.changed
        if FileManager.default.fileExists(atPath: url.path) {
            let stored = load()
            let newest = { (rs: [DeviceReading]) in rs.map(\.updatedAt).max() ?? .distantPast }
            if strip(stored) == strip(readings) {
                guard newest(readings).timeIntervalSince(newest(stored)) >= heartbeat else { return .unchanged }
                result = .heartbeat
            }
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(readings).write(to: url, options: .atomic)
        return result
    }
}

/// macOS team-prefixed App Group shared by the Hub app and the widget.
/// Set at build time (`DBAppGroup` in Info.plist = "<TEAM_ID>.<BUNDLE_PREFIX>").
public enum AppGroup {
    public static var id: String {
        Bundle.main.object(forInfoDictionaryKey: "DBAppGroup") as? String ?? "DeviceBatteries.missing-app-group"
    }
}
