import SwiftUI
import BatteryCore

/// The panel's design for the notch: wide and short, with its buttons beside the notch.
struct NotchPanel: View {
    static let width: CGFloat = 640

    @ObservedObject var extras: Extras
    let state: PanelState
    let notch: CGSize
    @AppStorage("lastPage") private var page = PanelPage.batteries
    @State private var settingsPage: SettingsPage?
    @State private var reordering = false
    @AppStorage("welcomed") private var welcomed = false

    private var pages: [PanelPage] { state.pages(extras) }
    private var shownPage: PanelPage? { pages.contains(page) ? page : pages.first }
    private var shownSettings: SettingsPage? {
        settingsPage.map { state.settingsPages(extras).contains($0) ? $0 : .general }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: 2) { if welcomed { leading } }.frame(maxWidth: .infinity, alignment: .leading)
                Color.clear.frame(width: notch.width + 8)
                HStack(spacing: 2) { if welcomed { trailing } }.frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(height: max(notch.height, 30))
            .padding(.horizontal, 12)

            PageStack(current: number) {
                if !welcomed {
                    WelcomePage(extras: extras, batteriesOn: state.$batteriesOn, openAtLogin: state.$openAtLogin) {
                        welcomed = true
                        if extras.keys?.isAllowed == false { settingsPage = .shortcuts }
                    }
                    .page(20).transition(fade)
                } else if let shownSettings {
                    SettingsContent(extras: extras, state: state, page: shownSettings)
                        .padding(.horizontal, 6).padding(.top, 8).padding(.bottom, 16)
                        .page(10).transition(fade)
                } else {
                    switch shownPage {
                    case .batteries: batteries.page(0).transition(fade)
                    case .sound: sound.page(1).transition(fade)
                    case .displays:
                        if let displays = extras.displays {
                            DisplaysPage(displays: displays).frame(maxWidth: 460).frame(maxWidth: .infinity)
                                .padding(.top, 10).padding(.bottom, 20).page(2).transition(fade)
                        }
                    case .shelf: if let shelf = extras.shelf { ShelfPage(store: shelf).page(3).transition(fade) }
                    case nil: NothingOn(hasShortcuts: extras.keys != nil) { settingsPage = .general }.page(9).transition(fade)
                    }
                }
            }
        }
        .frame(width: Self.width)
        .environment(\.isWide, true)
        .background { Button("Quit", action: state.onQuit).keyboardShortcut("q").opacity(0).accessibilityHidden(true) }
        .onDisappear {
            settingsPage = nil
            reordering = false
        }
    }

    private var number: Int { !welcomed ? 20 : shownSettings != nil ? 10 : shownPage?.rawValue ?? 9 }
    private var fade: AnyTransition { .opacity.animation(.panelPage) }

    @ViewBuilder private var leading: some View {
        if let shownSettings {
            NotchButton(symbol: "chevron.left", label: "Back") { settingsPage = nil }.keyboardShortcut(.cancelAction)
            ForEach(state.settingsPages(extras), id: \.self) { choice in
                NotchButton(symbol: choice.symbol, label: choice.title, isOn: choice == shownSettings) { settingsPage = choice }
            }
        } else if reordering {
            Text("Drag to change the order").font(.system(size: 12, weight: .medium)).padding(.leading, 6)
        } else if pages.count > 1 {
            ForEach(pages, id: \.self) { choice in
                NotchButton(symbol: choice.symbol, label: choice.title, isOn: choice == shownPage) { page = choice }
            }
        } else {
            Text("MacExtras").font(.system(size: 13, weight: .semibold)).padding(.leading, 6)
        }
    }

    @ViewBuilder private var trailing: some View {
        if let shownSettings {
            Text(shownSettings.title).font(.system(size: 13, weight: .semibold)).padding(.trailing, 6)
        } else if reordering {
            Button("Done") { reordering = false }
                .font(.system(size: 12, weight: .semibold)).buttonStyle(.borderless).keyboardShortcut(.defaultAction).padding(.trailing, 6)
        } else {
            if shownPage == .batteries {
                if state.items.count > 1 { NotchButton(symbol: "arrow.left.arrow.right", label: "Change order") { reordering = true } }
                NotchButton(symbol: "arrow.clockwise", label: "Refresh now", action: state.onRefresh)
            }
            KeepAwakeMenu(awake: extras.awake)
            NotchButton(symbol: "gearshape", label: "Settings") { reordering = false; settingsPage = .general }
                .keyboardShortcut(",")
                .overlay(alignment: .topTrailing) { if let keys = extras.keys { PermissionDot(keys: keys).offset(x: -6, y: 3) } }
        }
    }

    @ViewBuilder private var batteries: some View {
        if state.items.isEmpty {
            Text("No batteries found yet").font(.system(size: 12)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.vertical, 28)
        } else {
            VStack(spacing: 8) {
                BatteryStrip(items: state.items, now: state.now, timeLeft: state.timeLeft, isEnabled: reordering, onMove: state.onMove)
                if reordering {
                    Text("Widgets show the first \(WidgetCapacity.medium) or \(WidgetCapacity.large).")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            .padding(.top, 10).padding(.bottom, 16)
        }
    }

    @ViewBuilder private var sound: some View {
        if let sound = extras.sound {
            SoundPage(microphones: sound.microphones, speakers: sound.speakers, volumes: sound.volumes, mute: extras.microphone, nowPlaying: sound.nowPlaying)
                .onAppear { sound.volumes.refresh() }
                .padding(.horizontal, 8).padding(.top, 10).padding(.bottom, 18)
        }
    }
}

/// A small button beside the notch; filled when it's the page being shown.
private struct NotchButton: View {
    let symbol: String
    let label: String
    var isOn = false
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(isOn ? 1 : 0.6))
                .frame(width: 32, height: 22)   // six of them fit beside a wide notch
                .background(Capsule().fill(.primary.opacity(isOn ? 0.18 : isHovering ? 0.1 : 0)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Rings in a row. While enabled they can be dragged sideways; the others make room.
private struct BatteryStrip: View {
    let items: [DisplayItem]
    let now: Date
    let timeLeft: String?
    let isEnabled: Bool
    let onMove: (_ id: String, _ index: Int) -> Void
    @State private var draggedID: String?
    @State private var distance: CGFloat = 0
    private static let room = NotchPanel.width - 28

    /// Beyond nine the strip scrolls, with half a ring showing that there's more.
    private var tileWidth: CGFloat { items.count > 9 ? Self.room / 9.5 : min(Self.room / CGFloat(items.count), 104) }
    private var from: Int? { items.firstIndex { $0.id == draggedID } }
    private var target: Int? {
        from.map { DisplayOrder.dropIndex(from: $0, distance: distance, rowHeight: tileWidth, count: items.count) }
    }

    var body: some View {
        if items.count > 9 {
            ScrollView(.horizontal) { row }.scrollIndicators(.automatic).frame(width: Self.room)
        } else {
            row
        }
    }

    private var row: some View {
        let hasDetail = items.contains { detail($0) != nil }
        let names = shortNames(items.map(\.title))
        return HStack(alignment: .top, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isDragged = item.id == draggedID
                tile(item, name: names[index], hasDetail: hasDetail)
                    .background {
                        if isEnabled { RoundedRectangle(cornerRadius: 12).fill(isDragged ? Color(white: 0.24) : Color(white: 0.11)).padding(.horizontal, 2) }
                    }
                    .contentShape(Rectangle())
                    .offset(x: isDragged ? distance : shift(index))
                    .animation(isDragged || draggedID == nil ? nil : .easeOut(duration: 0.15), value: target)
                    .zIndex(isDragged ? 1 : 0)
                    .gesture(drag(item), isEnabled: isEnabled)
                    .help([item.title, statusText(item, now: now, isAlert: needsCharging(item, now: now)), item.reading.kind == .mac ? timeLeft : nil].compactMap { $0 }.joined(separator: "\n"))
                    .accessibilityElement(children: .combine)
                    .accessibilityAction(named: "Move left") { onMove(item.id, index - 1) }
                    .accessibilityAction(named: "Move right") { onMove(item.id, index + 1) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)   // all tiles as tall as the tallest
    }

    private func tile(_ item: DisplayItem, name: String, hasDetail: Bool) -> some View {
        VStack(spacing: 2) {
            BatteryRing(item: item, size: 46).padding(.top, 6).padding(.bottom, 3)
            Text("\(item.level)%").font(.system(size: 13, weight: .semibold)).monospacedDigit()
                .foregroundStyle(needsCharging(item, now: now) ? AnyShapeStyle(LevelBand.low.color) : AnyShapeStyle(.primary))
            Text(name).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if hasDetail { Text(detail(item) ?? " ").font(.system(size: 9.5)).foregroundStyle(.secondary).minimumScaleFactor(0.8) }
        }
        .lineLimit(1)
        .padding(.horizontal, 3)
        .padding(.bottom, 4)
        .frame(width: tileWidth)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxHeight: .infinity, alignment: .top)
        .opacity(isStale(item.reading, now: now) ? 0.45 : 1)
    }

    /// Only what the ring can't show; charging and Low Power Mode are in its bolt and color.
    private func detail(_ item: DisplayItem) -> String? {
        showsAge(item.reading, now: now) || !item.reading.isConnected
            ? (item.reading.updatedAt == .distantPast ? "last known" : ageText(item.reading, now: now))
            : item.earbuds.map { "L \($0.left) · R \($0.right)" }   // no room for percent signs
                ?? (item.reading.kind == .mac ? timeLeft : nil)
    }

    private func shift(_ index: Int) -> CGFloat {
        guard let from, let target else { return 0 }
        if from < index, index <= target { return -tileWidth }
        if target <= index, index < from { return tileWidth }
        return 0
    }

    private func drag(_ item: DisplayItem) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { draggedID = item.id; distance = $0.translation.width }
            .onEnded { _ in
                if let from, let target, from != target { onMove(item.id, target) }
                draggedID = nil
                distance = 0
            }
    }
}
