import SwiftUI
import BatteryCore

/// The menu bar panel. Pages: every device in the user's order, and the extras that are turned on.
struct HubPanel: View {
    @ObservedObject var extras: Extras
    @Binding var batteriesOn: Bool
    let items: [DisplayItem]
    let now: Date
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
    private static let width: CGFloat = 320
    /// Kept, so the panel opens where it was left.
    @AppStorage("lastPage") private var page = PanelPage.batteries
    /// The settings page to open, or nil while the settings are closed.
    @State private var settingsPage: SettingsPage?
    @State private var reordering = false
    @AppStorage("welcomed") private var welcomed = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PageStack(current: !welcomed ? 2 : settingsPage != nil ? 1 : 0) {
            if !welcomed {
                WelcomePage(extras: extras, batteriesOn: $batteriesOn, openAtLogin: $openAtLogin) {
                    welcomed = true
                    // Shortcuts do nothing until they're allowed.
                    if extras.keys?.isAllowed == false { settingsPage = .shortcuts }
                }
                .page(2)
                .transition(fade)
            } else if let settingsPage {
                PanelSettings(extras: extras, batteriesOn: $batteriesOn, openAtLogin: $openAtLogin, iconShowsPercentage: $iconShowsPercentage,
                              lowBatteryLimit: $lowBatteryLimit,
                              remindsWhenFull: $remindsWhenFull, remindersBlocked: remindersBlocked, batteryCheck: $batteryCheck,
                              lowPowerCheck: $lowPowerCheck, page: settingsPage, onBack: { self.settingsPage = nil })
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
            settingsPage = nil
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
        PageStack(current: shownPage?.rawValue ?? -1) {
            // One branch per page, so each fades in and out.
            switch shownPage {
            case .batteries: VStack(alignment: .leading, spacing: 0) { batteries }.page(0).transition(fade)
            case .sound: soundPage.page(1).transition(fade)
            case nil: nothingOn.page(-1).transition(fade)
            }
        }
        Divider().padding(.top, 10)
        menuButton("Quit MacExtras", action: onQuit).keyboardShortcut("q")
    }

    private var fade: AnyTransition { .opacity.animation(.panelPage) }

    private var pages: [PanelPage] {
        PanelPage.allCases.filter {
            switch $0 {
            case .batteries: batteriesOn
            case .sound: extras.sound != nil
            }
        }
    }

    /// Falls back to the other page when the chosen one was turned off; nil when both are.
    private var shownPage: PanelPage? { pages.contains(page) ? page : pages.first }

    private var nothingOn: some View {
        VStack(spacing: 10) {
            Text(extras.keys != nil ? "Only shortcuts are turned on" : "Everything is turned off")
                .font(.system(size: 12)).foregroundStyle(.secondary)
            Button("Choose Features…") { settingsPage = .general }.controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    @ViewBuilder private var soundPage: some View {
        if let sound = extras.sound {
            SoundPage(microphones: sound.microphones, speakers: sound.speakers, volumes: sound.volumes)
                .onAppear { sound.volumes.refresh() }
        }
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
                headerButton("gearshape", "Settings") { settingsPage = .general }
                    .keyboardShortcut(",")
                    .overlay(alignment: .topTrailing) {
                        if let keys = extras.keys { PermissionDot(keys: keys) }
                    }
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

/// On the gear while shortcuts are turned on but macOS hasn't allowed them.
private struct PermissionDot: View {
    @ObservedObject var keys: KeyListener
    var body: some View {
        if !keys.isAllowed {
            Circle().fill(.orange).frame(width: 6, height: 6).offset(x: 2, y: -2)
                .allowsHitTesting(false).accessibilityLabel("Shortcuts need your permission")
        }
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
                let isAlert = needsCharging(item, now: now)
                HStack(spacing: 8) {
                    BatteryRow(item: item, now: now, ringSize: 30, isAlert: isAlert)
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
                    shape.fill(isAlert ? AnyShapeStyle(LevelBand.low.color.opacity(0.14)) : AnyShapeStyle(.quaternary.opacity(0.5)))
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
