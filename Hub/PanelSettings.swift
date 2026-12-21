import SwiftUI
import BatteryCore

/// The panel's settings page.
struct PanelSettings: View {
    @Binding var openAtLogin: Bool
    @Binding var iconShowsPercentage: Bool
    @Binding var energyModeDisplay: EnergyModeDisplay
    @Binding var lowBatteryLimit: LowBatteryLimit
    @Binding var remindsWhenFull: Bool
    let remindersBlocked: Bool
    @Binding var batteryCheck: BatteryCheck
    @Binding var lowPowerCheck: LowPowerCheck
    let onBack: () -> Void
    /// Brought back when low battery notifications are turned on again.
    @AppStorage("lowBatteryLastLimit") private var lastLimit = LowBatteryLimit.at20.rawValue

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

            PanelCard {
                SwitchRow(title: "Open at Login", symbol: "power", color: .gray, isOn: $openAtLogin)
                RowDivider()
                SwitchRow(title: "Show Percentage", symbol: "percent", color: .green, isOn: $iconShowsPercentage)
                RowDivider()
                ChoiceRow(title: "Show Energy Mode", symbol: "bolt.fill", color: .orange, selection: $energyModeDisplay,
                          choices: EnergyModeDisplay.allCases, name: \.title)
            }

            PanelCard(heading: "Notifications", warning: isBlocked ? "Notifications are turned off for this app." : nil) {
                SwitchRow(title: "Low Battery", symbol: "battery.25percent", color: .red, isOn: remindsWhenLow)
                if lowBatteryLimit != .off {
                    RowDivider()
                    ChoiceRow(title: "Notify At", symbol: "bell.fill", color: .red, selection: $lowBatteryLimit,
                              choices: LowBatteryLimit.allCases.filter { $0 != .off }, name: \.title)
                }
                RowDivider()
                SwitchRow(title: "Fully Charged", symbol: "battery.100percent.bolt", color: .green, isOn: $remindsWhenFull)
            }
            if isBlocked {
                Button("Open Notification Settings…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                }
                .controlSize(.small)
                .padding(.horizontal, 20)
            }

            PanelCard(heading: "How Often to Check", note: lowPowerCheck.note, warning: batteryWarning) {
                ChoiceRow(title: "Battery Levels", symbol: "battery.75percent", color: .green, selection: $batteryCheck,
                          choices: BatteryCheck.allCases, name: \.title)
                RowDivider()
                ChoiceRow(title: "Low Power Mode", symbol: "leaf.fill", color: .yellow, selection: $lowPowerCheck,
                          choices: LowPowerCheck.allCases, name: \.title)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 14)
    }

    private var isBlocked: Bool { remindersBlocked && (lowBatteryLimit != .off || remindsWhenFull) }

    private var remindsWhenLow: Binding<Bool> {
        Binding(get: { lowBatteryLimit != .off }, set: { on in
            if !on { lastLimit = lowBatteryLimit.rawValue }
            let last = LowBatteryLimit(saved: lastLimit)
            lowBatteryLimit = !on ? .off : last == .off ? .at20 : last
        })
    }

    private var batteryWarning: String? {
        if batteryCheck.usesMoreBattery { return "Checking this often uses more battery on your iPhone, iPad and Mac." }
        if lowPowerCheck.usesMoreBattery { return "Checking this often uses more battery on your iPhone and iPad." }
        return nil
    }
}

private extension EnergyModeDisplay {
    var title: String { self == .always ? "Always" : "When Active" }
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
