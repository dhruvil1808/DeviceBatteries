import SwiftUI
import BatteryCore


extension LevelBand {
    var color: Color {
        switch self {
        case .good: .green
        case .low: .yellow
        case .critical: .red
        }
    }
}

/// Circular level ring with the device icon inside and a charging bolt badge.
struct RingView: View {
    let level: Int
    let kind: DeviceKind
    let charging: Bool?
    let stale: Bool
    var size: CGFloat = 44

    var body: some View {
        let band = LevelBand(level: level)
        ZStack {
            Circle().stroke(band.color.opacity(0.25), lineWidth: size * 0.1)
            Circle()
                .trim(from: 0, to: CGFloat(level) / 100)
                .stroke(band.color, style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: kind.symbolName)
                .font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(.primary)
            if charging == true {
                Image(systemName: "bolt.fill")
                    .font(.system(size: size * 0.24, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(size * 0.05)
                    .background(Circle().fill(band.color))
                    .offset(x: size * 0.36, y: -size * 0.36)
            }
        }
        .frame(width: size, height: size)
        .opacity(stale ? 0.45 : 1)
    }
}

/// Ring plus percentage underneath (and age when not current).
struct RingTile: View {
    let reading: DeviceReading
    let now: Date
    var size: CGFloat = 44

    var body: some View {
        let stale = isStale(reading, now: now)
        VStack(spacing: 3) {
            RingView(level: reading.level, kind: reading.kind, charging: reading.isCharging, stale: false, size: size)
            Text("\(reading.level)%")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(ageText(reading, now: now))
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
        .opacity(stale ? 0.45 : 1)   // dim once for the whole tile
    }
}
