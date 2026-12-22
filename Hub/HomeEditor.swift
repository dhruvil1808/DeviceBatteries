import SwiftUI
import BatteryCore
import ExtrasCore

/// Things chosen for one part of Home; empty until the user picks some. Saved as text, one per line.
struct HomeChoice: RawRepresentable {
    var ids: Set<String> = []
    init() {}
    init(rawValue: String) { ids = Set(rawValue.split(separator: "\n").map(String.init)) }
    var rawValue: String { ids.sorted().joined(separator: "\n") }
}

/// How many apps Home shows. Automatic is two rows, together with the song.
enum HomeAppCount: Int, CaseIterable {
    case automatic = -1, none, one, two, three, four
    var title: String { self == .automatic ? "Automatic" : self == .none ? "None" : "\(rawValue)" }
}

extension [DisplayItem] {
    /// The chosen batteries, or the first four; the Mac's own is in the menu bar already.
    func onHome(_ choice: HomeChoice) -> [DisplayItem] {
        let standard = filter { $0.reading.kind != .mac }.prefix(4).map(\.id)
        let shown = homeChoice(map(\.id), chosen: choice.ids, standard: standard)
        return filter { shown.contains($0.id) }
    }
}

extension Displays {
    static let keyboardName = "Keyboard"
    /// By name, since a monitor's number changes when it's connected again.
    var homeNames: [String] { monitors.map(\.name) + (keyboard == nil ? [] : [Self.keyboardName]) }
    /// The chosen screens and keyboard, or the first two.
    func onHome(_ choice: HomeChoice) -> [String] { homeChoice(homeNames, chosen: choice.ids, standard: Array(homeNames.prefix(2))) }
}

/// What's on Home, in which order, and what each part shows. In place of Home while it's being changed.
struct HomeEditor: View {
    /// For `PageStack`; not a page of its own.
    static let pageNumber = 8

    @ObservedObject var extras: Extras
    let state: PanelState
    @AppStorage("homeLayout") private var layout = HomeLayout()
    @AppStorage("homeBatteries") private var batteries = HomeChoice()
    @AppStorage("homeDisplays") private var screens = HomeChoice()
    @AppStorage("homeSong") private var showsSong = true
    @AppStorage("homeApps") private var appCount = HomeAppCount.automatic
    @State private var selected = HomePart.batteries

    private var isStandard: Bool {
        layout == HomeLayout() && batteries.ids.isEmpty && screens.ids.isEmpty && showsSong && appCount == .automatic
    }

    var body: some View {
        let parts = layout.order.filter(state.homeParts(extras).contains)
        let withOptions = parts.filter { [.batteries, .sound, .displays].contains($0) && !($0 == .batteries && state.items.isEmpty) }
        // Falls back when the selected part's feature is turned off.
        let shown = withOptions.contains(selected) ? selected : withOptions.first
        Columns {
            VStack(alignment: .leading, spacing: 8) {
                PartsCard(layout: $layout, parts: parts, withOptions: withOptions, selected: shown) { selected = $0 }
                if !isStandard {
                    Button("Reset to Standard", action: reset).controlSize(.small).padding(.horizontal, 20)
                }
            }
            switch shown {
            case .batteries:
                ChoiceCard(heading: "Batteries on Home", all: state.items.map { .init(id: $0.id, title: $0.title, symbol: $0.symbol) },
                           shown: state.items.onHome(batteries).map(\.id), limit: 8, choice: $batteries, standard: "Shows the first four until you choose.")
            case .sound:
                PanelCard(heading: "Music and Apps on Home", note: "Automatic shows two rows: the song and its volume, or two apps.") {
                    SwitchRow(title: "Song", symbol: "music.note", color: .pink, isOn: $showsSong)
                    RowDivider()
                    ChoiceRow(title: "Apps", symbol: "square.grid.2x2.fill", color: .blue, selection: $appCount,
                              choices: HomeAppCount.allCases, name: \.title)
                }
            case .displays: if let displays = extras.displays { ScreensCard(displays: displays, choice: $screens) }
            default: EmptyView()
            }
        }
    }

    private func reset() {
        layout = HomeLayout()
        batteries = HomeChoice()
        screens = HomeChoice()
        showsSong = true
        appCount = .automatic
    }
}

private struct ScreensCard: View {
    @ObservedObject var displays: Displays
    @Binding var choice: HomeChoice

    var body: some View {
        ChoiceCard(heading: "Brightness on Home",
                   all: displays.homeNames.uniqued().map { .init(id: $0, title: $0, symbol: $0 == Displays.keyboardName ? "keyboard" : "display") },
                   shown: displays.onHome(choice), limit: 4, choice: $choice, standard: "Shows the first two until you choose.")
    }
}

private extension [String] {
    /// Two monitors of the same model share a switch.
    func uniqued() -> [String] { enumerated().filter { firstIndex(of: $0.element) == $0.offset }.map(\.element) }
}

/// A switch for each thing a part can show.
private struct ChoiceCard: View {
    struct Choice: Identifiable { let id: String, title: String, symbol: String }

    let heading: String
    let all: [Choice]
    let shown: [String]
    let limit: Int
    @Binding var choice: HomeChoice
    /// While nothing is chosen.
    let standard: String

