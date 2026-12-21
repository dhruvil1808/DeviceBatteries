import SwiftUI

/// The panel's Displays page: a brightness slider for each screen and the keyboard.
struct DisplaysPage: View {
    @ObservedObject var displays: Displays

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Brightness").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).padding(.horizontal, 10)
            ForEach(displays.monitors) { monitor in
                MonitorRow(monitor: monitor, displays: displays)
                if monitor.state == .unsupported {
                    Text("This monitor doesn't answer. Turn on **DDC/CI** in its own menu, or try another cable or port.")
                        .font(.system(size: 10.5)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10)
                }
            }
            if let keyboard = displays.keyboard { KeyboardRow(keyboard: keyboard, displays: displays) }
        }
        .padding(.horizontal, 10)
        .followsBrightness(displays)
    }
}

struct MonitorRow: View {
    let monitor: Displays.Monitor
    let displays: Displays

    var body: some View {
        BrightnessRow(name: monitor.name, symbol: monitor.brightness < 0.4 ? "sun.min.fill" : "sun.max.fill",
                      level: monitor.brightness, unavailable: unavailable) { displays.set($0, for: monitor.id) }
    }

    private var unavailable: String? {
        switch monitor.state {
        case .checking: "Connecting…"
        case .ready: nil
        case .unsupported: "Not available"
        }
    }
}

struct KeyboardRow: View {
    let keyboard: Displays.Keyboard
    let displays: Displays

    var body: some View {
        BrightnessRow(name: "Keyboard", symbol: keyboard.brightness < 0.4 ? "light.min" : "light.max", level: keyboard.brightness,
                      unavailable: keyboard.isOffInBrightRoom ? "Off in a bright room" : nil) { displays.setKeyboard($0) }
    }
}

extension View {
    /// Keeps the levels current while they're on screen.
    @MainActor func followsBrightness(_ displays: Displays) -> some View {
        onAppear { displays.refresh() }
            .task {
                while !Task.isCancelled {
                    displays.follow()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
    }
}

/// One wide slider with a name inside, like the ones on the Sound page.
private struct BrightnessRow: View {
    let name: String
    let symbol: String
    let level: Double
    /// Why it can't be changed right now.
    let unavailable: String?
    let onChange: (Double) -> Void
    @State private var isHovering = false
    private static let iconWidth: CGFloat = 40

    private var isReady: Bool { unavailable == nil }
    private var status: String { unavailable ?? "\(Int((level * 100).rounded()))%" }

    var body: some View {
        GeometryReader { geometry in
            let shape = RoundedRectangle(cornerRadius: 10)
            ZStack(alignment: .leading) {
                shape.fill(.primary.opacity(isHovering && isReady ? 0.09 : 0.06))
                if isReady {
                    Rectangle().fill(.primary.opacity(0.16))
                        .frame(width: Self.iconWidth + (geometry.size.width - Self.iconWidth) * level)
                }
                HStack(spacing: 0) {
                    Image(systemName: symbol).font(.system(size: 15))
                        .frame(width: Self.iconWidth)
                    Text(name).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 6)
                    Text(status).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(.secondary).padding(.trailing, 12)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                onChange(min(max((drag.location.x - Self.iconWidth) / (geometry.size.width - Self.iconWidth), 0), 1))
            }, isEnabled: isReady)
            .onHover { isHovering = $0 }
        }
        .frame(height: 38)
        .opacity(isReady ? 1 : 0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) brightness")
        .accessibilityValue(status)
        .accessibilityAdjustableAction { direction in
            if isReady { onChange(min(max(level + (direction == .increment ? 0.1 : -0.1), 0), 1)) }
        }
    }
}
