import SwiftUI
import BatteryCore

/// The pages of the settings.
enum SettingsPage: Int, CaseIterable, SwitcherPage {
    case general, batteries, sound, shortcuts, displays, liveInfo

    var title: String {
        switch self {
        case .general: "General"
        case .batteries: "Batteries"
        case .sound: "Sound"
        case .shortcuts: "Shortcuts"
        case .displays: "Displays"
        case .liveInfo: "Live Info"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .batteries: "battery.75percent"
        case .sound: "speaker.wave.2.fill"
        case .shortcuts: "command"
        case .displays: "sun.max.fill"
        case .liveInfo: "sparkles"
        }
    }
}

/// The settings in the menu bar's design: a title, and the pages below each other.
struct PanelSettings: View {
    @ObservedObject var extras: Extras
    let state: PanelState
    @State var page = SettingsPage.general
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                        .frame(width: 16, height: 16).contentShape(Rectangle())
                }
                .buttonStyle(PanelButtonStyle(shape: .icon))
                .keyboardShortcut(.cancelAction)
                .help("Back")
                .accessibilityLabel("Back")
                Text("Settings").font(.system(size: 15, weight: .semibold))
            }
            .frame(height: 20)
            .padding(.horizontal, 14)

            PageSwitcher(pages: pages, page: $page).padding(.horizontal, 10)

            // Falls back to General when the page was turned off.
            SettingsContent(extras: extras, state: state, page: pages.contains(page) ? page : .general)
        }
        .padding(.top, 10)
        .padding(.bottom, 14)
    }

    private var pages: [SettingsPage] { state.settingsPages(extras) }
}

/// One page of settings, for both designs.
struct SettingsContent: View {
    @ObservedObject var extras: Extras
    let state: PanelState
    let page: SettingsPage
    @AppStorage("showIn") private var place = AppPlace.notch
    @AppStorage("liveInfo") private var showsLiveInfo = true
    @Environment(\.isWide) private var isWide
    /// Brought back when low battery notifications are turned on again.
    @AppStorage("lowBatteryLastLimit") private var lastLimit = LowBatteryLimit.at20.rawValue

    var body: some View {
        PageStack(current: page.rawValue) {
            switch page {
            case .general: general.page(0).transition(fade)
            case .batteries: batteries.page(1).transition(fade)
            case .sound: if let sound = extras.sound { SoundSettings(sound: sound).page(2).transition(fade) }
            case .shortcuts: if let keys = extras.keys { ShortcutsSettings(keys: keys).page(3).transition(fade) }
            case .displays: if let displays = extras.displays { DisplaysSettings(keys: displays.keys).page(4).transition(fade) }
            case .liveInfo: LiveInfoSettings().page(5).transition(fade)
            }
        }
    }

    private var fade: AnyTransition { .opacity.animation(.panelPage) }

    private var general: some View {
        Columns {
            VStack(alignment: .leading, spacing: 12) {
                PanelCard(heading: isWide ? "App" : nil) {
                    ChoiceRow(title: "Show In", symbol: "macbook", color: .blue, selection: $place,
                              choices: AppPlace.allCases, name: \.title)
                    RowDivider()
                    SwitchRow(title: "Open at Login", symbol: "power", color: .gray, isOn: state.$openAtLogin)
                    if place == .notch {
                        RowDivider()
                        SwitchRow(title: "Live Info", symbol: "sparkles", color: .indigo, isOn: $showsLiveInfo)
                            .help("Shows the volume, the song, the timer and more beside the notch. Its own page has a switch for each.")
                    }
                }
                PanelCard(heading: "Screenshots", note: "Opens the Screenshot toolbar. Choose Options → Save To.") {
                    ScreenshotFolderRow()
                }
                // The menu bar's design has it on the main page.
                if isWide { Button("Quit MacExtras", action: state.onQuit).controlSize(.small).padding(.horizontal, 10) }
            }
            PanelCard(heading: "Features", note: state.batteriesOn ? (extras.displays != nil && !extras.hasDisplays ? "Displays shows up while a monitor is connected." : "Turn off what you don't use.")
                      : "Devices aren't checked, and the widget is paused. If you hid the Mac's own battery icon, turn it back on in System Settings.") {
                SwitchRow(title: "Batteries", symbol: "battery.75percent", color: .green, isOn: state.$batteriesOn)
                RowDivider()
                SwitchRow(title: "Sound", symbol: "speaker.wave.2.fill", color: .blue, isOn: $extras.isSoundOn)
                RowDivider()
                SwitchRow(title: "Shortcuts", symbol: "command", color: .purple, isOn: $extras.areShortcutsOn)
                RowDivider()
                SwitchRow(title: "Displays", symbol: "sun.max.fill", color: .orange, isOn: $extras.areDisplaysOn)
                if place == .notch {
                    RowDivider()
                    SwitchRow(title: "Shelf", symbol: "tray.fill", color: .teal, isOn: $extras.isShelfOn)
                        .help("Keeps files you drag onto the notch")
                }
                RowDivider()
                SwitchRow(title: "Keep Awake", symbol: "cup.and.saucer.fill", color: .brown, isOn: $extras.isAwakeOn)
                RowDivider()
                SwitchRow(title: "Timer", symbol: "timer", color: .orange, isOn: $extras.isTimerOn)
                RowDivider()
                SwitchRow(title: "Cleaning", symbol: "bubbles.and.sparkles.fill", color: .cyan, isOn: $extras.isCleaningOn)
                    .help("Blocks the keyboard and trackpad to wipe them")
            }
        }
    }

