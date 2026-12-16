import SwiftUI
import ServiceManagement
import BatteryCore

@main
struct HubApp: App {
    @StateObject private var hub = HubController()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(hub: hub)
        } label: {
            Image(systemName: hub.menuSymbol)
        }
    }
}

struct MenuContent: View {
    @ObservedObject var hub: HubController
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        if hub.readings.isEmpty {
            Text("No batteries found yet")
        }
        ForEach(hub.readings) { r in
            Text(line(for: r))
        }
        Divider()
        Button("Refresh Now") { hub.scanPhones() }
        Toggle("Open at Login", isOn: $openAtLogin)
            .onChange(of: openAtLogin) { _, on in
                do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
                catch { openAtLogin = SMAppService.mainApp.status == .enabled }
            }
        Button("Quit Batteries Hub") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func line(for r: DeviceReading) -> String {
        var s = "\(r.name) — \(r.level)%"
        if r.isCharging == true { s += " ⚡︎" }
        if !r.subLevels.isEmpty { s += " (" + r.subLevels.map { "\($0.label) \($0.level)%" }.joined(separator: " · ") + ")" }
        return s + " · " + ageText(r, now: Date())
    }
}
