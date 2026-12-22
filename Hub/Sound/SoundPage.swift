import SwiftUI
import ExtrasCore

/// The panel's Sound page: app volumes, and which speakers and microphone to use. Their order is in the settings.
struct SoundPage: View {
    @ObservedObject var microphones: SoundDevices
    @ObservedObject var speakers: SoundDevices
    @ObservedObject var volumes: AppVolumes
    let mute: MicrophoneMute
    @ObservedObject var nowPlaying: NowPlaying

    @Environment(\.isWide) private var isWide

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The song goes in its player's row; on top only while the player has none.
            NowPlayingCard(playing: nowPlaying, showsSong: !volumes.apps.contains { $0.id == nowPlaying.track?.player.rawValue })
            apps
            let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
            layout {
                DevicePicker(title: "Speakers", devices: speakers)
                DevicePicker(title: "Microphone", devices: microphones, mute: mute)
            }
            .padding(.horizontal, 10)
        }
    }

    private var columns: Int { isWide ? 2 : 1 }
    /// Beyond this many rows, the list scrolls; half a row shows that there's more.
    private var rowsShown: Int { 4 }

    @ViewBuilder private var apps: some View {
        VStack(alignment: .leading, spacing: 6) {
            if volumes.apps.isEmpty {
                Label("Apps show up here when they play sound", systemImage: "music.note")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).frame(height: AppVolumeRow.height)
                    .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
            } else if volumes.apps.count > columns * rowsShown {
                ScrollView { rows }.frame(height: (AppVolumeRow.height + 6) * (Double(rowsShown) + 0.5))
            } else {
                rows
            }
            if volumes.isBlocked {
                Label("Allow MacExtras under System Audio Recording to change apps' sound.", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 10.5, weight: .medium)).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10)
                Button("Open Privacy Settings…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")!)
                }
                .controlSize(.small).padding(.horizontal, 10)
            }
        }
        .padding(.horizontal, 10)
    }

    /// The same rows as on Home: the song's buttons show on hover in its player's row.
    private var rows: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 6) {
            ForEach(volumes.apps) {
                AppVolumeRow(app: $0, volumes: volumes, speakers: speakers, song: nowPlaying.track) { nowPlaying.send($0) }
            }
        }
    }
}

/// Which speakers an app plays on.
private struct SpeakersMenu: View {
    let app: SoundApp
    @ObservedObject var volumes: AppVolumes
    @ObservedObject var speakers: SoundDevices

    /// nil for the ones the Mac uses.
    private var output: String? { volumes.outputs[app.id] }

    var body: some View {
        Menu {
            Picker("Play \(app.name) on", selection: Binding(get: { output }, set: { volumes.setOutput($0, for: app.id) })) {
                Text("Same as Mac").tag(String?.none)
                ForEach(speakers.list(all: false)) { Label($0.name, systemImage: speakers.symbol($0.id)).tag(String?.some($0.id)) }
                if let output, speakers.connected[output] == nil {
                    Text("\(speakers.name(output)) (not connected)").tag(String?.some(output))
                }
            }
            .pickerStyle(.inline)
        } label: {
            // The device it plays on, so there's no second speaker button to mix up with mute.
            Image(systemName: (output ?? speakers.current).map(speakers.symbol) ?? "hifispeaker.fill").font(.system(size: 13))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(output == nil ? .secondary : .accentColor)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 8).fill(.primary.opacity(0.06)))
        .disabled(app.usesMicrophone)
        .help(output.map { "Plays on \(speakers.name($0))\(speakers.connected[$0] == nil ? ", which isn't connected" : "")" } ?? "Choose speakers for \(app.name)")
        .accessibilityLabel("Speakers for \(app.name)")
    }
}

/// One wide slider with the app's icon and name inside, like the ones in Control Center. The icon mutes.
struct AppVolumeRow: View {
    let app: SoundApp
    @ObservedObject var volumes: AppVolumes
    @ObservedObject var speakers: SoundDevices
    /// The song, shown in place of the app's name when this app plays it.
    var song: NowPlaying.Track?
    var onSong: (NowPlaying.Command) -> Void = { _ in }
    @State private var beforeMute = 1.0
    @State private var isHovering = false
    static let height: CGFloat = 38
    private static let iconWidth: CGFloat = 40

    private var volume: Double {
        get { volumes.volume(app.id) }
        nonmutating set { volumes.set(newValue, for: app.id) }
    }
    /// nil for the ones the Mac uses.
    private var output: String? { volumes.outputs[app.id] }

    var body: some View {
        HStack(spacing: 6) {
            slider
            // With one pair of speakers there's nothing to choose.
            if speakers.connected.count > 1 || output != nil { SpeakersMenu(app: app, volumes: volumes, speakers: speakers).frame(width: 30, height: Self.height) }
        }
        .frame(height: Self.height)
        .opacity(app.isPlaying ? 1 : 0.6)
        .help(app.usesMicrophone ? "\(app.name) is using the microphone, so its sound can't be changed now"
              : shownSong.map { [$0.title, $0.artist].filter { !$0.isEmpty }.joined(separator: "\n") } ?? "")
    }

    /// The title stays empty until the player has said what it plays.
    private var shownSong: NowPlaying.Track? { song?.player.rawValue == app.id ? song : nil }
    /// The song's buttons take the percent's place on hover.
    private var showsSongButtons: Bool { shownSong != nil && isHovering }

