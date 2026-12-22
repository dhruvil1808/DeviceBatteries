import SwiftUI
import BatteryCore
import ExtrasCore

/// What both designs of the panel show and change.
@MainActor
struct PanelState {
    @Binding var batteriesOn: Bool
    let items: [DisplayItem]
    let now: Date
    /// "5h left", for the Mac's own battery.
    let timeLeft: String?
    /// The Mac battery's health.
    var macHealth: BatteryHealth? = nil
    @Binding var openAtLogin: Bool
    @Binding var iconShowsPercentage: Bool
    @Binding var lowBatteryLimit: LowBatteryLimit
    @Binding var remindsWhenFull: Bool
    /// Notifications are turned off for this app in System Settings.
    let remindersBlocked: Bool
    @Binding var batteryCheck: BatteryCheck
    @Binding var lowPowerCheck: LowPowerCheck
    let onRefresh: () -> Void
    let onMove: (_ id: String, _ index: Int) -> Void
    let onQuit: () -> Void

    func pages(_ extras: Extras) -> [PanelPage] {
        let pages = PanelPage.allCases.filter {
            switch $0 {
            case .home: true
            case .batteries: batteriesOn
            case .sound: extras.sound != nil
            case .displays: extras.displays != nil && extras.hasDisplays
            case .shelf: extras.shelf != nil && UserDefaults.standard.showIn != AppPlace.menuBar.rawValue
            }
        }
        // With a single part there's nothing to put together.
        return pages.count > 2 ? pages : Array(pages.dropFirst())
    }

    /// What Home can show, with the features that are turned on.
    func homeParts(_ extras: Extras) -> [HomePart] {
        HomePart.allCases.filter {
            switch $0 {
            case .batteries: batteriesOn
            case .sound, .speakers, .input: extras.sound != nil
            case .displays: extras.displays != nil && extras.hasDisplays
            case .shelf: pages(extras).contains(.shelf)
            case .microphone: extras.sound != nil || extras.keys != nil   // muting belongs to these two
            case .awake: extras.isAwakeOn
            case .timer: extras.isTimerOn
            case .cleaning: extras.isCleaningOn
            }
        }
    }

    func settingsPages(_ extras: Extras) -> [SettingsPage] {
        SettingsPage.allCases.filter {
            switch $0 {
            case .general: true
            case .batteries: batteriesOn
            case .sound: extras.sound != nil
            case .shortcuts: extras.keys != nil
            case .displays: extras.displays != nil
            case .liveInfo: UserDefaults.standard.showIn != AppPlace.menuBar.rawValue   // only the notch has it
            }
        }
    }
}

extension EnvironmentValues {
    /// The notch's design, which is wide and short.
    @Entry var isWide = false
}

/// Side by side when there's room, otherwise below each other.
struct Columns<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isWide) private var isWide

    var body: some View {
        let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 0)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
        layout { content.frame(maxWidth: .infinity, alignment: .topLeading) }
    }
}

/// On the gear while shortcuts are turned on but macOS hasn't allowed them.
struct PermissionDot: View {
    @ObservedObject var keys: KeyListener
    var body: some View {
        if !keys.isAllowed {
            Circle().fill(.orange).frame(width: 6, height: 6).offset(x: 2, y: -2)
                .allowsHitTesting(false).accessibilityLabel("Shortcuts need your permission")
        }
    }
}

/// When every page is turned off.
struct NothingOn: View {
    let hasShortcuts: Bool
    let onChoose: () -> Void
    var body: some View {
        VStack(spacing: 10) {
            Text(hasShortcuts ? "Only shortcuts are turned on" : "Everything is turned off")
                .font(.system(size: 12)).foregroundStyle(.secondary)
            Button("Choose Features…", action: onChoose).controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}
