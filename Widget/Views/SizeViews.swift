import SwiftUI
import BatteryCore

/// True when any tile in the row shows an age, so every tile reserves the caption line.
private func needsAgeLine(_ row: [DisplayItem], _ now: Date) -> Bool {
    row.contains { showsAge($0.reading, now: now) }
}

struct SmallView: View {
    let items: [DisplayItem]
    let now: Date
    var body: some View {
        if items.count == 1, let item = items.first {
            BatteryTile(item: item, now: now, size: 92)
        } else {
            Grid(horizontalSpacing: 18, verticalSpacing: 8) {
                ForEach(Array(Array(items.prefix(4)).rows(of: 2).enumerated()), id: \.offset) { _, row in
                    GridRow { ForEach(row) { BatteryTile(item: $0, now: now, size: 46, reserveAgeLine: needsAgeLine(row, now)) } }
                }
            }
        }
    }
}

struct MediumView: View {
    let items: [DisplayItem]
    let now: Date
    var body: some View {
        if items.count <= 4 {
            HStack(spacing: 0) {
                ForEach(items) { BatteryTile(item: $0, now: now, size: 56, reserveAgeLine: needsAgeLine(items, now)).frame(maxWidth: .infinity) }
            }
        } else {
            Grid(horizontalSpacing: 0, verticalSpacing: 6) {
                ForEach(Array(Array(items.prefix(8)).rows(of: 4).enumerated()), id: \.offset) { _, row in
                    GridRow { ForEach(row) { BatteryTile(item: $0, now: now, size: 36, reserveAgeLine: needsAgeLine(row, now)).frame(maxWidth: .infinity) } }
                }
            }
        }
    }
}

struct LargeView: View {
    let items: [DisplayItem]
    let now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.prefix(8).enumerated()), id: \.element.id) { i, item in
                if i > 0 { Divider().padding(.leading, 44) }
                BatteryRow(item: item, now: now).padding(.vertical, 6)
            }
            Spacer(minLength: 0)
        }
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
