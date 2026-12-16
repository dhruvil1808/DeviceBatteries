import Foundation

public func isStale(_ r: DeviceReading, now: Date, threshold: TimeInterval = 3600) -> Bool {
    now.timeIntervalSince(r.updatedAt) > threshold
}

public func ageText(_ r: DeviceReading, now: Date) -> String {
    let s = max(0, now.timeIntervalSince(r.updatedAt))
    switch s {
    case ..<60: return "now"
    case ..<3600: return "\(Int(s / 60)) min ago"
    case ..<86400: return "\(Int(s / 3600)) h ago"
    default: return "\(Int(s / 86400)) d ago"
    }
}

/// Disconnected devices report cached levels; keep the time we last actually saw them
/// (last change, or last time connected) so the age shown is honest.
public func carryForward(previous: [DeviceReading], current: [DeviceReading]) -> [DeviceReading] {
    let old = Dictionary(previous.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    return current.map { cur in
        guard !cur.isConnected, let prev = old[cur.id],
              prev.level == cur.level, prev.subLevels == cur.subLevels else { return cur }
        var r = cur
        r.updatedAt = prev.updatedAt
        return r
    }
}
