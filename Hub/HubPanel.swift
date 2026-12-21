import SwiftUI
import BatteryCore

/// The menu bar panel. Pages: every device in the user's order, what macOS's own battery menu shows, and the extras that
/// are turned on.
struct HubPanel: View {
    @ObservedObject var extras: Extras
    let items: [DisplayItem]
    let now: Date
    @Binding var openAtLogin: Bool
    let macPower: MacPowerStatus?
    /// nil while measuring.
    let energyApps: [EnergyApp]?
    @Binding var iconShowsPercentage: Bool
    @Binding var energyModeDisplay: EnergyModeDisplay
    @Binding var lowBatteryLimit: LowBatteryLimit
    @Binding var remindsWhenFull: Bool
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
    private static let width: CGFloat = 320
    @State private var page = PanelPage.batteries
    @State private var showingSettings = false
    @State private var reordering = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PageStack(current: showingSettings ? 1 : 0) {
            if showingSettings {
                PanelSettings(extras: extras, openAtLogin: $openAtLogin, iconShowsPercentage: $iconShowsPercentage,
                              energyModeDisplay: $energyModeDisplay, lowBatteryLimit: $lowBatteryLimit,
                              remindsWhenFull: $remindsWhenFull, remindersBlocked: remindersBlocked, batteryCheck: $batteryCheck,
                              lowPowerCheck: $lowPowerCheck, onBack: { showingSettings = false })
                    .page(1)
                    .transition(slide(from: Self.width))
            } else {
                VStack(alignment: .leading, spacing: 0) { main }
                    .page(0)
                    .transition(slide(from: -90))
            }
        }
        .frame(width: Self.width)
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
        if pages.count > 1, !reordering {
            PageSwitcher(pages: pages, page: $page).padding(.horizontal, 10).padding(.bottom, 10)
        }
        PageStack(current: shownPage.rawValue) {
            // One branch per page, so each fades in and out.
            switch shownPage {
            case .batteries: VStack(alignment: .leading, spacing: 0) { batteries }.page(0).transition(fade)
            case .mac: VStack(alignment: .leading, spacing: 10) { if let macPower { macPage(macPower) } }.page(1).transition(fade)
            case .sound: soundPage.page(2).transition(fade)
            case .shortcuts: shortcutsPage.page(3).transition(fade)
            }
        }
        Divider().padding(.top, 10)
        menuButton("Quit MacExtras", action: onQuit).keyboardShortcut("q")
    }

    private var fade: AnyTransition { .opacity.animation(.panelPage) }

    private var pages: [PanelPage] {
        PanelPage.allCases.filter {
            switch $0 {
            case .batteries: true
            case .mac: macPower != nil
            case .sound: extras.sound != nil
            case .shortcuts: extras.keys != nil
            }
        }
    }

    /// Falls back to Batteries when the chosen page was turned off.
    private var shownPage: PanelPage { pages.contains(page) ? page : .batteries }

    @ViewBuilder private var soundPage: some View {
        if let sound = extras.sound {
            SoundPage(microphones: sound.microphones, speakers: sound.speakers, volumes: sound.volumes)
                .onAppear { sound.volumes.refresh() }
        }
    }

    @ViewBuilder private var shortcutsPage: some View {
        if let keys = extras.keys { ShortcutsPage(keys: keys) }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(reordering ? "Change Order" : "MacExtras").font(.system(size: 15, weight: .semibold))
            Spacer()
            if reordering {
                Button("Done") { reordering = false }
                    .font(.system(size: 12, weight: .medium))
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.defaultAction)
            } else {
                if shownPage == .batteries, items.count > 1 {
                    headerButton("arrow.up.arrow.down", "Change order") { reordering = true }
                }
                if shownPage == .batteries { headerButton("arrow.clockwise", "Refresh now", action: onRefresh) }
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
                .padding(.horizontal, 10)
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
        PanelCard {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(power.lines.enumerated()), id: \.offset) { i, line in
                    Text(line).font(.system(size: i == 0 ? 13 : 11)).foregroundStyle(i == 0 ? .primary : .secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            if energyModeDisplay.isShown(isLowPower: isLowPower) {
                Divider().padding(.leading, 10)
                // Shows the real state: it only moves once macOS has made the change.
                SwitchRow(title: "Low Power Mode", symbol: "leaf.fill", color: .yellow,
                          isOn: Binding(get: { isLowPower }, set: onSetLowPower))
                    .help("macOS asks for an administrator to change this")
            }
        }

        PanelCard(heading: "Using Significant Energy") {
            VStack(alignment: .leading, spacing: 8) {
                if let energyApps, !energyApps.isEmpty {
                    ForEach(energyApps.prefix(5)) { app in
                        HStack(spacing: 8) {
                            Image(nsImage: app.icon).resizable().frame(width: 20, height: 20)
                            Text(app.name).font(.system(size: 13)).lineLimit(1)
                        }
                    }
                } else {
                    Text(energyApps == nil ? "Checking…" : "No apps right now")
                        .font(.system(size: 13)).foregroundStyle(.secondary).frame(height: 20)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .task { await measureEnergy() }

        Button {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!)
        } label: {
            HStack {
                Text("Battery Settings…").font(.system(size: 13))
                Spacer()
                Image(systemName: "arrow.up.forward").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .row))
        .padding(.horizontal, 10)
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
