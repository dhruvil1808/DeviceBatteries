import Foundation

/// A press or release of a volume key. Keyboards send them as media keys or as ordinary ones.
public struct VolumeKey: Equatable, Sendable {
    public enum Action: Sendable { case up, down, mute }
    public let action: Action
    public let isDown: Bool
    public init(action: Action, isDown: Bool) { self.action = action; self.isDown = isDown }

    /// From the data of a media key event: the key in the upper half, then its state.
    public init?(mediaKeyData data: Int) {
        let code = (data >> 16) & 0xFFFF, state = (data >> 8) & 0xFF
        let actions: [Int: Action] = [0: .up, 1: .down, 7: .mute]
        guard let action = actions[code], state == 0x0A || state == 0x0B else { return nil }
        self.init(action: action, isDown: state == 0x0A)
    }

    public init?(keyCode: Int64, isDown: Bool) {
        let actions: [Int64: Action] = [72: .up, 73: .down, 74: .mute]
        guard let action = actions[keyCode] else { return nil }
        self.init(action: action, isDown: isDown)
    }
}

/// What's left of a timer: "4:59", or "1:02:05" from an hour. A part of a second counts as a whole one.
public func timerText(_ remaining: TimeInterval) -> String {
    let seconds = Int(max(remaining, 0).rounded(.up))
    return seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        : String(format: "%d:%02d", seconds / 60, seconds % 60)
}

/// How much longer the Mac is kept awake, short enough for beside the notch. nil is until it's turned off.
public func awakeText(remaining: TimeInterval?) -> String {
    guard let remaining else { return "On" }
    let minutes = Int((max(remaining, 0) / 60).rounded(.up))
    return minutes >= 60 ? "\(Int((Double(minutes) / 60).rounded()))h" : "\(max(minutes, 1))m"
}
