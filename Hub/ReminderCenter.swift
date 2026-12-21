import AppKit
import BatteryCore
import UserNotifications
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DeviceBatteries", category: "reminders")

/// Shows low battery reminders as macOS notifications.
@MainActor
final class ReminderCenter: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    /// The user turned notifications off for this app.
    @Published private(set) var isBlocked = false
    /// nil until macOS has answered.
    private var permission: UNAuthorizationStatus?
    /// macOS already reports "denied" while its question is still on screen.
    private var isAsking = false
    private var reminder = LowBatteryReminder(
        reminded: Set(UserDefaults.standard.stringArray(forKey: remindedKey) ?? []))
    private static let remindedKey = "lowBatteryReminded"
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

    func check(_ items: [DisplayItem], limit: LowBatteryLimit, now: Date) {
        // Without permission a reminder would be lost, so leave it due. Look again in case it was just given.
        guard permission == .authorized else {
            if limit != .off { Task { await updatePermission() } }
            return
        }
        let before = reminder.reminded
        for item in reminder.due(items, limit: limit, now: now) {
            let content = UNMutableNotificationContent()
            content.title = "\(item.fullName) battery is low"
            content.body = "\(item.level)% left. Charge it soon."
            content.sound = .default
            // The same id replaces an earlier reminder for this battery.
            center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: nil)) { error in
                log.info("reminder \(error == nil ? "sent" : "failed", privacy: .public)")
            }
        }
        if reminder.reminded != before {
            UserDefaults.standard.set(Array(reminder.reminded), forKey: Self.remindedKey)
        }
    }

    /// Also show reminders while the panel is open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
