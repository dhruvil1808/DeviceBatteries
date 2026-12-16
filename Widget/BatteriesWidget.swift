import WidgetKit
import SwiftUI

// Stub replaced in Task 4.
struct StubEntry: TimelineEntry { let date: Date }
struct StubProvider: TimelineProvider {
    func placeholder(in context: Context) -> StubEntry { StubEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (StubEntry) -> Void) { completion(StubEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StubEntry>) -> Void) {
        completion(Timeline(entries: [StubEntry(date: .now)], policy: .never))
    }
}
@main
struct BatteriesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DeviceBatteries", provider: StubProvider()) { _ in
            Text("…").containerBackground(.fill.tertiary, for: .widget)
        }
    }
}