    private var batteries: some View {
        Columns {
            VStack(alignment: .leading, spacing: 12) {
                if place == .menuBar {
                    PanelCard(heading: "Menu Bar") {
                        SwitchRow(title: "Show Percentage", symbol: "percent", color: .green, isOn: state.$iconShowsPercentage)
                    }
                }
                PanelCard(heading: "Notifications", warning: isBlocked ? "Notifications are turned off for this app." : nil) {
                    SwitchRow(title: "Low Battery", symbol: "battery.25percent", color: .red, isOn: remindsWhenLow)
                    if state.lowBatteryLimit != .off {
                        RowDivider()
                        ChoiceRow(title: "Notify At", symbol: "bell.fill", color: .red, selection: state.$lowBatteryLimit,
                                  choices: LowBatteryLimit.allCases.filter { $0 != .off }, name: \.title)
                    }
                    RowDivider()
                    SwitchRow(title: "Fully Charged", symbol: "battery.100percent.bolt", color: .green, isOn: state.$remindsWhenFull)
                }
                if isBlocked {
                    Button("Open Notification Settings…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                    }
                    .controlSize(.small)
                    .padding(.horizontal, 20)
                }
            }
            PanelCard(heading: "How Often to Check", note: state.lowPowerCheck.note, warning: batteryWarning) {
                ChoiceRow(title: "Battery Levels", symbol: "battery.75percent", color: .green, selection: state.$batteryCheck,
                          choices: BatteryCheck.allCases, name: \.title)
                RowDivider()
                ChoiceRow(title: "Low Power Mode", symbol: "leaf.fill", color: .yellow, selection: state.$lowPowerCheck,
                          choices: LowPowerCheck.allCases, name: \.title)
            }
        }
    }

    private var isBlocked: Bool { state.remindersBlocked && (state.lowBatteryLimit != .off || state.remindsWhenFull) }

    private var remindsWhenLow: Binding<Bool> {
        Binding(get: { state.lowBatteryLimit != .off }, set: { on in
            if !on { lastLimit = state.lowBatteryLimit.rawValue }
            let last = LowBatteryLimit(saved: lastLimit)
            state.lowBatteryLimit = !on ? .off : last == .off ? .at20 : last
        })
    }

    private var batteryWarning: String? {
        if state.batteryCheck.usesMoreBattery { return "Checking this often uses more battery on your iPhone, iPad and Mac." }
        if state.lowPowerCheck.usesMoreBattery { return "Checking this often uses more battery on your iPhone and iPad." }
        return nil
    }
}

private extension LowBatteryLimit {
    var title: String { "\(rawValue)%" }
}

private extension BatteryCheck {
    var title: String {
        switch self {
        case .seconds15: "15 seconds"
        case .seconds30: "30 seconds"
        case .minute: "1 minute"
        case .minutes5: "5 minutes"
        }
    }
}

private extension LowPowerCheck {
    var title: String { self == .off ? "Off" : "\(rawValue) minutes" }

    var note: String {
        self == .off ? "Rings of iPhone, iPad and Watch won't turn yellow, and Apple Pencil won't update."
            : "Low Power Mode and Apple Pencil are read from the device's log, for up to 45 seconds each time."
    }
}
