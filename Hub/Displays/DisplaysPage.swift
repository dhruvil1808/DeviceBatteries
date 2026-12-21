import SwiftUI

/// The Displays page: a card for each screen and the keyboard, with a drawing that's as bright as the real one.
struct DisplaysPage: View {
    @ObservedObject var displays: Displays
    @Environment(\.isWide) private var isWide

    var body: some View {
        let count = displays.monitors.count + (displays.keyboard == nil ? 0 : 1)
        let columns = !isWide ? 1 : count == 4 ? 2 : min(max(count, 1), 3)
        // One or two cards don't stretch over the whole width.
        let width: CGFloat? = isWide ? min((NotchPanel.width - 28 - 8 * CGFloat(columns - 1)) / CGFloat(columns), 270) : nil
        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: Array(repeating: width.map { GridItem(.fixed($0), spacing: 8) } ?? GridItem(.flexible()), count: columns), spacing: 8) {
                ForEach(displays.monitors) { monitor in
                    BrightnessCard(name: monitor.name, kind: CGDisplayIsBuiltin(monitor.id) != 0 ? .laptop : .monitor,
                                   level: monitor.brightness, unavailable: monitor.unavailable) { displays.set($0, for: monitor.id) }
                }
                if let keyboard = displays.keyboard {
                    BrightnessCard(name: "Keyboard", kind: .keyboard, level: keyboard.brightness, unavailable: keyboard.unavailable) { displays.setKeyboard($0) }
                }
            }
            if displays.monitors.contains(where: { $0.state == .unsupported }) {
                Text("A monitor that isn't available doesn't answer. Turn on **DDC/CI** in its own menu, or try another cable or port.")
                    .font(.system(size: 10.5)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10)
            }
        }
        .padding(.horizontal, isWide ? 14 : 10)
        .followsBrightness(displays)
    }
}

/// What the brightness belongs to, how bright it is, and a slider.
private struct BrightnessCard: View {
    let name: String
    let kind: ScreenDrawing.Kind
    let level: Double
    /// Why it can't be changed right now.
    let unavailable: String?
    let onChange: (Double) -> Void
    @Environment(\.isWide) private var isWide

    var body: some View {
        let drawing = ScreenDrawing(kind: kind, level: unavailable == nil ? level : 0)
        Group {
            if isWide {
                VStack(spacing: 9) { drawing.frame(height: 62).padding(.top, 4); title; slider }
            } else {
                HStack(spacing: 12) { drawing.frame(height: 62).scaleEffect(0.78).frame(width: 78, height: 50); VStack(spacing: 7) { title; slider } }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
        .opacity(unavailable == nil ? 1 : 0.6)
    }

    private var title: some View {
        HStack(spacing: 6) {
            Text(name).font(.system(size: 12.5, weight: .medium)).help(name)
            Spacer(minLength: 0)
            Text(unavailable ?? "\(Int((level * 100).rounded()))%")
                .font(.system(size: unavailable == nil ? 14 : 11, weight: unavailable == nil ? .semibold : .regular)).monospacedDigit()
                .foregroundStyle(unavailable == nil ? .primary : .secondary)
        }
        .lineLimit(1)
        .accessibilityHidden(true)   // the slider says the same
    }

    private var slider: some View {
        BrightnessSlider(name: name, level: level, unavailable: unavailable, iconWidth: 30, height: 28, fill: 0.3, onChange: onChange) {
            HStack {
                Image(systemName: kind == .keyboard ? "light.min" : "sun.min.fill").font(.system(size: 12)).frame(width: 30)
                Spacer()
                Image(systemName: kind == .keyboard ? "light.max" : "sun.max.fill").font(.system(size: 13)).frame(width: 30).foregroundStyle(.secondary)
            }
        }
    }
}

/// A small laptop, monitor or keyboard, lit as brightly as the real one.
private struct ScreenDrawing: View {
    enum Kind { case laptop, monitor, keyboard }
    let kind: Kind
    let level: Double

    private var light: Double { 0.15 + 0.85 * level }   // never so dark that it can't be seen

    var body: some View {
        switch kind {
        case .laptop:
            VStack(spacing: 0) {
                screen.aspectRatio(1.55, contentMode: .fit).padding(.horizontal, 7)
                UnevenRoundedRectangle(topLeadingRadius: 1, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 1)
                    .fill(Color(white: 0.62)).frame(height: 5)
            }
            .fixedSize(horizontal: true, vertical: false)
        case .monitor:
            VStack(spacing: 0) {
                screen.aspectRatio(1.78, contentMode: .fit)
                Rectangle().fill(Color(white: 0.48)).frame(width: 12, height: 6)
                Capsule().fill(Color(white: 0.62)).frame(width: 34, height: 3)
            }
            .fixedSize(horizontal: true, vertical: false)
        case .keyboard:
            VStack(spacing: 3) {
                ForEach(0..<3) { _ in HStack(spacing: 3) { ForEach(0..<9) { _ in keyShape(width: 7) } } }
                HStack(spacing: 3) { keyShape(width: 7); keyShape(width: 7); keyShape(width: 47); keyShape(width: 7); keyShape(width: 7) }
            }
            .padding(5)
            .background(RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.2)))
            .shadow(color: .white.opacity(0.35 * level), radius: 7)
        }
    }

