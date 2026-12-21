import SwiftUI
import BatteryCore

/// The menu bar panel. Two pages: every device in the user's order, and what macOS's own battery menu shows.
struct HubPanel: View {
    let items: [DisplayItem]
    let now: Date
    @Binding var openAtLogin: Bool
    let macPower: MacPowerStatus?
    /// nil while measuring.
    let energyApps: [EnergyApp]?
    @Binding var iconShowsPercentage: Bool
    @Binding var energyModeDisplay: EnergyModeDisplay
    @Binding var lowBatteryLimit: LowBatteryLimit
    /// Notifications are turned off for this app in System Settings.
    let remindersBlocked: Bool
    @Binding var batteryCheck: BatteryCheck
    @Binding var lowPowerCheck: LowPowerCheck
    /// Runs while the This Mac page is showing.
    let measureEnergy: () async -> Void
    let onSetLowPower: (Bool) -> Void
    let onRefresh: () -> Void
    let onMove: (_ id: String, _ index: Int) -> Void
    let onQuit: () -> Void
    private enum Page { case batteries, mac }
    @State private var page = Page.batteries
    @State private var showingSettings = false
    @State private var reordering = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PageStack(current: showingSettings ? 1 : 0) {
            if showingSettings {
                VStack(alignment: .leading, spacing: 0) { settings }
                    .page(1)
                    .transition(slide(from: 290))
            } else {
                VStack(alignment: .leading, spacing: 0) { main }
                    .page(0)
                    .transition(slide(from: -90))
            }
        }
        .frame(width: 290)
        .clipped()
        .onDisappear {
            page = .batteries
            showingSettings = false
            reordering = false
        }
    }

    /// Settings slide in over the main page, which moves aside a little, like in System Settings.
    private func slide(from x: CGFloat) -> AnyTransition {
        let transition: AnyTransition = reduceMotion ? .opacity : .slide(x: x).combined(with: .opacity)
        return transition.animation(.panelPage)
    }

    @ViewBuilder private var main: some View {
        header
        PageStack(current: page == .mac ? 1 : 0) {
            if page == .mac, let macPower {
                VStack(alignment: .leading, spacing: 0) { macPage(macPower) }.page(1).transition(.opacity.animation(.panelPage))
            } else {
                VStack(alignment: .leading, spacing: 0) { batteries }.page(0).transition(.opacity.animation(.panelPage))
            }
        }
        Divider().padding(.top, page == .mac && macPower != nil ? 0 : 10)
        menuButton("Quit Batteries Hub", action: onQuit).keyboardShortcut("q")
    }

    private var header: some View {
        HStack(spacing: 10) {
            if macPower == nil || reordering {
                Text("Batteries").font(.system(size: 13, weight: .semibold))
            } else {
                Picker("Page", selection: $page) {
                    Text("Batteries").tag(Page.batteries)
                    Text("This Mac").tag(Page.mac)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .fixedSize()
            }
            Spacer()
            if reordering {
                Button("Done") { reordering = false }
                    .font(.system(size: 12, weight: .medium))
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.defaultAction)
            } else {
                if page == .batteries {
                    if items.count > 1 {
                        headerButton("arrow.up.arrow.down", "Change order") { reordering = true }
                    }
                    headerButton("arrow.clockwise", "Refresh now", action: onRefresh)
                }
                headerButton("gearshape", "Settings") { showingSettings = true }
                    .keyboardShortcut(",")
            }
        }
        .frame(height: 20)
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var batteries: some View {
        if items.isEmpty {
            Text("No batteries found yet")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 20)
        } else {
            ReorderableBatteryList(items: items, now: now, isEnabled: reordering, onMove: onMove)
                .padding(.horizontal, 6)
            if reordering {
                Text("Drag to reorder. Widgets show the top \(WidgetCapacity.medium) or \(WidgetCapacity.large).")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.top, 6)
                    .transition(.opacity.animation(.panelPage))
            }
        }
    }

    /// What macOS's own battery menu shows, for people who hide it.
    @ViewBuilder private func macPage(_ power: MacPowerStatus) -> some View {
        let isLowPower = items.contains { $0.reading.kind == .mac && $0.reading.isLowPower == true }
        Divider()

        VStack(alignment: .leading, spacing: 3) {
            ForEach(power.lines, id: \.self) { Text($0) }
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)

        if energyModeDisplay.isShown(isLowPower: isLowPower) {
            // Shows the real state: it only moves once macOS has made the change.
            switchRow("Low Power Mode", isOn: Binding(get: { isLowPower }, set: onSetLowPower))
                .help("macOS asks for an administrator to change this")
                .padding(.horizontal, 14)
                .padding(.bottom, 9)
        }

        Divider()

        VStack(alignment: .leading, spacing: 6) {
            Text(energyApps?.isEmpty == true ? "No Apps Using Significant Energy" : "Using Significant Energy")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            if let energyApps {
                ForEach(energyApps.prefix(5)) { app in
                    HStack(spacing: 6) {
                        Image(nsImage: app.icon).resizable().frame(width: 16, height: 16)
                        Text(app.name).font(.system(size: 13)).lineLimit(1)
                    }
                }
            } else {
                Text("Checking…").font(.system(size: 13)).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .task { await measureEnergy() }

        Divider()
        menuButton("Battery Settings…") {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!)
        }
    }

    private func menuButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .row))
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
    }

    @ViewBuilder private var settings: some View {
        HStack(spacing: 6) {
            Button { showingSettings = false } label: {
                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                    .frame(width: 16, height: 16).contentShape(Rectangle())
            }
            .buttonStyle(PanelButtonStyle(shape: .icon))
            .keyboardShortcut(.cancelAction)
            .help("Back")
            .accessibilityLabel("Back")
            Text("Settings").font(.system(size: 13, weight: .semibold))
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)

        Divider()

        switchRow("Open at Login", isOn: $openAtLogin)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

        Divider()

        VStack(alignment: .leading, spacing: 8) {
            switchRow("Show Percentage", isOn: $iconShowsPercentage)
            HStack {
                Text("Show Energy Mode").font(.system(size: 13))
                Spacer(minLength: 4)
                Picker("Show Energy Mode", selection: $energyModeDisplay) {
                    Text("Always").tag(EnergyModeDisplay.always)
                    Text("When Active").tag(EnergyModeDisplay.whenActive)
                }
                .labelsHidden()
                .controlSize(.small)
                .fixedSize()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)

        Divider()

        ChoiceRow(title: "Low battery reminder", selection: $lowBatteryLimit, choices: LowBatteryLimit.allCases, name: \.title,
                  note: lowBatteryLimit == .off ? "No reminders." : "One notification when any battery in your list runs low.",
                  warning: remindersBlocked && lowBatteryLimit != .off ? "Notifications are turned off for this app." : nil)
        if remindersBlocked, lowBatteryLimit != .off {
            Button("Open Notification Settings…") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
            }
            .controlSize(.small)
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }

        Divider()

        ChoiceRow(title: "Battery and charging", selection: $batteryCheck, choices: BatteryCheck.allCases, name: \.title,
                  note: "How often to check levels and ⚡ on other devices. This Mac updates by itself.",
                  warning: batteryCheck.usesMoreBattery ? "Uses more battery on your iPhone, iPad and Mac." : nil)

        Divider()

        ChoiceRow(title: "Low Power Mode", selection: $lowPowerCheck, choices: LowPowerCheck.allCases, name: \.title,
                  note: lowPowerCheck.note,
                  warning: lowPowerCheck.usesMoreBattery ? "Uses more battery on your iPhone and iPad." : nil)
    }

    private func switchRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title).font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
    }

    private func headerButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .frame(width: 16, height: 16).contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .icon))
        .help(label)
        .accessibilityLabel(label)
    }
}

