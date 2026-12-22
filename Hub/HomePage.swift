import SwiftUI
import BatteryCore
import ExtrasCore

/// The first page: the top batteries, and what's used most from the other pages. `HomeEditor` changes what's on it.
struct HomePage: View {
    @ObservedObject var extras: Extras
    let state: PanelState
    let onOpen: (PanelPage) -> Void
    @AppStorage("homeLayout") private var layout = HomeLayout()
    @Environment(\.isWide) private var isWide

    static let rowHeight: CGFloat = 38

    var body: some View {
        let available = state.homeParts(extras)
        let columns = layout.columns(of: available)
        VStack(spacing: isWide ? 10 : 12) {
            if columns.isEmpty {
                Text("Nothing is on Home").font(.system(size: 12)).foregroundStyle(.secondary).padding(.vertical, 20)
            } else if isWide {
                ForEach(layout.rows(of: available), id: \.self) { row in
                    HStack(alignment: .top, spacing: Self.gap) {
                        ForEach(row, id: \.self) { column in
                            // Alone, the small buttons go side by side.
                            stack(column, isVertical: row.count > 1).frame(width: width(of: column, in: row))
                        }
                    }
                }
            } else {
                ForEach(narrowRows(columns), id: \.self) { row in
                    if row[0][0].isButton {
                        // The buttons side by side, all in one row.
                        HStack(spacing: 6) { ForEach(row.flatMap { $0 }, id: \.self) { part($0) } }
                    } else {
                        stack(row[0], isVertical: false)
                    }
                }
            }
        }
        .padding(.horizontal, isWide ? 14 : 10)
    }

    private static let gap: CGFloat = 8

    /// Buttons are square; the others share the rest of the row, with more room for what needs it.
    private func width(of column: [HomePart], in row: [[HomePart]]) -> CGFloat {
        if column[0].isButton { return Self.rowHeight }
        let others = row.filter { !$0[0].isButton }
        let room = NotchPanel.width - 28 - Self.gap * CGFloat(row.count - 1) - CGFloat(row.count - others.count) * Self.rowHeight
        return room * column[0].share / others.map { $0[0].share }.reduce(0, +)
    }

    /// In the menu bar each column is a row, except the buttons, which share one.
    private func narrowRows(_ columns: [[HomePart]]) -> [[[HomePart]]] {
        columns.reduce(into: []) { rows, column in
            if column[0].isButton, let last = rows.last, last[0][0].isButton { rows[rows.count - 1].append(column) }
            else { rows.append([column]) }
        }
    }

    private func stack(_ parts: [HomePart], isVertical: Bool) -> some View {
        let layout = isVertical ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
        return layout { ForEach(parts, id: \.self) { part($0) } }
    }

    /// The Sound page's parts, or nothing while it's turned off.
    @ViewBuilder private func withSound(@ViewBuilder _ content: (Sound) -> some View) -> some View {
        if let sound = extras.sound { content(sound) }
    }

    @ViewBuilder private func part(_ part: HomePart) -> some View {
        switch part {
        case .batteries: HomeBatteries(state: state) { onOpen(.batteries) }
        case .sound:
            withSound { HomeSound(playing: $0.nowPlaying, volumes: $0.volumes, speakers: $0.speakers) { onOpen(.sound) } }
        case .displays: if let displays = extras.displays { HomeDisplays(displays: displays) }
        case .microphone: MicrophoneButton(mute: extras.microphone)
        case .awake: KeepAwakeChoices(awake: extras.awake) { KeepAwakeFace(awake: extras.awake) }
        case .timer: TimerChoices(timer: extras.timer) { TimerFace(timer: extras.timer) }
        case .cleaning: CleaningChoices(cleaning: extras.cleaning) { HomeButtonFace(symbol: "bubbles.and.sparkles.fill", color: nil) }
        case .speakers: withSound { DeviceTile(title: "Speakers", devices: $0.speakers) }
        case .input: withSound { DeviceTile(title: "Input", devices: $0.microphones) }
        case .shelf: if let shelf = extras.shelf { ShelfPage(store: shelf) }
        }
    }
}

