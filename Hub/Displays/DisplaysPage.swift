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
                                   level: monitor.brightness, unavailable: monitor.unavailable,
                                   automatic: monitor.automatic(displays)) { displays.set($0, for: monitor.id) }
                }
                if let keyboard = displays.keyboard {
                    BrightnessCard(name: "Keyboard", kind: .keyboard, level: keyboard.brightness, unavailable: keyboard.unavailable,
                                   automatic: keyboard.automatic(displays)) { displays.setKeyboard($0) }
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
    var automatic: AutoBrightness?
    let onChange: (Double) -> Void
    @Environment(\.isWide) private var isWide

    var body: some View {
        let drawing = ScreenDrawing(kind: kind, level: unavailable == nil ? level : 0)
        Group {
            if isWide {
                VStack(spacing: 9) { drawing.frame(height: 62).padding(.top, 4); title; control }
            } else {
                HStack(spacing: 12) { drawing.frame(height: 62).scaleEffect(0.78).frame(width: 78, height: 50); VStack(spacing: 7) { title; control } }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
    }

    private var control: some View {
        HStack(spacing: 6) {
            slider.opacity(unavailable == nil ? 1 : 0.6)
            if let automatic { AutoButton(automatic: automatic, height: 28) }
        }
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
        LevelSlider(label: "\(name) brightness", level: level, unavailable: unavailable, iconWidth: 30, height: 28, fill: 0.3, onChange: onChange) {
            HStack {
                Image(systemName: kind == .keyboard ? "light.min" : "sun.min.fill").font(.system(size: 12)).frame(width: 30)
                Spacer()
                Image(systemName: kind == .keyboard ? "light.max" : "sun.max.fill").font(.system(size: 13)).frame(width: 30).foregroundStyle(.secondary)
            }
        }
    }
}

/// On Home.
struct MonitorRow: View {
    let monitor: Displays.Monitor
    let displays: Displays

    var body: some View {
        BrightnessRow(name: monitor.name, kind: CGDisplayIsBuiltin(monitor.id) != 0 ? .laptop : .monitor,
                      level: monitor.brightness, unavailable: monitor.unavailable, automatic: monitor.automatic(displays)) { displays.set($0, for: monitor.id) }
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

    func automatic(_ displays: Displays) -> AutoBrightness? {
        isAutomatic.map { isOn in AutoBrightness(isOn: isOn, isBlocking: false) { displays.setAutomatic($0, for: id) } }
    }
}

private extension Displays.Keyboard {
    var unavailable: String? { isOffInBrightRoom ? "Off in a bright room" : nil }

    func automatic(_ displays: Displays) -> AutoBrightness? {
        isAutomatic.map { AutoBrightness(isOn: $0, isBlocking: isOffInBrightRoom, set: displays.setKeyboardAutomatic) }
    }
}

/// On Home.
struct KeyboardRow: View {
    let keyboard: Displays.Keyboard
    let displays: Displays

    var body: some View {
        BrightnessRow(name: "Keyboard", kind: .keyboard, level: keyboard.brightness,
                      unavailable: keyboard.unavailable, automatic: keyboard.automatic(displays)) { displays.setKeyboard($0) }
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
    let kind: ScreenDrawing.Kind
    let level: Double
    let unavailable: String?
    var automatic: AutoBrightness?
    let onChange: (Double) -> Void

    var body: some View {
        slider.opacity(unavailable == nil ? 1 : 0.6)
            // Above the slider, so a click doesn't change the level.
            .overlay(alignment: .trailing) { automatic.map { AutoButton(automatic: $0, height: 22, isSmall: true).padding(.trailing, 9) } }
    }

    private var slider: some View {
        LevelSlider(label: "\(name) brightness", level: level, unavailable: unavailable, iconWidth: 40, height: 38, fill: 0.16, onChange: onChange) {
            HStack(spacing: 0) {
                ScreenDrawing(kind: kind, level: unavailable == nil ? level : 0).frame(height: 62).scaleEffect(0.29).frame(width: 40, height: 20)
                Text(name).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer(minLength: 6)
                // The fill shows the level; words only when it can't be changed.
                if let unavailable {
                    Text(unavailable).font(.system(size: 11.5)).foregroundStyle(.secondary).padding(.trailing, automatic == nil ? 12 : 38)
                }
            }
        }
    }
}

/// Whether brightness follows the light sensor, and how to change it.
struct AutoBrightness {
    let isOn: Bool
    /// It's what keeps the light off right now.
    let isBlocking: Bool
    let set: @MainActor (Bool) -> Void
}

/// A small "Auto" button at the end of a slider: filled while brightness follows the light sensor.
private struct AutoButton: View {
    let automatic: AutoBrightness
    let height: CGFloat
    /// Just an "A" in a rounded square, to sit inside a row.
    var isSmall = false
    @State private var isHovering = false

    var body: some View {
        let isOn = automatic.isOn
        let tint: Color = automatic.isBlocking ? .orange : .accentColor
        Button { automatic.set(!isOn) } label: {
            if isSmall { small(isOn: isOn, tint: tint) } else { wide(isOn: isOn, tint: tint) }
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.15), value: isOn)
        .help(automatic.isBlocking ? "macOS keeps the light off in a bright room while this is on. Click to turn it off and choose a level."
              : isOn ? "Brightness follows the light in the room. Click to set it yourself." : "Click to let brightness follow the light in the room.")
        .accessibilityLabel("Automatic brightness")
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }

    private func small(isOn: Bool, tint: Color) -> some View {
        Text("A").font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .frame(width: height, height: height)
            .background {
                let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
                if isOn {
                    shape.fill(tint.opacity(isHovering ? 0.85 : 1))
                } else {
                    shape.strokeBorder(.secondary.opacity(isHovering ? 0.9 : 0.6), lineWidth: 1.2)
                        .background(shape.fill(.primary.opacity(isHovering ? 0.08 : 0)))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func wide(isOn: Bool, tint: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "a.circle\(isOn ? ".fill" : "")").font(.system(size: 11, weight: .semibold))
            Text("Auto").font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
        .padding(.horizontal, 9)
        .frame(height: height)
        .background(RoundedRectangle(cornerRadius: height > 30 ? 10 : 8)
            .fill(isOn ? AnyShapeStyle(tint.opacity(isHovering ? 0.85 : 1)) : AnyShapeStyle(.primary.opacity(isHovering ? 0.12 : 0.06))))
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}
