import AppKit
import WidgetKit
import BatteryCore
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DeviceBatteries", category: "hub")

/// Collects readings from all sources, persists them for the widget, reloads the widget on change.
@MainActor
final class HubController: ObservableObject {
    @Published private(set) var readings: [DeviceReading] = []
    /// The user's order (DisplayItem ids), shared with the widget.
    @Published private(set) var order: [String] = []

    private let store = ReadingsStore.sharedURL(groupID: AppGroup.id).map(ReadingsStore.init)
    private let orderStore = DisplayOrderStore.shared(groupID: AppGroup.id)
    private let mac = MacPowerSource()
    private let bluetooth = BluetoothPoller()
    /// nil until the first Bluetooth poll finishes, so stored rows aren't wiped at launch.
    private var btReadings: [DeviceReading]?
    private var wakeObserver: NSObjectProtocol?
    private let phoneScanner = PhoneFileScanner()
    /// nil until the first iCloud scan, so stored phone rows aren't wiped at launch.
    private var phoneReadings: [DeviceReading]?
    private var pendingPhoneIDs: Set<String> = []
    private var phoneScanInFlight = false
    private let scanQueue = DispatchQueue(label: "DeviceBatteries.phonescan", qos: .utility)
    private var phoneTimer: Timer?

    init() {
        readings = store?.load() ?? []
        order = orderStore?.load() ?? []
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
                    self?.scanPhones()
                    // Bluetooth can take a few seconds to come back after sleep.
                    try? await Task.sleep(for: .seconds(10))
                    self?.bluetooth.pollNow()
                }
            }
        phoneTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.scanPhones() }
        }
        scanPhones()
    }

    /// File IO (iCloud) runs off the main thread; one scan at a time.
    func scanPhones() {
        guard !phoneScanInFlight else { return }
        phoneScanInFlight = true
        let scanner = phoneScanner
        scanQueue.async { [weak self] in
            let result = scanner.scan()
            Task { @MainActor in
                guard let self else { return }
                self.phoneScanInFlight = false
                self.phoneReadings = result.readings
                self.pendingPhoneIDs = result.pendingIDs
                if !result.pendingIDs.isEmpty {
                    log.notice("phone files not readable yet (iCloud/corrupt): \(result.pendingIDs.sorted().joined(separator: ", "), privacy: .public)")
                }
                self.refresh()
            }
        }
    }

    func refresh() {
        let now = Date()
        let merged = mergeReadings(previous: store?.load() ?? readings, mac: mac.current(now: now),
                                   bluetooth: btReadings, files: phoneReadings,
                                   pendingFileIDs: pendingPhoneIDs, now: now)
        readings = merged
        let result = (try? store?.save(merged)) ?? .unchanged
        let summary = merged.map { "\($0.name)=\($0.level)%\($0.isCharging == true ? "+" : "")\($0.subLevels.map { " \($0.label)\($0.level)" }.joined()) @\(ageText($0, now: now))" }.joined(separator: ", ")
        log.info("refresh result=\(String(describing: result), privacy: .public) \(summary, privacy: .public)")
        // Heartbeat writes only refresh timestamps; the widget's 15-min timeline reads them without a reload.
        if result == .changed {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Every battery in the user's order.
    var items: [DisplayItem] { DisplayOrder.apply(order, to: displayItems(readings)) }

    func move(_ id: String, to index: Int) {
        let new = DisplayOrder.moving(id, to: index, visible: items.map(\.id), saved: order)
        guard new != order else { return }
        do {
            try orderStore?.save(new)
            order = new
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            log.error("saving order failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    var menuSymbol: String {
        guard let low = readings.filter({ !isStale($0, now: Date()) }).map(\.level).min() else { return "battery.100percent" }
        switch low {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}
