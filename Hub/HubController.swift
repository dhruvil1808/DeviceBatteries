import AppKit
import WidgetKit
import BatteryCore
import os

private let log = Logger(subsystem: "com.example.devicebatteries", category: "hub")

/// Collects readings from all sources, persists them for the widget, reloads the widget on change.
@MainActor
final class HubController: ObservableObject {
    @Published private(set) var readings: [DeviceReading] = []

    private let store = ReadingsStore.sharedURL(groupID: AppGroup.id).map(ReadingsStore.init)
    private let mac = MacPowerSource()
    private let bluetooth = BluetoothPoller()
    private var btReadings: [DeviceReading] = []
    private var wakeObserver: NSObjectProtocol?

    private static let kindOrder: [DeviceKind] = [.mac, .iphone, .ipad, .watch, .airpods, .headphones, .keyboard, .mouse, .other]

    init() {
        readings = store?.load() ?? []
        mac.observe { [weak self] in Task { @MainActor in self?.refresh() } }
        bluetooth.start(interval: 60) { [weak self] rs in
            Task { @MainActor in
                self?.btReadings = rs
                self?.refresh()
            }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.refresh()
                    self?.bluetooth.pollNow()
                }
            }
        refresh()
    }

    func refresh() {
        let now = Date()
        var current: [DeviceReading] = []
        if let m = mac.current(now: now) { current.append(m) }
        current += btReadings
        current.sort {
            let a = Self.kindOrder.firstIndex(of: $0.kind) ?? 99, b = Self.kindOrder.firstIndex(of: $1.kind) ?? 99
            return a != b ? a < b : $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let merged = carryForward(previous: store?.load() ?? readings, current: current)
        readings = merged
        let summary = merged.map { "\($0.name)=\($0.level)%\($0.isCharging == true ? "+" : "")\($0.subLevels.map { " \($0.label)\($0.level)" }.joined()) @\(ageText($0, now: now))" }.joined(separator: ", ")
        let saved = (try? store?.save(merged)) == true
        log.info("refresh saved=\(saved) \(summary, privacy: .public)")
        if saved {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var menuSymbol: String {
        guard let low = readings.map(\.level).min() else { return "battery.100percent" }
        switch low {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}