    var body: some View {
        PanelCard(heading: heading, note: choice.ids.isEmpty ? standard : nil) {
            if all.count > 7 {
                // Half a row shows that there's more.
                ScrollView { rows }.frame(height: PartsCard.rowHeight * 7.5)
            } else {
                rows
            }
        }
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(all) { item in
                let isShown = shown.contains(item.id)
                HStack(spacing: 8) {
                    Image(systemName: item.symbol).font(.system(size: 13)).frame(width: 24)
                    Text(item.title).font(.system(size: 13)).lineLimit(1)
                    Spacer(minLength: 4)
                    Toggle(item.title, isOn: Binding(get: { isShown }, set: { choice.ids = Set($0 ? shown + [item.id] : shown.filter { $0 != item.id }) }))
                        .labelsHidden().toggleStyle(.switch).controlSize(.mini)
                        // To show none, the whole part can be turned off.
                        .disabled(isShown ? shown.count == 1 : shown.count >= limit)
                }
                .padding(.horizontal, 10)
                .frame(height: PartsCard.rowHeight)
            }
        }
    }
}

/// A switch for each part. Clicking a row shows its options, and dragging moves it; the others make room.
private struct PartsCard: View {
    @Binding var layout: HomeLayout
    let parts: [HomePart]
    let withOptions: [HomePart]
    let selected: HomePart?
    let onSelect: (HomePart) -> Void
    @State private var dragged: HomePart?
    @State private var distance: CGFloat = 0
    static let rowHeight: CGFloat = 36

    var body: some View {
        let from = parts.firstIndex { $0 == dragged }
        let target = from.map { dropIndex(from: $0, distance: distance, rowHeight: Self.rowHeight, count: parts.count) }
        PanelCard(heading: "Show on Home", note: "Drag to change the order.\(withOptions.count > 1 ? " Click a row with an arrow for its options." : "")") {
            ForEach(Array(parts.enumerated()), id: \.element) { index, part in
                let isDragged = part == dragged
                let hasOptions = withOptions.contains(part) && withOptions.count > 1
                HStack(spacing: 0) {
                    Image(systemName: "line.3.horizontal").font(.system(size: 11)).foregroundStyle(.tertiary).padding(.leading, 10)
                    PanelRow(title: part.title, symbol: part.symbol, color: part.color) {
                        if hasOptions { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary) }
                        Toggle(part.title, isOn: Binding(get: { !layout.hidden.contains(part) },
                                                         set: { if $0 { layout.hidden.remove(part) } else { layout.hidden.insert(part) } }))
                            .labelsHidden().toggleStyle(.switch).controlSize(.mini)
                    }
                }
                .background {
                    let shape = RoundedRectangle(cornerRadius: 8)
                    if hasOptions, part == selected, !isDragged { shape.fill(.primary.opacity(0.1)).padding(2) }
                    // Opaque while dragged, so the rows underneath don't show through.
                    if isDragged { shape.fill(.background).shadow(color: .black.opacity(0.3), radius: 4, y: 1) }
                }
                .contentShape(Rectangle())
                .onTapGesture { if hasOptions { onSelect(part) } }
                .offset(y: isDragged ? distance : shift(index, from, target))
                .animation(isDragged || dragged == nil ? nil : .easeOut(duration: 0.15), value: target)
                .zIndex(isDragged ? 1 : 0)
                .gesture(drag(part))
                .accessibilityAction(named: "Options") { if hasOptions { onSelect(part) } }
                .accessibilityAction(named: "Move up") { layout.move(part, to: index - 1, among: parts) }
                .accessibilityAction(named: "Move down") { layout.move(part, to: index + 1, among: parts) }
            }
        }
    }

    private func shift(_ index: Int, _ from: Int?, _ target: Int?) -> CGFloat {
        guard let from, let target else { return 0 }
        if from < index, index <= target { return -Self.rowHeight }
        if target <= index, index < from { return Self.rowHeight }
        return 0
    }

    private func drag(_ part: HomePart) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { dragged = part; distance = $0.translation.height }
            .onEnded { value in
                if let from = parts.firstIndex(of: part) {
                    layout.move(part, to: dropIndex(from: from, distance: value.translation.height, rowHeight: Self.rowHeight, count: parts.count),
                                among: parts)
                }
                dragged = nil
                distance = 0
            }
    }
}

private extension HomePart {
    var title: String {
        switch self {
        case .batteries: "Batteries"
        case .sound: "Music and Apps"
        case .displays: "Brightness"
        case .microphone: "Mute Microphone"
        case .awake: "Keep Awake"
        case .timer: "Timer"
        case .cleaning: "Cleaning"
        case .speakers: "Choose Speakers"
        case .input: "Choose Microphone"
        case .shelf: "Shelf"
        }
    }

    var symbol: String {
        switch self {
        case .batteries: "battery.75percent"
        case .sound: "music.note"
        case .displays: "sun.max.fill"
        case .microphone: "mic.slash.fill"
        case .awake: "cup.and.saucer.fill"
        case .timer: "timer"
        case .cleaning: "bubbles.and.sparkles.fill"
        case .speakers: "hifispeaker.fill"
        case .input: "mic.fill"
        case .shelf: "tray.fill"
        }
    }

    var color: Color {
        switch self {
        case .batteries: .green
        case .sound: .pink
        case .displays: .orange
        case .microphone: .red
        case .awake: .brown
        case .timer: .orange
        case .cleaning: .cyan
        case .speakers: .blue
        case .input: .indigo
        case .shelf: .teal
        }
    }
}