/// A setting with a few choices, a note, and a warning when there's something to know about the choice.
private struct ChoiceRow<Choice: Hashable>: View {
    let title: String
    @Binding var selection: Choice
    let choices: [Choice]
    let name: (Choice) -> String
    let note: String
    let warning: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 13)).lineLimit(1)
                Spacer(minLength: 4)
                Picker(title, selection: $selection) {
                    ForEach(choices, id: \.self) { Text(name($0)).tag($0) }
                }
                .labelsHidden()
                .controlSize(.small)
                .fixedSize()
            }
            Text(note)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let warning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private extension LowBatteryLimit {
    var title: String { self == .off ? "Off" : "At \(rawValue)%" }
}

private extension BatteryCheck {
    var title: String {
        switch self {
        case .seconds15: "Every 15 sec"
        case .seconds30: "Every 30 sec"
        case .minute: "Every minute"
        case .minutes5: "Every 5 min"
        }
    }
}

private extension LowPowerCheck {
    var title: String {
        switch self {
        case .off: "Off"
        default: "Every \(rawValue) min"
        }
    }

    var note: String {
        self == .off ? "iPhone, iPad and Apple Watch rings won't turn yellow, and Apple Pencil won't update."
            : "How often to check iPhone, iPad and Apple Watch, and Apple Pencil's battery. Each check reads the device's log for up to 45 seconds."
    }
}

