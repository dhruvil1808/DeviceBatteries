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
