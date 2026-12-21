import SwiftUI
import ExtrasCore

/// The settings' Sound page: the preferred order of speakers and microphones.
struct SoundSettings: View {
    let sound: Sound

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Columns {
                DeviceOrderCard(title: "Speakers", symbol: "speaker.wave.2.fill", color: .blue, devices: sound.speakers)
                DeviceOrderCard(title: "Microphones", symbol: "mic.fill", color: .orange, devices: sound.microphones)
            }
            Text("Drag to sort. Devices that aren't connected are dimmed.")
                .font(.system(size: 10.5)).foregroundStyle(.secondary).padding(.horizontal, 20)
        }
    }
}

/// Every known device in the user's order. Rows can be dragged; the others make room.
private struct DeviceOrderCard: View {
    let title: String
    let symbol: String
    let color: Color
    @ObservedObject var devices: SoundDevices
    @State private var draggedID: String?
    @State private var distance: CGFloat = 0
    private static let rowHeight: CGFloat = 36

    var body: some View {
        let list = devices.order.devices
        let from = list.firstIndex { $0.id == draggedID }
        let target = from.map { dropIndex(from: $0, distance: distance, rowHeight: Self.rowHeight, count: list.count) }
        PanelCard(heading: title, note: note) {
            ForEach(Array(list.enumerated()), id: \.element.id) { index, device in
                let isDragged = device.id == draggedID
                row(device, isDragged: isDragged)
                    .offset(y: isDragged ? distance : shift(index, from, target))
                    .animation(isDragged || draggedID == nil ? nil : .easeOut(duration: 0.15), value: target)
                    .zIndex(isDragged ? 1 : 0)
                    .gesture(drag(device, list), isEnabled: list.count > 1)
                    .accessibilityElement(children: .combine)
                    .accessibilityAction(named: "Move up") { devices.move(device.id, to: index - 1) }
                    .accessibilityAction(named: "Move down") { devices.move(device.id, to: index + 1) }
            }
            // Nothing to choose between with a single one.
            if list.count > 1 {
                Divider().padding(.leading, 10)
                SwitchRow(title: "Switch Automatically", symbol: symbol, color: color, isOn: $devices.isAutomatic)
            }
        }
    }

    private var note: String? {
        guard devices.isAutomatic, devices.order.devices.count > 1, let first = devices.order.devices.first else { return nil }
        return "Uses \(first.name) whenever it's connected, then the next in the list."
    }

    private func row(_ device: KnownDevice, isDragged: Bool) -> some View {
        HStack(spacing: 10) {
            Group {
                Image(systemName: devices.symbol(device.id)).font(.system(size: 12, weight: .medium))
                    .frame(width: 26, height: 26).background(Circle().fill(.primary.opacity(0.1)))
                Text(device.name).font(.system(size: 13)).lineLimit(1)
            }
            .opacity(devices.connected[device.id] == nil ? 0.5 : 1)
            Spacer(minLength: 4)
            if devices.order.devices.count > 1 {
                Image(systemName: "line.3.horizontal").font(.system(size: 12)).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Self.rowHeight)
        .background {
            // Opaque while dragged, so the rows underneath don't show through.
            if isDragged { RoundedRectangle(cornerRadius: 8).fill(.background).shadow(color: .black.opacity(0.3), radius: 4, y: 1) }
        }
        .contentShape(Rectangle())
    }

    private func shift(_ index: Int, _ from: Int?, _ target: Int?) -> CGFloat {
        guard let from, let target else { return 0 }
        if from < index, index <= target { return -Self.rowHeight }
        if target <= index, index < from { return Self.rowHeight }
        return 0
    }

    private func drag(_ device: KnownDevice, _ list: [KnownDevice]) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .onChanged { draggedID = device.id; distance = $0.translation.height }
            .onEnded { value in
                if let from = list.firstIndex(where: { $0.id == device.id }) {
                    devices.move(device.id, to: dropIndex(from: from, distance: value.translation.height,
                                                          rowHeight: Self.rowHeight, count: list.count))
                }
                draggedID = nil
                distance = 0
            }
    }
}
