import SwiftUI
import ServiceManagement
import BatteryCore

@main
struct HubApp: App {
    @StateObject private var hub = HubController()

    var body: some Scene {
        MenuBarExtra {
            PanelHost(hub: hub, reminders: hub.reminders)
        } label: {
            Image(nsImage: hub.menuIcon)
        }
        .menuBarExtraStyle(.window)
    }
}

struct PanelHost: View {
    @ObservedObject var hub: HubController
    @ObservedObject var reminders: ReminderCenter
    @StateObject private var energy = EnergyMonitor()
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        // TimelineView keeps the "x min ago" captions current while the panel is open.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            HubPanel(items: hub.items, now: context.date, openAtLogin: $openAtLogin,
                     macPower: hub.macPower, energyApps: energy.apps, iconShowsPercentage: $hub.iconShowsPercentage,
                     energyModeDisplay: $hub.energyModeDisplay,
                     lowBatteryLimit: $hub.lowBatteryLimit, remindsWhenFull: $hub.remindsWhenFull,
                     remindersBlocked: reminders.isBlocked,
                     batteryCheck: $hub.batteryCheck, lowPowerCheck: $hub.lowPowerCheck,
                     measureEnergy: { await energy.run() },
                     onSetLowPower: LowPowerSwitch.set,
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
