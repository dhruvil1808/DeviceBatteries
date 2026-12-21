import Foundation

public func isStale(_ r: DeviceReading, now: Date, threshold: TimeInterval = 3600) -> Bool {
    now.timeIntervalSince(r.updatedAt) > threshold
}

public func ageText(_ r: DeviceReading, now: Date) -> String {
    if r.updatedAt == .distantPast { return "unknown" }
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
        guard !cur.isConnected else { return cur }
        guard let prev = old[cur.id] else {
            var r = cur
            r.updatedAt = .distantPast   // cached level of unknown age
            return r
        }
        guard prev.level == cur.level, prev.subLevels == cur.subLevels else { return cur }
        var r = cur
        r.updatedAt = prev.updatedAt
        return r
    }
}

/// Devices macOS has stopped reporting (out of range, asleep) keep their last level and its age,
/// for up to a week so unpaired devices eventually go away.
private func lastKnown(_ stored: [DeviceReading], missingFrom polled: [DeviceReading], now: Date) -> [DeviceReading] {
    let have = Set(polled.map(\.id))
    return stored.filter { !have.contains($0.id) && now.timeIntervalSince($0.updatedAt) <= 7 * 86400 }.map {
        var r = $0
        r.isConnected = false
        return r
    }
}

private let kindOrder: [DeviceKind] = [.mac, .iphone, .ipad, .watch, .airpods, .headphones, .keyboard, .mouse, .other]

/// Builds the full list for the widget. `bluetooth == nil` means "not polled yet": stored
/// bluetooth rows are kept untouched. Same for `files == nil` and stored iCloud (phone) rows;
/// a non-nil `files` array is authoritative (a deleted file removes its row).
public func mergeReadings(previous: [DeviceReading], mac: DeviceReading?, bluetooth: [DeviceReading]?,
                          files: [DeviceReading]?, pendingFileIDs: Set<String> = [], now: Date) -> [DeviceReading] {
    // An empty answer (Bluetooth still waking up) is treated as "no data", not "no devices".
    let polled = (bluetooth?.isEmpty ?? true) ? nil : bluetooth
    let storedBT = previous.filter { $0.source == "bluetooth" }
    let bt = polled.map { carryForward(previous: previous, current: $0) + lastKnown(storedBT, missingFrom: $0, now: now) }
        ?? storedBT
    let phones: [DeviceReading]
    if let files {
        // Files iCloud hasn't downloaded yet (or mid-write) keep their stored row.
        let have = Set(files.map(\.id))
        phones = files + previous.filter { $0.source == "icloud" && pendingFileIDs.contains($0.id) && !have.contains($0.id) }
    } else {
        phones = previous.filter { $0.source == "icloud" }
    }
    var out = (mac.map { [$0] } ?? []) + phones + bt
    out.sort {
        let a = kindOrder.firstIndex(of: $0.kind) ?? 99, b = kindOrder.firstIndex(of: $1.kind) ?? 99
        return a != b ? a < b : $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
    return out
}
