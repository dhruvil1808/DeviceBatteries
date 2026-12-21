import SwiftUI
import BatteryCore

/// The menu bar panel: Control Center–style list of every device, in the user's order.
struct HubPanel: View {
    let items: [DisplayItem]
    let now: Date
    @Binding var openAtLogin: Bool
    let onRefresh: () -> Void
    let onMove: (_ id: String, _ index: Int) -> Void
    let onQuit: () -> Void
    @State private var reordering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Batteries").font(.system(size: 13, weight: .semibold))
                Spacer()
                if items.count > 1 {
                    Button { reordering.toggle() } label: {
                        if reordering {
                            Text("Done").font(.system(size: 12, weight: .medium))
                        } else {
                            Image(systemName: "arrow.up.arrow.down").font(.system(size: 12, weight: .medium))
                        }
                    }
                    .buttonStyle(.borderless)
                    .help("Choose the order used by the widgets")
                    .accessibilityLabel(reordering ? "Done" : "Change order")
                }
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderless)
                .help("Refresh now")
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 6)

            if reordering {
                Text("Small and medium widgets show the first \(WidgetCapacity.medium), large shows the first \(WidgetCapacity.large).")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
            }

            if items.isEmpty {
                Text("No batteries found yet")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 2) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 6) {
                            BatteryRow(item: item, now: now, ringSize: 30)
                            if reordering { moveButtons(item, at: index) }
                        }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.5)))
                    }
                }
                .padding(.horizontal, 6)
            }

            Divider().padding(.top, 10)

            Toggle(isOn: $openAtLogin) {
                Text("Open at Login").font(.system(size: 13))
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider()

            Button(action: onQuit) {
                Text("Quit Batteries Hub").font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .keyboardShortcut("q")
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
        }
        .frame(width: 290)
        .onDisappear { reordering = false }
    }

    private func moveButtons(_ item: DisplayItem, at index: Int) -> some View {
        HStack(spacing: 4) {
            moveButton("arrow.up.to.line", "Move \(item.title) to top", disabled: index == 0) { onMove(item.id, 0) }
            moveButton("chevron.up", "Move \(item.title) up", disabled: index == 0) { onMove(item.id, index - 1) }
            moveButton("chevron.down", "Move \(item.title) down", disabled: index == items.count - 1) { onMove(item.id, index + 1) }
        }
    }

    private func moveButton(_ symbol: String, _ label: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).frame(width: 18, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(disabled)
        .help(label)
        .accessibilityLabel(label)
    }
}