/// Drawings of the chosen devices, or the first ones. Clicking opens the Batteries page, which has all of them.
private struct HomeBatteries: View {
    let state: PanelState
    let onOpen: () -> Void
    @AppStorage("homeBatteries") private var chosen = HomeChoice()
    @Environment(\.isWide) private var isWide

    var body: some View {
        let items = state.items.onHome(chosen)
        let columns = isWide ? 8 : 4
        if state.items.isEmpty {
            Text("No batteries found yet").font(.system(size: 12)).foregroundStyle(.secondary).padding(.vertical, 20)
        } else if !items.isEmpty {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top), count: min(items.count, columns)), spacing: 8) { tiles(items) }
        }
    }

    private func tiles(_ items: [DisplayItem]) -> some View {
        let names = shortNames(items.map(\.title))
        return ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            let isAlert = needsCharging(item, now: state.now)
            Button(action: onOpen) {
                VStack(spacing: 3) {
                    DeviceDrawing(item: item).scaleEffect(isWide ? 0.9 : 0.8).frame(width: 60, height: isWide ? 50 : 44).padding(.top, 6)
                    // Name and level on one line keep the tile short; the level is never cut, the name may be.
                    HStack(spacing: isWide ? 4 : 2) {
                        Text(names[index]).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
                        HStack(spacing: 1) {
                            if item.isCharging == true { Image(systemName: "bolt.fill").font(.system(size: 9)).foregroundStyle(LevelBand.good.color) }
                            Text("\(item.level)%").font(.system(size: 11.5, weight: .semibold)).monospacedDigit()
                                .foregroundStyle(isAlert ? AnyShapeStyle(LevelBand.low.color) : AnyShapeStyle(.primary))
                        }
                        .fixedSize()
                    }
                }
                .padding(.horizontal, 3).padding(.bottom, 4)
                .frame(maxWidth: .infinity)
                .opacity(isStale(item.reading, now: state.now) ? 0.45 : 1)
                .contentShape(Rectangle())
            }
            .buttonStyle(PanelButtonStyle(shape: .row))
            .help([item.title, statusText(item, now: state.now, isAlert: isAlert)].compactMap { $0 }.joined(separator: "\n"))
        }
    }
}

/// The song and its volume, or else the apps that play sound.
private struct HomeSound: View {
    @ObservedObject var playing: NowPlaying
    @ObservedObject var volumes: AppVolumes
    let speakers: SoundDevices
    let onOpen: () -> Void
    @AppStorage("homeSong") private var showsSong = true
    @AppStorage("homeApps") private var count = HomeAppCount.automatic

    private var rows: (song: HomeSong, apps: [String]) {
        homeSoundRows(apps: volumes.apps.map(\.id), player: showsSong ? playing.track?.player.rawValue : nil,
                      count: count == .automatic ? nil : count.rawValue)
    }

    var body: some View {
        let rows = rows
        let apps = rows.apps.compactMap { id in volumes.apps.first { $0.id == id } }
        VStack(spacing: 6) {
            switch rows.song {
            case .none: EmptyView()
            case .alone: SongRow(playing: playing)
            case .withVolume:
                if let track = playing.track, let app = volumes.apps.first(where: { $0.id == track.player.rawValue }) {
                    AppVolumeRow(app: app, volumes: volumes, speakers: speakers, song: track) { playing.send($0) }
                }
            }
            ForEach(apps) { AppVolumeRow(app: $0, volumes: volumes, speakers: speakers) }
            if apps.isEmpty, rows.song == .none {
                Button(action: onOpen) {
                    Label("Nothing is playing", systemImage: "music.note").font(.system(size: 12)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).frame(height: HomePage.rowHeight)
                        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
                }
                .buttonStyle(.plain).help("Open Sound")
            }
            if playing.isBlocked || volumes.isBlocked {
                Button(action: onOpen) {
                    Label("Needs your permission", systemImage: "exclamationmark.triangle.fill").font(.system(size: 10.5, weight: .medium)).foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear { volumes.refresh() }
    }
}

/// The chosen screens and keyboard, or the first two.
private struct HomeDisplays: View {
    @ObservedObject var displays: Displays
    @AppStorage("homeDisplays") private var chosen = HomeChoice()

    var body: some View {
        VStack(spacing: 6) {
            let shown = displays.onHome(chosen)
            ForEach(displays.monitors.filter { shown.contains($0.name) }) { MonitorRow(monitor: $0, displays: displays) }
            if shown.contains(Displays.keyboardName), let keyboard = displays.keyboard { KeyboardRow(keyboard: keyboard, displays: displays) }
        }
        .frame(maxWidth: .infinity)
        .followsBrightness(displays)
    }
}

/// An icon in a circle, a name and what it's doing; colored while it's on.
private struct HomeTile: View {
    let title: String
    let status: String
    let symbol: String
    /// nil while it's off.
    let color: Color?
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium)).foregroundStyle(color == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
                .frame(width: 26, height: 26)
                .background(Circle().fill(color.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary.opacity(0.12))))
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: 12, weight: .medium))
                Text(status).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity).frame(height: HomePage.rowHeight)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(isHovering ? 0.1 : 0.06)))
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
    }
}

