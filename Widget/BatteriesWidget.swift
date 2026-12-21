import WidgetKit
import SwiftUI
import BatteryCore

struct BatteriesEntry: TimelineEntry {
    let date: Date
    let readings: [DeviceReading]
    var order: [String] = []
    /// Turned off in the app.
    var isOff = false
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> BatteriesEntry {
        BatteriesEntry(date: .now, readings: SampleReadings.all(now: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping (BatteriesEntry) -> Void) {
        let real = load()
        completion(BatteriesEntry(date: .now, readings: context.isPreview && real.isEmpty ? SampleReadings.all(now: .now) : real, order: loadOrder(),
                                  isOff: !context.isPreview && isOff))
    }

    /// Entries every 15 min for an hour so ages and stale-dimming stay correct between reloads.
    func getTimeline(in context: Context, completion: @escaping (Timeline<BatteriesEntry>) -> Void) {
        let readings = load()
        let order = loadOrder(), isOff = isOff
        let now = Date()
        let entries = (0...4).map { BatteriesEntry(date: now.addingTimeInterval(Double($0) * 900), readings: readings, order: order, isOff: isOff) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private var isOff: Bool { BatterySwitch.shared(groupID: AppGroup.id)?.isOn == false }

    private func load() -> [DeviceReading] {
        ReadingsStore.sharedURL(groupID: AppGroup.id).map(ReadingsStore.init)?.load() ?? []
    }

    private func loadOrder() -> [String] {
        DisplayOrderStore.shared(groupID: AppGroup.id)?.load() ?? []
    }
}

struct BatteriesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BatteriesEntry

    var body: some View {
        Group {
            if entry.isOff {
                EmptyStateView(text: "Batteries are turned off in MacExtras")
            } else if entry.readings.isEmpty {
                EmptyStateView(text: "Open MacExtras")
            } else {
                let items = DisplayOrder.apply(entry.order, to: displayItems(entry.readings))
                switch family {
                case .systemSmall: SmallView(items: items, now: entry.date)
                case .systemMedium: MediumView(items: items, now: entry.date)
                default: LargeView(items: items, now: entry.date)
                }
            }
        }
        .containerBackground(.background, for: .widget)
    }
}

@main
struct BatteriesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DeviceBatteries", provider: Provider()) { entry in
            BatteriesWidgetView(entry: entry)
        }
        .configurationDisplayName("Device Batteries")
        .description("Battery levels for your Mac, iPhone, iPad, Watch, AirPods and accessories.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

enum SampleReadings {
    static func all(now: Date) -> [DeviceReading] {
        [
            DeviceReading(id: "mac", name: "MacBook Air", kind: .mac, level: 58, isCharging: false, isConnected: true, updatedAt: now, source: "sample"),
            DeviceReading(id: "iphone", name: "iPhone", kind: .iphone, level: 81, isCharging: true, isConnected: true, updatedAt: now.addingTimeInterval(-300), source: "sample"),
            DeviceReading(id: "watch", name: "Apple Watch", kind: .watch, level: 15, isCharging: false, isConnected: true, updatedAt: now.addingTimeInterval(-1200), source: "sample"),
            DeviceReading(id: "bt:AirPods", name: "AirPods Pro", kind: .airpods, level: 100,
                          subLevels: [.init(label: "L", level: 100), .init(label: "R", level: 100), .init(label: "Case", level: 74)],
                          isCharging: nil, isConnected: false, updatedAt: now.addingTimeInterval(-7200), source: "sample"),
            DeviceReading(id: "ipad", name: "iPad", kind: .ipad, level: 8, isCharging: false, isConnected: true, updatedAt: now.addingTimeInterval(-600), source: "sample"),
            DeviceReading(id: "bt:kb", name: "MX Keys Mini", kind: .keyboard, level: 57, isCharging: nil, isConnected: true, updatedAt: now, source: "sample"),
        ]
    }
}

#Preview(as: .systemSmall) { BatteriesWidget() } timeline: { BatteriesEntry(date: .now, readings: SampleReadings.all(now: .now)) }
#Preview(as: .systemMedium) { BatteriesWidget() } timeline: { BatteriesEntry(date: .now, readings: SampleReadings.all(now: .now)) }
#Preview(as: .systemLarge) { BatteriesWidget() } timeline: { BatteriesEntry(date: .now, readings: SampleReadings.all(now: .now)) }
#Preview("Empty", as: .systemSmall) { BatteriesWidget() } timeline: { BatteriesEntry(date: .now, readings: []) }
