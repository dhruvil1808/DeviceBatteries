import Foundation

/// A press or release of a brightness key. Keyboards send them as media keys or as ordinary ones.
public struct BrightnessKey: Equatable, Sendable {
    public let isUp: Bool, isDown: Bool
    /// `isDown` is about the key press; `isUp` about the brightness.
    public init(isUp: Bool, isDown: Bool) { self.isUp = isUp; self.isDown = isDown }

    /// From the data of a media key event: the key in the upper half, then its state.
    public init?(mediaKeyData data: Int) {
        let code = (data >> 16) & 0xFFFF, state = (data >> 8) & 0xFF
        guard code == 2 || code == 3, state == 0x0A || state == 0x0B else { return nil }
        self.init(isUp: code == 2, isDown: state == 0x0A)
    }

    public init?(keyCode: Int64, isDown: Bool) {
        guard keyCode == 144 || keyCode == 145 else { return nil }
        self.init(isUp: keyCode == 144, isDown: isDown)
    }
}

/// The next of macOS's 16 steps, or of 64 with Option and Shift held.
public func brightnessStep(from level: Double, up: Bool, isFine: Bool) -> Double {
    let steps = isFine ? 64.0 : 16.0
    let position = level * steps
    // Monitors round to whole percents, so a level can be just beside a step.
    let next = up ? (position + 0.35).rounded(.down) + 1 : (position - 0.35).rounded(.up) - 1
    return min(max(next / steps, 0), 1)
}
