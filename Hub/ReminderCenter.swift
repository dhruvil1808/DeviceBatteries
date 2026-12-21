import AppKit
import BatteryCore
import UserNotifications
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DeviceBatteries", category: "reminders")

/// Shows low and full battery reminders as macOS notifications.
@MainActor
final class ReminderCenter: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    /// The user turned notifications off for this app.
    @Published private(set) var isBlocked = false
    /// nil until macOS has answered.
    private var permission: UNAuthorizationStatus?
    /// macOS already reports "denied" while its question is still on screen.
    private var isAsking = false
    /// Also told about each reminder; the notch shows them.
    var onRemind: ((_ item: DisplayItem, _ isFull: Bool) -> Void)?
    private var reminder = LowBatteryReminder(
        reminded: Set(UserDefaults.standard.stringArray(forKey: remindedKey) ?? []))
    private static let remindedKey = "lowBatteryReminded"
    private var fullReminder = FullBatteryReminder(
        charging: Set(UserDefaults.standard.stringArray(forKey: chargingKey) ?? []))
    private static let chargingKey = "fullBatteryCharging"
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    /// Asks the first time only; macOS remembers the answer.
    func requestPermission() {
        Task {
            isAsking = true
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            isAsking = false
            await updatePermission()
        }
    }

    func updatePermission() async {
        let status = await center.notificationSettings().authorizationStatus
        let blocked = status == .denied && !isAsking
        if blocked != isBlocked { isBlocked = blocked }
        guard status != permission else { return }
        permission = status
        log.info("permission \(status.rawValue, privacy: .public)")
    }

    func check(_ items: [DisplayItem], limit: LowBatteryLimit, remindsWhenFull: Bool, now: Date) {
        // Without permission a reminder would be lost, so leave it due. Look again in case it was just given.
        if permission != .authorized, limit != .off || remindsWhenFull { Task { await updatePermission() } }
        guard permission == .authorized || (permission == .denied && !isAsking && onRemind != nil) else { return }
        let before = (reminder.reminded, fullReminder.charging)
        for item in reminder.due(items, limit: limit, now: now) {
            send(id: item.id, title: "\(item.fullName) battery is low", body: item.reminderText)
            onRemind?(item, false)
        }
        if remindsWhenFull {
            for item in fullReminder.due(items, now: now) {
                send(id: item.id, title: "\(item.fullName) battery is full", body: "You can take it off the charger.")
                onRemind?(item, true)
            }
        } else {
            fullReminder = FullBatteryReminder()
        }
        if reminder.reminded != before.0 {
            UserDefaults.standard.set(Array(reminder.reminded), forKey: Self.remindedKey)
        }
        if fullReminder.charging != before.1 {
            UserDefaults.standard.set(Array(fullReminder.charging), forKey: Self.chargingKey)
        }
    }

    /// The same id replaces an earlier reminder for this battery.
    private func send(id: String, title: String, body: String) {
        guard permission == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil)) { error in
            log.info("reminder \(error == nil ? "sent" : "failed", privacy: .public)")
        }
    }

    /// Also show reminders while the panel is open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
