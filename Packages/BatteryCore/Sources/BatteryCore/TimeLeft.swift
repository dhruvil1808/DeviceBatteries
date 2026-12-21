import Foundation

/// How long until the Mac's battery is empty or, while it charges, full.
public struct TimeLeft: Equatable, Sendable {
    public let minutes: Int
    public let isCharging: Bool

    /// nil while macOS is still working it out, or when the battery isn't going up or down.
    public init?(minutesToEmpty: Int?, minutesToFull: Int?, isCharging: Bool, isPluggedIn: Bool) {
        guard isCharging || !isPluggedIn, let minutes = isCharging ? minutesToFull : minutesToEmpty,
              minutes > 0, minutes < 65_535 else { return nil }
        self.minutes = minutes
        self.isCharging = isCharging
    }

    public var text: String {
        let hours = minutes / 60, rest = minutes % 60
        let time = [hours > 0 ? "\(hours)h" : nil, rest > 0 ? "\(rest)m" : nil].compactMap { $0 }.joined(separator: " ")
        return time + (isCharging ? " to full" : " left")
    }
}
