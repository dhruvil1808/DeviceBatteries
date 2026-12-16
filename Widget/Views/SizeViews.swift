import SwiftUI
import BatteryCore


struct SmallView: View {
    let readings: [DeviceReading]
    let now: Date
    var body: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 6) {
            ForEach(Array(Array(readings.prefix(4)).rows(of: 2).enumerated()), id: \.offset) { _, row in
                GridRow { ForEach(row) { RingTile(reading: $0, now: now, size: 38) } }
            }
        }
    }
}

struct MediumView: View {
    let readings: [DeviceReading]
    let now: Date
    var body: some View {
        Grid(horizontalSpacing: 14, verticalSpacing: 6) {
            ForEach(Array(Array(readings.prefix(6)).rows(of: 3).enumerated()), id: \.offset) { _, row in
                GridRow { ForEach(row) { RingTile(reading: $0, now: now, size: 36) } }
            }
        }
    }
}

struct LargeView: View {
    let readings: [DeviceReading]
    let now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Batteries").font(.system(size: 13, weight: .semibold))
            ForEach(readings.prefix(8)) { LargeRow(reading: $0, now: now) }
            Spacer(minLength: 0)
        }
    }
}

struct LargeRow: View {
    let reading: DeviceReading
    let now: Date
    var body: some View {
        let stale = isStale(reading, now: now)
        let band = LevelBand(level: reading.level)
        HStack(spacing: 10) {
            Image(systemName: reading.kind.symbolName)
                .font(.system(size: 18))
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(reading.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                    if reading.isCharging == true { Image(systemName: "bolt.fill").font(.system(size: 10)).foregroundStyle(band.color) }
                    Spacer()
                    Text("\(reading.level)%").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                }
                LevelBar(level: reading.level, color: band.color)
                HStack {
                    if !reading.subLevels.isEmpty {
                        Text(reading.subLevels.map { "\($0.label) \($0.level)%" }.joined(separator: " · "))
                    }
                    Spacer()
                    Text(reading.isConnected ? ageText(reading, now: now)
                         : reading.updatedAt == .distantPast ? "cached level" : "last seen \(ageText(reading, now: now))")
                }
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
            }
        }
        .opacity(stale ? 0.45 : 1)
    }
}

struct LevelBar: View {
    let level: Int
    let color: Color
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.22))
                Capsule().fill(color).frame(width: max(4, geo.size.width * CGFloat(level) / 100))
            }
        }
        .frame(height: 5)
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "battery.100percent.bolt").font(.title2)
            Text("Open Batteries Hub").font(.caption).multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary)
    }
}

extension Array {
    func rows(of n: Int) -> [[Element]] {
        stride(from: 0, to: count, by: n).map { Array(self[$0..<Swift.min($0 + n, count)]) }
    }
}
