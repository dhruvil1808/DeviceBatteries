import SwiftUI
import ServiceManagement
import BatteryCore

@main
struct MacExtrasApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @AppStorage("showIn") private var place = AppPlace.notch

    var body: some Scene {
        // Dragging the icon out of the menu bar moves the app to the notch, so it can always be reached.
        MenuBarExtra(isInserted: Binding(get: { place == .menuBar }, set: { if !$0, place == .menuBar { place = .notch } })) {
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
    private var liveInfo: LiveInfo?
    private var placeObserver: NSKeyValueObservation?

    override init() {
        AppPlace.chooseFirst()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let folder = DocPictures.folder {
            Task {
                await DocPictures.render(hub: hub, extras: extras, to: folder)
                await DocPictures.renderEars(to: folder)
                NSApp.terminate(nil)
            }
            return
        }
        updatePlace()
        // New users wouldn't know where to click.
        if !UserDefaults.standard.bool(forKey: "welcomed") { island?.open() }
        placeObserver = UserDefaults.standard.observe(\.showIn) { [weak self] _, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let wasInMenuBar = self.island == nil
                self.updatePlace()
                if wasInMenuBar { self.island?.open() }   // shows where it went
            }
        }
    }

    /// Without the app there'd be no way to see that they're muted.
    func applicationWillTerminate(_ notification: Notification) { extras.microphone.set(false) }

    private func updatePlace() {
        if UserDefaults.standard.showIn == AppPlace.menuBar.rawValue {
            liveInfo?.stop()
            liveInfo = nil
            island?.remove()
            island = nil
        } else if island == nil {
            // Taking the icon away leaves its open panel behind.
            for window in NSApp.windows where NSStringFromClass(type(of: window)).contains("MenuBarExtra") { window.orderOut(nil) }
            island = IslandController { PanelHost(hub: self.hub, reminders: self.hub.reminders, extras: self.extras, island: $0) }
            island?.shelf = { [extras] in UserDefaults.standard.bool(forKey: "welcomed") ? extras.shelf : nil }
            liveInfo = island.map { LiveInfo(hub: hub, extras: extras, model: $0.model) }
        }
    }
}

private struct MenuBarLabel: View {
    @ObservedObject var hub: HubController
    @ObservedObject var extras: Extras
    var body: some View {
        MicrophoneIcon(microphone: extras.microphone) {
            if let keys = extras.keys {
                CutIcon(keys: keys, icon: hub.menuIcon)
            } else {
                Image(nsImage: hub.menuIcon)
            }
        }
    }
}

/// A crossed-out microphone instead of the battery while it's muted.
private struct MicrophoneIcon<Icon: View>: View {
    @ObservedObject var microphone: MicrophoneMute
    @ViewBuilder let icon: Icon
    var body: some View {
        if microphone.isMuted { Image(systemName: "mic.slash.fill").accessibilityLabel("Microphone muted") } else { icon }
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

/// Fills in either design of the panel.
struct PanelHost: View {
    @ObservedObject var hub: HubController
    @ObservedObject var reminders: ReminderCenter
    let extras: Extras
    /// nil in the menu bar.
    var island: IslandModel?
    /// For pictures: the page to show, and the notch's size to draw the notch's design without one.
    var page = PanelPage.home
    var notch: CGSize?
    var showsPlayer = false
    var settings: SettingsPage?
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        // TimelineView keeps the "x min ago" captions current while the panel is open.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let state = state(now: context.date)
            if let notch = island?.closedSize ?? notch {
                NotchPanel(extras: extras, state: state, notch: notch, page: island?.opensPage ?? page, showsPlayer: island?.opensPlayer ?? showsPlayer,
                           settings: settings)
            } else {
                HubPanel(extras: extras, state: state, page: page)
            }
        }
        .task { await reminders.updatePermission() }
        .onChange(of: openAtLogin) { _, on in
            do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
            catch { openAtLogin = SMAppService.mainApp.status == .enabled }
        }
    }

    private func state(now: Date) -> PanelState {
        PanelState(batteriesOn: $hub.isOn, items: hub.items, now: now, timeLeft: hub.timeLeft?.text, macHealth: hub.macHealth, openAtLogin: $openAtLogin,
                   iconShowsPercentage: $hub.iconShowsPercentage,
                   lowBatteryLimit: $hub.lowBatteryLimit, remindsWhenFull: $hub.remindsWhenFull,
                   remindersBlocked: reminders.isBlocked,
                   batteryCheck: $hub.batteryCheck, lowPowerCheck: $hub.lowPowerCheck,
                   onRefresh: { hub.pollNow() },
                   onMove: { hub.move($0, to: $1) },
                   onQuit: { NSApplication.shared.terminate(nil) })
    }
}
