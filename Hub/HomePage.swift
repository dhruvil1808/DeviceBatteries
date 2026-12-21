import SwiftUI
import BatteryCore

/// The first page: every battery, and what's used most from the other pages. Parts that are turned off leave no gap.
struct HomePage: View {
    @ObservedObject var extras: Extras
    let state: PanelState
    let onOpen: (PanelPage) -> Void
    @Environment(\.isWide) private var isWide

    static let rowHeight: CGFloat = 38

    var body: some View {
        VStack(spacing: isWide ? 10 : 12) {
            if state.batteriesOn { HomeBatteries(state: state) { onOpen(.batteries) } }
            if isWide {
                let isAlone = extras.sound == nil && !showsDisplays
                HStack(alignment: .top, spacing: 8) {
                    sound.frame(width: showsDisplays ? 250 : nil)
                    displays
                    if isAlone { switches } else { VStack(spacing: 6) { switches }.frame(width: 140) }
                }
            } else {
                sound
                HStack(spacing: 6) { switches }
                displays
            }
        }
        .padding(.horizontal, isWide ? 14 : 10)
    }

    private var showsDisplays: Bool { extras.displays != nil && extras.hasDisplays }

    @ViewBuilder private var sound: some View {
        if let sound = extras.sound {
            HomeSound(playing: sound.nowPlaying, volumes: sound.volumes, speakers: sound.speakers) { onOpen(.sound) }
        }
    }

    @ViewBuilder private var displays: some View {
        if showsDisplays, let displays = extras.displays { HomeDisplays(displays: displays) }
    }

    @ViewBuilder private var switches: some View {
        // Muting belongs to these two.
        if extras.sound != nil || extras.keys != nil { MicrophoneTile(mute: extras.microphone) }
        KeepAwakeTile(awake: extras.awake)
    }
}

/// A ring for each device. Clicking opens the Batteries page.
private struct HomeBatteries: View {
    let state: PanelState
    let onOpen: () -> Void
    @Environment(\.isWide) private var isWide
    private static let room = NotchPanel.width - 28

    var body: some View {
        let items = state.items
        if items.isEmpty {
            Text("No batteries found yet").font(.system(size: 12)).foregroundStyle(.secondary).padding(.vertical, 20)
        } else if !isWide {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top), count: min(items.count, 4)), spacing: 8) { tiles(nil) }
        } else if items.count > 9 {
            // Half a ring shows that there's more.
            ScrollView(.horizontal) { HStack(alignment: .top, spacing: 0) { tiles(Self.room / 9.5) } }.frame(width: Self.room)
        } else {
            HStack(alignment: .top, spacing: 0) { tiles(min(Self.room / CGFloat(items.count), 104)) }
        }
    }

    private func tiles(_ width: CGFloat?) -> some View {
        let names = shortNames(state.items.map(\.title))
        return ForEach(Array(state.items.enumerated()), id: \.element.id) { index, item in
            let isAlert = needsCharging(item, now: state.now)
            Button(action: onOpen) {
                VStack(spacing: 2) {
                    BatteryRing(item: item, size: 44).padding(.top, 6).padding(.bottom, 3)
                    Text("\(item.level)%").font(.system(size: 13, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(isAlert ? AnyShapeStyle(LevelBand.low.color) : AnyShapeStyle(.primary))
                    Text(names[index]).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
                }
                .padding(.horizontal, 3).padding(.bottom, 4)
                .frame(width: width)
                .frame(maxWidth: width == nil ? .infinity : nil)
                .opacity(isStale(item.reading, now: state.now) ? 0.45 : 1)
                .contentShape(Rectangle())
            }
            .buttonStyle(PanelButtonStyle(shape: .row))
            .help([item.title, statusText(item, now: state.now, isAlert: isAlert), item.reading.kind == .mac ? state.timeLeft : nil]
                .compactMap { $0 }.joined(separator: "\n"))
        }
    }
}

/// The song and its volume, or else the apps that play sound.
private struct HomeSound: View {
    @ObservedObject var playing: NowPlaying
    @ObservedObject var volumes: AppVolumes
    let speakers: SoundDevices
    let onOpen: () -> Void

    private var apps: [SoundApp] {
        guard let track = playing.track else { return Array(volumes.apps.prefix(2)) }
        return [volumes.apps.first { $0.id == track.player.rawValue } ?? volumes.apps.first].compactMap { $0 }
    }

    var body: some View {
        VStack(spacing: 6) {
            SongRow(playing: playing)
            ForEach(apps) { AppVolumeRow(app: $0, volumes: volumes, speakers: speakers) }
            if apps.isEmpty, playing.track == nil {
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

/// Two sliders at most: the screens, then the keyboard if there's room.
private struct HomeDisplays: View {
    @ObservedObject var displays: Displays

    var body: some View {
        VStack(spacing: 6) {
            ForEach(displays.monitors.prefix(2)) { MonitorRow(monitor: $0, displays: displays) }
            if displays.monitors.count < 2, let keyboard = displays.keyboard { KeyboardRow(keyboard: keyboard, displays: displays) }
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

private struct MicrophoneTile: View {
    @ObservedObject var mute: MicrophoneMute

    var body: some View {
        let isPartly = mute.isMuted && !mute.stillOn.isEmpty
        Button { mute.toggle() } label: {
            HomeTile(title: "Microphone", status: isPartly ? "Partly muted" : mute.isMuted ? "Muted" : "On",
                     symbol: mute.isMuted ? "mic.slash.fill" : "mic.fill", color: mute.isMuted ? .red : nil)
        }
        .buttonStyle(.plain)
        .help(isPartly ? "Except \(mute.stillOn.formatted())" : mute.isMuted ? "Turn the microphones on again" : "Mute all microphones")
        .accessibilityLabel("Mute microphones")
        .accessibilityAddTraits(mute.isMuted ? .isSelected : [])
    }
}

private struct KeepAwakeTile: View {
    @ObservedObject var awake: KeepAwake

    var body: some View {
        let status = switch awake.state {
        case .off: "Off"
        case .on: "On"
        case .until(let end): "Until \(end.formatted(date: .omitted, time: .shortened))"
        }
        KeepAwakeChoices(awake: awake) {
            HomeTile(title: "Keep Awake", status: status, symbol: "cup.and.saucer.fill", color: awake.state == .off ? nil : .orange)
        }
    }
}