/// Battery rows. While enabled they can be dragged up and down; the others make room while dragging.
private struct ReorderableBatteryList: View {
    let items: [DisplayItem]
    let now: Date
    let isEnabled: Bool
    let onMove: (_ id: String, _ index: Int) -> Void

    private static let rowHeight: CGFloat = 38
    private static let spacing: CGFloat = 2
    private static let step = rowHeight + spacing

    @State private var draggedID: String?
    @State private var distance: CGFloat = 0

    private var from: Int? { items.firstIndex { $0.id == draggedID } }
    private var target: Int? {
        from.map { DisplayOrder.dropIndex(from: $0, distance: distance, rowHeight: Self.step, count: items.count) }
    }

    var body: some View {
        VStack(spacing: Self.spacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isDragged = item.id == draggedID
                HStack(spacing: 8) {
                    BatteryRow(item: item, now: now, ringSize: 30)
                    if isEnabled {
                        Image(systemName: "line.3.horizontal").font(.system(size: 12)).foregroundStyle(.tertiary)
                            .transition(.opacity.animation(.panelPage))
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: Self.rowHeight)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 8)
                    // Opaque while dragged, so the rows underneath don't show through.
                    if isDragged { shape.fill(.background).shadow(color: .black.opacity(0.3), radius: 4, y: 1) }
                    shape.fill(.quaternary.opacity(0.5))
                }
                .contentShape(Rectangle())
                .offset(y: isDragged ? distance : shift(index))
                .animation(isDragged || draggedID == nil ? nil : .easeOut(duration: 0.15), value: target)
                .zIndex(isDragged ? 1 : 0)
                .gesture(drag(item), isEnabled: isEnabled)
                .accessibilityElement(children: .combine)
                .accessibilityAction(named: "Move up") { onMove(item.id, index - 1) }
                .accessibilityAction(named: "Move down") { onMove(item.id, index + 1) }
            }
        }
    }

    /// How far a row moves aside for the dragged one.
    private func shift(_ index: Int) -> CGFloat {
        guard let from, let target else { return 0 }
        if from < index, index <= target { return -Self.step }
        if target <= index, index < from { return Self.step }
        return 0
    }

    private func drag(_ item: DisplayItem) -> some Gesture {
        // Global: the row itself moves, so distances in its own space would jitter.
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged {
                draggedID = item.id
                distance = $0.translation.height
            }
            .onEnded { _ in
                if let from, let target, from != target { onMove(item.id, target) }
                draggedID = nil
                distance = 0
            }
    }
}