    private func keyShape(width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 1.5).fill(.white.opacity(light)).frame(width: width, height: 7)
    }

    private var screen: some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        let colors = [Color(red: 0.42, green: 0.72, blue: 1), Color(red: 0.62, green: 0.5, blue: 0.95), Color(red: 1, green: 0.62, blue: 0.55)]
        return shape.fill(.black)
            .overlay { LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(light).clipShape(shape) }
            .overlay { shape.strokeBorder(Color(white: 0.3), lineWidth: 2) }
            .shadow(color: colors[1].opacity(0.55 * level), radius: 8)
    }
}

/// On Home.
struct MonitorRow: View {
    let monitor: Displays.Monitor
    let displays: Displays

    var body: some View {
        BrightnessRow(name: monitor.name, symbol: monitor.brightness < 0.4 ? "sun.min.fill" : "sun.max.fill",
                      level: monitor.brightness, unavailable: monitor.unavailable) { displays.set($0, for: monitor.id) }
    }
}

private extension Displays.Monitor {
    var unavailable: String? {
        switch state {
        case .checking: "Connecting…"
        case .ready: nil
        case .unsupported: "Not available"
        }
    }
}

private extension Displays.Keyboard {
    var unavailable: String? { isOffInBrightRoom ? "Off in a bright room" : nil }
}

/// On Home.
struct KeyboardRow: View {
    let keyboard: Displays.Keyboard
    let displays: Displays

    var body: some View {
        BrightnessRow(name: "Keyboard", symbol: keyboard.brightness < 0.4 ? "light.min" : "light.max", level: keyboard.brightness,
                      unavailable: keyboard.unavailable) { displays.setKeyboard($0) }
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
    let unavailable: String?
    let onChange: (Double) -> Void

    var body: some View {
        BrightnessSlider(name: name, level: level, unavailable: unavailable, iconWidth: 40, height: 38, fill: 0.16, onChange: onChange) {
            HStack(spacing: 0) {
                Image(systemName: symbol).font(.system(size: 15)).frame(width: 40)
                Text(name).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer(minLength: 6)
                Text(unavailable ?? "\(Int((level * 100).rounded()))%").font(.system(size: 11.5).monospacedDigit()).foregroundStyle(.secondary).padding(.trailing, 12)
            }
        }
        .opacity(unavailable == nil ? 1 : 0.6)
    }
}

/// A slider to drag anywhere, with something drawn on it.
private struct BrightnessSlider<Content: View>: View {
    let name: String
    let level: Double
    /// Why it can't be changed right now.
    let unavailable: String?
    /// Stays filled, so the lowest levels can be seen and reached.
    let iconWidth: CGFloat
    let height: CGFloat
    let fill: Double
    let onChange: (Double) -> Void
    @ViewBuilder let content: Content
    @State private var isHovering = false

    private var isReady: Bool { unavailable == nil }

    var body: some View {
        GeometryReader { geometry in
            let shape = RoundedRectangle(cornerRadius: height > 30 ? 10 : 8)
            ZStack(alignment: .leading) {
                shape.fill(.primary.opacity(isHovering && isReady ? 0.09 : 0.06))
                if isReady {
                    Rectangle().fill(.primary.opacity(fill)).frame(width: iconWidth + (geometry.size.width - iconWidth) * level)
                }
                content
            }
            .clipShape(shape)
            .contentShape(shape)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                onChange(min(max((drag.location.x - iconWidth) / (geometry.size.width - iconWidth), 0), 1))
            }, isEnabled: isReady)
            .onHover { isHovering = $0 }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) brightness")
        .accessibilityValue(unavailable ?? "\(Int((level * 100).rounded()))%")
        .accessibilityAdjustableAction { direction in
            if isReady { onChange(min(max(level + (direction == .increment ? 0.1 : -0.1), 0), 1)) }
        }
    }
}
