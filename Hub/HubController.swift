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

    /// Power details of this Mac; nil without a battery.
    @Published private(set) var macPower: MacPowerStatus?
    @Published var iconShowsPercentage = UserDefaults.standard.bool(forKey: "iconShowsPercentage") {
        didSet { UserDefaults.standard.set(iconShowsPercentage, forKey: "iconShowsPercentage") }
    }
    @Published var energyModeDisplay = EnergyModeDisplay(rawValue: UserDefaults.standard.string(forKey: "energyModeDisplay") ?? "") ?? .always {
        didSet { UserDefaults.standard.set(energyModeDisplay.rawValue, forKey: "energyModeDisplay") }
    }
    @Published var lowBatteryLimit = LowBatteryLimit(saved: UserDefaults.standard.object(forKey: "lowBatteryLimit") as? Int) {
        didSet {
            UserDefaults.standard.set(lowBatteryLimit.rawValue, forKey: "lowBatteryLimit")
            if lowBatteryLimit != .off { reminders.requestPermission() }
            refresh()
        }
    }
    @Published var remindsWhenFull = UserDefaults.standard.object(forKey: "remindsWhenFull") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(remindsWhenFull, forKey: "remindsWhenFull")
            if remindsWhenFull { reminders.requestPermission() }
            refresh()
        }
    }
    let reminders = ReminderCenter()
    @Published var batteryCheck = BatteryCheck(saved: UserDefaults.standard.object(forKey: batteryCheckKey) as? Int) {
        didSet {
            UserDefaults.standard.set(batteryCheck.rawValue, forKey: Self.batteryCheckKey)
            wifi.batteryCheck = batteryCheck
            bluetooth.setInterval(batteryCheck.interval)
        }
    }
    private static let batteryCheckKey = "batteryCheckSeconds"
    @Published var lowPowerCheck = LowPowerCheck(saved: UserDefaults.standard.object(forKey: lowPowerCheckKey) as? Int) {
        didSet {
            UserDefaults.standard.set(lowPowerCheck.rawValue, forKey: Self.lowPowerCheckKey)
            wifi.lowPowerCheck = lowPowerCheck
        }
    }
    private static let lowPowerCheckKey = "lowPowerCheckMinutes"

    private let store = ReadingsStore.sharedURL(groupID: AppGroup.id).map(ReadingsStore.init)
    private let orderStore = DisplayOrderStore.shared(groupID: AppGroup.id)
    private let mac = MacPowerSource()
    private let bluetooth = BluetoothPoller()
    /// nil until the first Bluetooth poll finishes, so stored rows aren't wiped at launch.
    private var btReadings: [DeviceReading]?
    private let wifi = WiFiDevicePoller()
    /// Latest Wi-Fi reading per id since launch.
    private var wifiReadings: [String: DeviceReading] = [:]
    private var wakeObserver: NSObjectProtocol?
    private var lowPowerObserver: NSObjectProtocol?

    init() {
        readings = store?.load() ?? []
        order = orderStore?.load() ?? []
        if lowBatteryLimit != .off || remindsWhenFull { reminders.requestPermission() }
        mac.observe { [weak self] in Task { @MainActor in self?.refresh() } }
        bluetooth.start(interval: batteryCheck.interval) { [weak self] rs in
            Task { @MainActor in
                self?.btReadings = rs
                self?.refresh()
            }
        }
        wifi.batteryCheck = batteryCheck
        wifi.lowPowerCheck = lowPowerCheck
        wifi.start(stored: readings) { [weak self] rs in
            Task { @MainActor in
                guard let self else { return }
                for r in rs { self.wifiReadings[r.id] = r }
                self.refresh()
            }
        }
        lowPowerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    // Bluetooth and Wi-Fi can take a few seconds to come back after sleep.
                    try? await Task.sleep(for: .seconds(10))
                    self?.pollNow()
                }
            }
    }

    /// Asks every source for a new reading (the panel's refresh button).
    func pollNow() {
        bluetooth.pollNow()
        wifi.pollNow()
        refresh()
    }

    func refresh() {
        let now = Date()
        let merged = mergeReadings(previous: store?.load() ?? readings, mac: mac.current(now: now),
                                   bluetooth: btReadings, wifi: Array(wifiReadings.values), now: now)
        readings = merged
        if macPower != mac.status { macPower = mac.status }
        reminders.check(items, limit: lowBatteryLimit, remindsWhenFull: remindsWhenFull, now: now)
        let result = (try? store?.save(merged)) ?? .unchanged
        let summary = merged.map { "\($0.name)=\($0.level)%\($0.isCharging == true ? "+" : "")\($0.isLowPower == true ? " LPM" : "")\($0.subLevels.map { " \($0.label)\($0.level)" }.joined()) @\(ageText($0, now: now))" }.joined(separator: ", ")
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

    /// This Mac's battery; on a Mac without one, the lowest recent reading of any device.
    var menuIcon: NSImage {
        let shown = readings.first { $0.kind == .mac }
            ?? readings.filter { !isStale($0, now: Date()) }.min { $0.level < $1.level }
        let isCharging = shown?.isCharging == true
        return MenuBarIcon.image(level: shown?.level ?? 100, isCharging: isCharging,
                                 isPluggedIn: isCharging || (shown?.kind == .mac && macPower?.isPluggedIn == true),
                                 isLowPower: shown?.isLowPower == true, showsPercentage: iconShowsPercentage && shown != nil)
    }
}
