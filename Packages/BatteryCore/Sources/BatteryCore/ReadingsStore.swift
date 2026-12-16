import Foundation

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
    public func save(_ readings: [DeviceReading], heartbeat: TimeInterval = 600) throws -> Bool {
        func strip(_ rs: [DeviceReading]) -> [DeviceReading] {
            rs.map { var r = $0; r.updatedAt = .distantPast; return r }
        }
        if FileManager.default.fileExists(atPath: url.path) {
            let stored = load()
            let newest = { (rs: [DeviceReading]) in rs.map(\.updatedAt).max() ?? .distantPast }
            let heartbeatDue = newest(readings).timeIntervalSince(newest(stored)) >= heartbeat
            if strip(stored) == strip(readings), !heartbeatDue { return false }
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(readings).write(to: url, options: .atomic)
        return true
    }
}

/// macOS team-prefixed App Group shared by the Hub app and the widget.
public enum AppGroup {
    public static let id = "TEAMID1234.com.example.devicebatteries"
}
