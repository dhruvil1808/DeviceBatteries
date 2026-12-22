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

    /// The batteries part of the app. While off, no device is checked and the widget says so.
    @Published var isOn = UserDefaults.standard.object(forKey: "batteriesOn") as? Bool ?? true {
        didSet {
            guard isOn != oldValue else { return }
            UserDefaults.standard.set(isOn, forKey: "batteriesOn")
            do { try batterySwitch?.set(isOn) } catch {
                log.error("saving the batteries switch failed: \(error.localizedDescription, privacy: .public)")
            }
            if isOn { start(); readHealth() } else { stop() }
            log.info("batteries turned \(self.isOn ? "on" : "off", privacy: .public)")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
    @Published private(set) var isPluggedIn = false
    /// The Mac battery's health, as System Settings shows it; nil without a battery, or until it's read.
    @Published private(set) var macHealth: BatteryHealth?
    private var healthTimer: Timer?
    @Published private(set) var timeLeft: TimeLeft?
    @Published var iconShowsPercentage = UserDefaults.standard.bool(forKey: "iconShowsPercentage") {
        didSet { UserDefaults.standard.set(iconShowsPercentage, forKey: "iconShowsPercentage") }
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
    private let batterySwitch = BatterySwitch.shared(groupID: AppGroup.id)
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
        if Demo.isOn { readings = Demo.batteries(); macHealth = Demo.health; return }
        readings = store?.load() ?? []
        order = orderStore?.load() ?? []
        try? batterySwitch?.set(isOn)
        mac.observe { [weak self] in Task { @MainActor in self?.refresh() } }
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
        if isOn { start() }
        readHealth()
        // It changes over weeks; a few times a day is plenty.
        healthTimer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.readHealth() }
        }
    }

    /// system_profiler takes a moment, so it runs in the background.
    private func readHealth() {
        guard isOn else { return }   // the batteries are turned off
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
            p.arguments = ["SPPowerDataType", "-json"]
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            let health = BatteryHealth.parse(data)
            DispatchQueue.main.async { if self?.macHealth != health { self?.macHealth = health } }
        }
    }

    private func start() {
        if lowBatteryLimit != .off || remindsWhenFull { reminders.requestPermission() }
        bluetooth.start(interval: batteryCheck.interval) { [weak self] rs in
            Task { @MainActor in
                guard let self, self.isOn else { return }   // turned off meanwhile
                self.btReadings = rs
                self.refresh()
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
        refresh()
    }

    private func stop() {
        bluetooth.stop()
        wifi.stop()
        btReadings = nil   // turned on again later, an old list would look current
    }

    /// Asks every source for a new reading (the panel's refresh button).
    func pollNow() {
        guard isOn, !Demo.isOn else { return }
        bluetooth.pollNow()
        wifi.pollNow()
        refresh()
    }

    /// When headphones connect; the other devices keep to their schedule.
    func pollBluetooth() {
        if isOn { bluetooth.pollNow() }
    }

    func refresh() {
        guard isOn, !Demo.isOn else { return }
        let now = Date()
        let merged = mergeReadings(previous: store?.load() ?? readings, mac: mac.current(now: now),
                                   bluetooth: btReadings, wifi: Array(wifiReadings.values), now: now)
        readings = merged
        if isPluggedIn != mac.isPluggedIn { isPluggedIn = mac.isPluggedIn }
        if timeLeft != mac.timeLeft { timeLeft = mac.timeLeft }
        reminders.check(items, limit: lowBatteryLimit, remindsWhenFull: remindsWhenFull, now: now)
        let result = (try? store?.save(merged)) ?? .unchanged
        // Kinds, not names: names are often people's.
        let summary = merged.map { "\($0.kind.rawValue)=\($0.level)%\($0.isCharging == true ? "+" : "")\($0.isLowPower == true ? " LPM" : "")\($0.subLevels.map { " \($0.label)\($0.level)" }.joined()) @\(ageText($0, now: now))" }.joined(separator: ", ")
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
        if Demo.isOn { order = new; return }
        do {
            try orderStore?.save(new)
            order = new
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            log.error("saving order failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// This Mac's battery; on a Mac without one, the lowest recent reading of any device. A plain icon while batteries are off.
    var menuIcon: NSImage {
        if !isOn, let icon = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "MacExtras") { return icon }
        let shown = readings.first { $0.kind == .mac }
            ?? readings.filter { !isStale($0, now: Date()) }.min { $0.level < $1.level }
        let isCharging = shown?.isCharging == true
        return MenuBarIcon.image(level: shown?.level ?? 100, isCharging: isCharging,
                                 isPluggedIn: isCharging || (shown?.kind == .mac && isPluggedIn),
                                 isLowPower: shown?.isLowPower == true, showsPercentage: iconShowsPercentage && shown != nil)
    }
}