    private var slider: some View {
        GeometryReader { geometry in
            let shape = RoundedRectangle(cornerRadius: 10)
            ZStack(alignment: .leading) {
                shape.fill(.primary.opacity(isHovering && !app.usesMicrophone ? 0.09 : 0.06))
                // The icon stays outside the range, so the lowest volumes can be seen and reached.
                Rectangle().fill(.primary.opacity(app.usesMicrophone ? 0.05 : 0.16))
                    .frame(width: volume > 0 ? Self.iconWidth + (geometry.size.width - Self.iconWidth) * volume : 0)
                HStack(spacing: 0) {
                    Color.clear.frame(width: Self.iconWidth)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(shownSong.map { $0.title.isEmpty ? app.name : $0.title } ?? app.name).font(.system(size: 12.5, weight: .medium))
                        if let subtitle { Text(subtitle).font(.system(size: 10)).foregroundStyle(.secondary) }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 6)
                    if showsSongButtons {
                        // Room for the song's buttons, so they don't cover the title.
                        Color.clear.frame(width: SongButtons.width() + 6)
                    } else {
                        Text(status).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(.secondary).padding(.trailing, 12)
                    }
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                volume = min(max((drag.location.x - Self.iconWidth) / (geometry.size.width - Self.iconWidth), 0), 1)
            }, isEnabled: !app.usesMicrophone)
            .overlay(alignment: .leading) { muteButton }
            .overlay(alignment: .trailing) { songButtons }
            .onHover { isHovering = $0 }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(app.name) volume")
        .accessibilityValue(status)
        .accessibilityAdjustableAction { direction in
            guard !app.usesMicrophone else { return }
            volume = min(max(volume + (direction == .increment ? 0.1 : -0.1), 0), 1)
        }
        .accessibilityAction(named: volume > 0 ? "Mute" : "Unmute") { if !app.usesMicrophone { toggleMute() } }
        .accessibilityActions {
            if let song = shownSong {
                Button("Previous") { onSong(.previous) }
                Button(song.isPlaying ? "Pause" : "Play") { onSong(.playOrPause) }
                Button("Next") { onSong(.next) }
            }
        }
    }

    @ViewBuilder private var songButtons: some View {
        if let song = shownSong, showsSongButtons {
            SongButtons(track: song, onSong: onSong)
                .padding(.trailing, 6)
                .frame(height: Self.height)
                .contentShape(Rectangle())
        }
    }

    private var muteButton: some View {
        Button(action: toggleMute) {
            Image(nsImage: app.icon).resizable().frame(width: 24, height: 24)
                .opacity(volume > 0 ? 1 : 0.35)
                .overlay {
                    if volume == 0 {
                        Image(systemName: "speaker.slash.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(.red)
                    }
                }
                .frame(width: Self.iconWidth, height: Self.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(app.usesMicrophone)
        .help(volume > 0 ? "Mute \(app.name)" : "Unmute \(app.name)")
    }

    private var status: String {
        app.usesMicrophone ? "In call" : volume > 0 ? "\(Int((volume * 100).rounded()))%" : "Muted"
    }

    /// With a song: its artist, then the speakers when they're not the Mac's.
    private var subtitle: String? {
        guard let song = shownSong else { return caption }
        let parts = [song.artist, caption ?? ""].filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var caption: String? {
        guard let output, !app.usesMicrophone else { return nil }
        return speakers.connected[output] == nil ? "\(speakers.name(output)), not connected" : speakers.name(output)
    }

    private func toggleMute() {
        if volume > 0 { beforeMute = volume; volume = 0 } else { volume = beforeMute }
    }
}

/// The connected devices as small chips that wrap; click one to use it. The one in use is filled.
private struct DevicePicker: View {
    let title: String
    @ObservedObject var devices: SoundDevices
    var mute: MicrophoneMute?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let mute { MuteButton(mute: mute) }
            }
            .frame(height: 20)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(devices.list(all: false)) { device in
                    let isCurrent = device.id == devices.current
                    Button { devices.use(device.id) } label: {
                        DeviceChip(name: device.name, symbol: devices.symbol(device.id), isCurrent: isCurrent)
                    }
                    .buttonStyle(.plain)
                    .help(device.name)
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
    }
}

/// A device's symbol and name on one line; filled with the accent color while it's in use.
private struct DeviceChip: View {
    let name: String
    let symbol: String
    let isCurrent: Bool
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium)).frame(width: 16)
            Text(name).font(.system(size: 11.5, weight: isCurrent ? .semibold : .regular)).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
        }
        .foregroundStyle(isCurrent ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(isCurrent ? AnyShapeStyle(Color.accentColor.gradient) : AnyShapeStyle(.primary.opacity(isHovering ? 0.12 : 0.07))))
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onHover { isHovering = $0 }
    }
}

/// Mutes all microphones; red while they are.
private struct MuteButton: View {
    @ObservedObject var mute: MicrophoneMute
    @State private var isHovering = false

    private var note: String? {
        mute.isMuted && !mute.stillOn.isEmpty ? "Except \(mute.stillOn.formatted())" : nil
    }

    var body: some View {
        Button { mute.toggle() } label: {
            Label(note ?? (mute.isMuted ? "Muted" : "Mute"), systemImage: mute.isMuted ? "mic.slash.fill" : "mic.fill")
                .font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
                .foregroundStyle(mute.isMuted ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                .padding(.horizontal, 8)
                .frame(height: 20)
                .background(Capsule().fill(mute.isMuted ? AnyShapeStyle(note == nil ? Color.red : Color.orange)
                                           : AnyShapeStyle(.primary.opacity(isHovering ? 0.12 : 0.07))))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(note ?? (mute.isMuted ? "Turn the microphones on again" : "Mute all microphones"))
        .accessibilityLabel("Mute microphones")
        .accessibilityAddTraits(mute.isMuted ? .isSelected : [])
    }
}
