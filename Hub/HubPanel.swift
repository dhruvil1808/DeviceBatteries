import SwiftUI
import BatteryCore

/// The menu bar panel: Control Center–style list of every device, in the user's order.
struct HubPanel: View {
    let items: [DisplayItem]
    let now: Date
    @Binding var openAtLogin: Bool
    @Binding var batteryCheck: BatteryCheck
    @Binding var lowPowerCheck: LowPowerCheck
    let onRefresh: () -> Void
    let onMove: (_ id: String, _ index: Int) -> Void
    let onQuit: () -> Void
    @State private var showingSettings = false
    @State private var reordering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showingSettings { settings } else { batteries }
        }
        .frame(width: 290)
        .onDisappear {
            showingSettings = false
            reordering = false
        }
    }

    @ViewBuilder private var batteries: some View {
        HStack(spacing: 10) {
            Text("Batteries").font(.system(size: 13, weight: .semibold))
            Spacer()
            if reordering {
                Button("Done") { reordering = false }
                    .font(.system(size: 12, weight: .medium))
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.defaultAction)
            } else {
                if items.count > 1 {
                    headerButton("arrow.up.arrow.down", "Change order") { reordering = true }
                }
                headerButton("arrow.clockwise", "Refresh now", action: onRefresh)
                headerButton("gearshape", "Settings") { showingSettings = true }
                    .keyboardShortcut(",")
            }
        }
        .frame(height: 16)
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 6)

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
            }
        }

        Divider().padding(.top, 10)
        Button(action: onQuit) {
            Text("Quit Batteries Hub").font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .keyboardShortcut("q")
    }

    @ViewBuilder private var settings: some View {
        HStack(spacing: 6) {
            Button { showingSettings = false } label: {
                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                    .frame(width: 16, height: 16).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .keyboardShortcut(.cancelAction)
            .help("Back")
            .accessibilityLabel("Back")
            Text("Settings").font(.system(size: 13, weight: .semibold))
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)

        Divider()

        Toggle(isOn: $openAtLogin) {
            Text("Open at Login").font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)

        Divider()

        FrequencyRow(title: "Battery and charging", selection: $batteryCheck, choices: BatteryCheck.allCases, name: \.title,
                     note: "How often to check levels and ⚡ on other devices. This Mac updates by itself.",
                     warning: batteryCheck.usesMoreBattery ? "Uses more battery on your iPhone, iPad and Mac." : nil)

        Divider()

        FrequencyRow(title: "Low Power Mode", selection: $lowPowerCheck, choices: LowPowerCheck.allCases, name: \.title,
                     note: lowPowerCheck.note,
                     warning: lowPowerCheck.usesMoreBattery ? "Uses more battery on your iPhone and iPad." : nil)
    }

    private func headerButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .frame(width: 16, height: 16).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// A setting for how often something is checked, with a warning when the choice costs battery.
private struct FrequencyRow<Choice: Hashable>: View {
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
        self == .off ? "iPhone, iPad and Apple Watch aren't checked, so their rings won't turn yellow."
            : "How often to check iPhone, iPad and Apple Watch. Each check reads the device's log for up to 45 seconds."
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
