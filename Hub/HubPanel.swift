import SwiftUI
import BatteryCore

/// The menu bar panel: Control Center–style list of every device.
struct HubPanel: View {
    let readings: [DeviceReading]
    let now: Date
    @Binding var openAtLogin: Bool
    let onRefresh: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Batteries").font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderless)
                .help("Refresh now")
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 6)

            let items = displayItems(readings)
            if items.isEmpty {
                Text("No batteries found yet")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 2) {
                    ForEach(items) { item in
                        BatteryRow(item: item, now: now, ringSize: 30)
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
    }
}
