import SwiftUI

/// Something `PageSwitcher` can show.
protocol SwitcherPage: Hashable {
    var title: String { get }
    var symbol: String { get }
}

/// The panel's pages.
enum PanelPage: Int, CaseIterable, SwitcherPage {
    case home, batteries, sound, displays, shelf

    var title: String {
        switch self {
        case .home: "Home"
        case .batteries: "Batteries"
        case .sound: "Sound"
        case .displays: "Displays"
        case .shelf: "Shelf"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .batteries: "battery.75percent"
        case .sound: "speaker.wave.2.fill"
        case .displays: "sun.max.fill"
        case .shelf: "tray.fill"
        }
    }
}

/// Full-width page switcher with a highlight that slides to the chosen page.
struct PageSwitcher<Page: SwitcherPage>: View {
    let pages: [Page]
    @Binding var page: Page
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    var body: some View {
        // Icons go above the names when there's no room beside them.
        let isStacked = pages.count > 2
        let shape = RoundedRectangle(cornerRadius: isStacked ? 9 : 12)
        HStack(spacing: 0) {
            ForEach(pages, id: \.self) { choice in
                Button { page = choice } label: {
                    (isStacked ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 6))) {
                        Image(systemName: choice.symbol).font(.system(size: isStacked ? 13 : 11, weight: .medium)).frame(height: 15)
                        Text(choice.title).font(.system(size: isStacked ? 10.5 : 12, weight: .medium))
                    }
                    .foregroundStyle(choice == page ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: isStacked ? 40 : 24)
                    .background {
                        if choice == page {
                            shape.fill(.primary.opacity(0.14)).matchedGeometryEffect(id: "highlight", in: namespace)
                        }
                    }
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: isStacked ? 11 : 14).fill(.primary.opacity(0.06)))
        .animation(reduceMotion ? nil : .panelPage, value: page)
        .accessibilityRepresentation {
            Picker("Page", selection: $page) {
                ForEach(pages, id: \.self) { Text($0.title).tag($0) }
            }
        }
    }
}

/// A group of rows on a rounded background, like in System Settings, with an optional heading and footnote.
struct PanelCard<Content: View>: View {
    var heading: String?
    var note: String?
    var warning: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let heading {
                Text(heading).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
            }
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.05)))
            if let note {
                Text(note).font(.system(size: 10.5)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
            }
            if let warning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 10.5, weight: .medium)).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
            }
        }
        .padding(.horizontal, 10)
    }
}

/// Icon tile, title and a control.
struct PanelRow<Control: View>: View {
    let title: String
    let symbol: String
    let color: Color
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(RoundedRectangle(cornerRadius: 5).fill(color.gradient))
                .accessibilityHidden(true)
            Text(title).font(.system(size: 13)).lineLimit(1)
            Spacer(minLength: 4)
            control
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
    }
}

/// Between two `PanelRow`s; starts at their titles.
struct RowDivider: View {
    var body: some View { Divider().padding(.leading, 38) }
}

struct SwitchRow: View {
    let title: String
    let symbol: String
    let color: Color
    @Binding var isOn: Bool

    var body: some View {
        PanelRow(title: title, symbol: symbol, color: color) {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.mini)
        }
    }
}

struct ChoiceRow<Choice: Hashable>: View {
    let title: String
    let symbol: String
    let color: Color
    @Binding var selection: Choice
    let choices: [Choice]
    let name: (Choice) -> String

    var body: some View {
        PanelRow(title: title, symbol: symbol, color: color) {
            Picker(title, selection: $selection) {
                ForEach(choices, id: \.self) { Text(name($0)).tag($0) }
            }
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()
        }
    }
}

/// A slider to drag anywhere, with something drawn on it.
struct LevelSlider<Content: View>: View {
    let label: String
    let level: Double
    /// Why it can't be changed right now.
    let unavailable: String?
    /// Stays filled, so the lowest levels can be seen and reached.
    let iconWidth: CGFloat
    let height: CGFloat
    let fill: Double
    /// Shows nothing at all at the lowest level, for muted apps.
    var emptiesAtZero = false
    /// A tick at this level; above it the fill is orange, for a boosted app's volume.
    var boostFrom: Double?
    let onChange: (Double) -> Void
    @ViewBuilder let content: Content
    @State private var isHovering = false

    private var isReady: Bool { unavailable == nil }

    var body: some View {
        GeometryReader { geometry in
            let shape = RoundedRectangle(cornerRadius: height > 30 ? 10 : 8)
            ZStack(alignment: .leading) {
                shape.fill(.primary.opacity(isHovering && isReady ? 0.09 : 0.06))
                if isReady, level > 0 || !emptiesAtZero {
                    let isBoosted = boostFrom.map { level > $0 + 0.001 } ?? false
                    Rectangle().fill(isBoosted ? AnyShapeStyle(Color.orange.opacity(0.6)) : AnyShapeStyle(.primary.opacity(fill)))
                        .frame(width: iconWidth + (geometry.size.width - iconWidth) * level)
                }
                if let boostFrom {
                    Capsule().fill(.primary.opacity(0.3)).frame(width: 1.5, height: height * 0.4)
                        .offset(x: iconWidth + (geometry.size.width - iconWidth) * boostFrom)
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
        .accessibilityLabel(label)
        .accessibilityValue(unavailable ?? "\(Int((level * 100).rounded()))%")
        .accessibilityAdjustableAction { direction in
            if isReady { onChange(min(max(level + (direction == .increment ? 0.1 : -0.1), 0), 1)) }
        }
    }
}
