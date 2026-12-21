import SwiftUI

/// The windows in a grid, with the chosen one highlighted.
struct SwitcherView: View {
    nonisolated static let picture = CGSize(width: 184, height: 112)
    nonisolated static let tile = CGSize(width: 204, height: 160)

    @ObservedObject var switcher: WindowSwitcher
    let columns: Int
    let maxHeight: CGFloat

    var body: some View {
        let rows = (switcher.windows.count + columns - 1) / columns
        let height = CGFloat(rows) * Self.tile.height
        ScrollViewReader { scroll in
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.tile.width), spacing: 0), count: columns), spacing: 0) {
                    ForEach(Array(switcher.windows.enumerated()), id: \.element.id) { index, window in
                        SwitcherTile(window: window, preview: switcher.previews[window.id], isChosen: index == switcher.selection.index)
                            .contentShape(Rectangle())
                            .onTapGesture { switcher.choose(index) }
                    }
                }
            }
            .scrollDisabled(height <= maxHeight)
            .scrollIndicators(.never)
            .onChange(of: switcher.selection.index) { _, index in
                if switcher.windows.indices.contains(index) { scroll.scrollTo(switcher.windows[index].id) }
            }
        }
        .frame(width: CGFloat(columns) * Self.tile.width, height: min(height, maxHeight))
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.12)) }
    }
}

private struct SwitcherTile: View {
    let window: OpenWindow
    let preview: CGImage?
    let isChosen: Bool

    var body: some View {
        let icon = Image(nsImage: window.app.icon ?? NSImage()).resizable()
        VStack(spacing: 6) {
            Group {
                if let preview {
                    Image(decorative: preview, scale: 2).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(alignment: .bottomTrailing) { icon.frame(width: 32, height: 32).offset(x: 6, y: 6) }
                } else {
                    icon.frame(width: 72, height: 72)
                }
            }
            .opacity(window.isMinimized ? 0.6 : 1)
            .frame(width: SwitcherView.picture.width, height: SwitcherView.picture.height)
            HStack(spacing: 4) {
                if window.isMinimized { Image(systemName: "minus.circle.fill").font(.system(size: 10)).foregroundStyle(.secondary) }
                Text(window.name).font(.system(size: 12, weight: isChosen ? .semibold : .regular)).lineLimit(1)
            }
            .frame(width: SwitcherView.picture.width)
        }
        .frame(width: SwitcherView.tile.width - 4, height: SwitcherView.tile.height - 4)
        .background { RoundedRectangle(cornerRadius: 14).fill(.white.opacity(isChosen ? 0.2 : 0)) }
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(isChosen ? 0.7 : 0), lineWidth: 2) }
        .frame(width: SwitcherView.tile.width, height: SwitcherView.tile.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(window.name), \(window.app.localizedName ?? "")\(window.isMinimized ? ", minimized" : "")")
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }
}
