import SwiftUI

/// The panel's two pages.
enum PanelPage: Int, CaseIterable {
    case batteries, mac

    var title: String { self == .batteries ? "Batteries" : "This Mac" }
    var symbol: String { self == .batteries ? "battery.75percent" : "laptopcomputer" }
}

/// Full-width page switcher with a highlight that slides to the chosen page.
struct PageSwitcher: View {
    @Binding var page: PanelPage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(PanelPage.allCases, id: \.self) { choice in
                Button { page = choice } label: {
                    HStack(spacing: 6) {
                        Image(systemName: choice.symbol).font(.system(size: 11, weight: .medium))
                        Text(choice.title).font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(choice == page ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 24)
                    .background {
                        if choice == page {
                            Capsule().fill(.primary.opacity(0.14)).matchedGeometryEffect(id: "highlight", in: namespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Capsule().fill(.primary.opacity(0.06)))
        .animation(reduceMotion ? nil : .panelPage, value: page)
        .accessibilityRepresentation {
            Picker("Page", selection: $page) {
                ForEach(PanelPage.allCases, id: \.self) { Text($0.title).tag($0) }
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
