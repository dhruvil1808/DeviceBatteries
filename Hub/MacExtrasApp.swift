import SwiftUI
import ServiceManagement
import BatteryCore

@main
struct MacExtrasApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    /// The app is always reachable through the island, so the icon can go.
    @AppStorage("showsMenuBarIcon") private var showsMenuBarIcon = true

    var body: some Scene {
        MenuBarExtra(isInserted: $showsMenuBarIcon) {
            PanelHost(hub: delegate.hub, reminders: delegate.hub.reminders, extras: delegate.extras)
        } label: {
            MenuBarLabel(hub: delegate.hub, extras: delegate.extras)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let hub = HubController()
    let extras = Extras()
    private var island: IslandController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        island = IslandController(panel: PanelHost(hub: hub, reminders: hub.reminders, extras: extras))
        // New users wouldn't know where to click.
        if !UserDefaults.standard.bool(forKey: "welcomed") { island?.open() }
    }
}

private struct MenuBarLabel: View {
    @ObservedObject var hub: HubController
    @ObservedObject var extras: Extras
    var body: some View {
        if let keys = extras.keys {
            CutIcon(keys: keys, icon: hub.menuIcon)
        } else {
            Image(nsImage: hub.menuIcon)
        }
    }
}

/// Scissors instead of the battery while cut files wait to be pasted.
private struct CutIcon: View {
    @ObservedObject var keys: KeyListener
    let icon: NSImage
    var body: some View {
        if keys.cutFileCount > 0 { Image(systemName: "scissors") } else { Image(nsImage: icon) }
    }
}

struct PanelHost: View {
    @ObservedObject var hub: HubController
    @ObservedObject var reminders: ReminderCenter
    @ObservedObject var extras: Extras
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        // TimelineView keeps the "x min ago" captions current while the panel is open.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            HubPanel(extras: extras, batteriesOn: $hub.isOn, items: hub.items, now: context.date, openAtLogin: $openAtLogin,
                     iconShowsPercentage: $hub.iconShowsPercentage,
                     lowBatteryLimit: $hub.lowBatteryLimit, remindsWhenFull: $hub.remindsWhenFull,
                     remindersBlocked: reminders.isBlocked,
                     batteryCheck: $hub.batteryCheck, lowPowerCheck: $hub.lowPowerCheck,
                     onRefresh: { hub.pollNow() },
                     onMove: { hub.move($0, to: $1) },
                     onQuit: { NSApplication.shared.terminate(nil) })
        }
        .task { await reminders.updatePermission() }
        .onChange(of: openAtLogin) { _, on in
            do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
            catch { openAtLogin = SMAppService.mainApp.status == .enabled }
        }
    }
}
