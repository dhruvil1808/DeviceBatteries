import SwiftUI
import BatteryCore

extension LevelBand {
    /// Apple's battery colours.
    var color: Color {
        switch self {
        case .good: Color(red: 0.20, green: 0.84, blue: 0.29)
        case .lowPower: Color(red: 1.0, green: 0.8, blue: 0.0)
        case .low: Color(red: 1.0, green: 0.27, blue: 0.23)
        }
    }
}

/// Apple-style battery ring: tinted track, coloured arc, device glyph in the middle,
/// bolt in a gap at the top while charging.
struct BatteryRing: View {
    let item: DisplayItem
    var size: CGFloat = 52

    var body: some View {
        let color = LevelBand(level: item.level, isLowPower: item.reading.isLowPower == true).color
        let line = max(3, size * 0.1)
        // While charging the ring is open at the top, so the bolt stands clear of it on any background.
        let gap: CGFloat = item.isCharging == true ? 0.085 : 0
        ZStack {
            Circle()
                .trim(from: gap, to: 1 - gap)
                .stroke(color.opacity(0.28), style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: gap, to: gap + (1 - 2 * gap) * max(0.02, CGFloat(item.level) / 100))
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: item.symbol)
                .font(.system(size: size * 0.5, weight: .regular))
                .foregroundStyle(.primary)
                .offset(y: item.isCharging == true ? size * 0.04 : 0)   // room for the bolt
            if item.isCharging == true {
                Image(systemName: "bolt.fill")
                    .font(.system(size: size * 0.29, weight: .bold))
                    .foregroundStyle(color)
                    .offset(y: -size * 0.46)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Ring with percentage underneath; age caption only when the reading is old.
struct BatteryTile: View {
    let item: DisplayItem
    let now: Date
    var size: CGFloat = 52
    /// Keep an empty caption line so rings line up when a neighbour shows its age.
    var reserveAgeLine = false

    private var caption: String {
        guard showsAge(item.reading, now: now) else { return " " }
        return item.reading.updatedAt == .distantPast ? "last known" : ageText(item.reading, now: now)
    }

    var body: some View {
        let stale = isStale(item.reading, now: now)
        VStack(spacing: 4) {
            BatteryRing(item: item, size: size)
            Text("\(item.level)%")
                .font(.system(size: max(11, size * 0.24), weight: .medium))
                .monospacedDigit()
            if showsAge(item.reading, now: now) || reserveAgeLine {
                Text(caption)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .opacity(stale ? 0.45 : 1)
    }
}

/// What a device is doing, or how old its reading is; nil when there's nothing to add.
func statusText(_ item: DisplayItem, now: Date, isAlert: Bool) -> String? {
    let r = item.reading
    if r.updatedAt == .distantPast { return "Last known level" }
    if !r.isConnected { return "Not connected · \(ageText(r, now: now))" }
    if showsAge(r, now: now) { return ageText(r, now: now).capitalizedFirst }
    let parts = [isAlert ? "Low battery" : nil, item.isCharging == true ? "Charging" : nil, r.isLowPower == true ? "Low Power Mode" : nil,
                 item.earbudText].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
}

/// List row (large widget and menu bar panel): ring, name + status, percentage.
struct BatteryRow: View {
    let item: DisplayItem
    let now: Date
    var ringSize: CGFloat = 34
    /// Point out a battery that needs charging, in words and red.
    var isAlert = false
    /// Added to the status.
    var extra: String?

    private var status: String? {
        let parts = [statusText(item, now: now, isAlert: isAlert), extra].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 10) {
            BatteryRing(item: item, size: ringSize)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                if let status {
                    Text(status).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Text("\(item.level)%")
                .font(.system(size: 13, weight: isAlert ? .semibold : .medium))
                .monospacedDigit()
                .foregroundStyle(isAlert ? AnyShapeStyle(LevelBand.low.color) : AnyShapeStyle(.secondary))
        }
        .opacity(isStale(item.reading, now: now) ? 0.45 : 1)
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
