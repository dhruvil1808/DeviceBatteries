import Foundation

/// The highest volume for an app: twice as loud as the app plays by itself.
public let maxAppVolume = 2.0
/// Where the app's own volume sits on its slider; the rest boosts it.
private let fullAt = 0.8

/// The slider's first 80 % go up to the app's own volume, so the usual range keeps most of the room.
public func sliderPosition(forVolume volume: Double) -> Double {
    let volume = min(max(volume, 0), maxAppVolume)
    return volume <= 1 ? volume * fullAt : fullAt + (volume - 1) / (maxAppVolume - 1) * (1 - fullAt)
}

/// The volume at a place on the slider. Close to the app's own volume it's exactly that, so it's easy to go back to.
public func appVolume(forSliderPosition position: Double) -> Double {
    let position = min(max(position, 0), 1)
    if abs(position - fullAt) < 0.015 { return 1 }
    return position <= fullAt ? position / fullAt : 1 + (position - fullAt) / (1 - fullAt) * (maxAppVolume - 1)
}

/// Keeps boosted sound from clipping: unchanged up to 0.8, then bending smoothly towards 1 without reaching it.
@inlinable
public func softLimit(_ sample: Float) -> Float {
    let size = abs(sample)
    guard size > 0.8 else { return sample }
    let limited = 0.8 + 0.2 * tanh((size - 0.8) / 0.2)
    return sample < 0 ? -limited : limited
}