/// A square button on Home with only a symbol, or a short text such as the time left. Filled in its colour while on.
private struct HomeButtonFace: View {
    let symbol: String
    var text: String?
    /// nil while it's off.
    let color: Color?
    @State private var isHovering = false
    @Environment(\.isWide) private var isWide

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(color.map { AnyShapeStyle($0.opacity(isHovering ? 0.8 : 0.95)) } ?? AnyShapeStyle(.primary.opacity(isHovering ? 0.1 : 0.06)))
            if let text {
                Text(text).font(.system(size: 11, weight: .semibold).monospacedDigit()).minimumScaleFactor(0.7).lineLimit(1).padding(.horizontal, 2)
            } else {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium))
            }
        }
        .foregroundStyle(color == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
        // Square beside the notch; in the menu bar the buttons share a row.
        .frame(width: isWide ? HomePage.rowHeight : nil, height: HomePage.rowHeight)
        .frame(maxWidth: isWide ? nil : .infinity)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
    }
}

private struct MicrophoneButton: View {
    @ObservedObject var mute: MicrophoneMute

    var body: some View {
        let isPartly = mute.isMuted && !mute.stillOn.isEmpty
        Button { mute.toggle() } label: {
            HomeButtonFace(symbol: mute.isMuted ? "mic.slash.fill" : "mic.fill", color: isPartly ? .orange : mute.isMuted ? .red : nil)
        }
        .buttonStyle(.plain)
        .help(isPartly ? "Partly muted, except \(mute.stillOn.formatted())" : mute.isMuted ? "Muted. Click to turn the microphones on again" : "Mute all microphones")
        .accessibilityLabel("Mute microphones")
        .accessibilityAddTraits(mute.isMuted ? .isSelected : [])
    }
}

private struct KeepAwakeFace: View {
    @ObservedObject var awake: KeepAwake
    var body: some View { HomeButtonFace(symbol: "cup.and.saucer.fill", color: awake.state == .off ? nil : .orange) }
}

/// The time left while it runs.
private struct TimerFace: View {
    @ObservedObject var timer: CountdownTimer

    var body: some View {
        switch timer.state {
        case .off: HomeButtonFace(symbol: "timer", color: nil)
        case .done: HomeButtonFace(symbol: "bell.fill", color: .orange)
        case .running(let end):
            TimelineView(.periodic(from: .now, by: 1)) { context in
                HomeButtonFace(symbol: "timer", text: timerText(end.timeIntervalSince(context.date)), color: .orange)
            }
        }
    }
}

/// Which speakers or microphone the Mac uses; click to choose.
private struct DeviceTile: View {
    let title: String
    @ObservedObject var devices: SoundDevices

    var body: some View {
        Menu {
            Picker(title, selection: Binding(get: { devices.current }, set: { if let id = $0 { devices.use(id) } })) {
                ForEach(devices.list(all: false)) { Label($0.name, systemImage: devices.symbol($0.id)).tag(String?.some($0.id)) }
            }
            .pickerStyle(.inline)
        } label: {
            HomeTile(title: title, status: devices.current.map(devices.name) ?? "None", symbol: devices.current.map(devices.symbol) ?? "hifispeaker.fill", color: nil)
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help(devices.current.map(devices.name) ?? title)
        .accessibilityLabel(title)
        .accessibilityValue(devices.current.map(devices.name) ?? "None")
    }
}
