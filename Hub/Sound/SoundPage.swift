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
            // The song goes in its player's card; on top only while the player has none.
            NowPlayingCard(playing: nowPlaying, showsSong: !volumes.apps.contains { $0.id == nowPlaying.track?.player.rawValue })
            apps
            // In the menu bar's narrow panel, the names need a line each.
            let layout = isWide ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
            layout {
                DeviceMenu(title: "Speakers", devices: speakers)
                HStack(spacing: 8) {
                    DeviceMenu(title: "Microphone", devices: microphones)
                    MuteButton(mute: mute)
                }
            }
            .padding(.horizontal, 10)
        }
    }

    @ViewBuilder private var apps: some View {
        let count = volumes.apps.count
        let columns = !isWide ? 1 : count == 4 ? 2 : min(max(count, 1), 3)
        // Beyond this many rows, the list scrolls; half a row shows that there's more.
        let rowsShown = isWide ? 2 : 3
        VStack(alignment: .leading, spacing: 6) {
            if volumes.apps.isEmpty {
                Label("Apps show up here when they play sound", systemImage: "music.note")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
            } else if count > columns * rowsShown {
                ScrollView { cards(columns: columns) }.frame(height: (AppVolumeCard.height + 8) * (Double(rowsShown) + 0.5))
            } else {
                cards(columns: columns)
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

    private func cards(columns: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(volumes.apps) {
                AppVolumeCard(app: $0, volumes: volumes, speakers: speakers, song: nowPlaying.track) { nowPlaying.send($0) }
            }
        }
    }
}

/// An app's volume, laid out like a screen on the Displays page: icon and name, a big percent, and a slider.
/// The player's card shows the song, and its buttons take the percent's place on hover. Clicking the icon mutes.
private struct AppVolumeCard: View {
    let app: SoundApp
    @ObservedObject var volumes: AppVolumes
    @ObservedObject var speakers: SoundDevices
    var song: NowPlaying.Track?
    var onSong: (NowPlaying.Command) -> Void = { _ in }
    @State private var beforeMute = 1.0
    @State private var isHovering = false

    static let height: CGFloat = 90

    private var volume: Double { volumes.volume(app.id) }
    private var hasMenu: Bool { speakers.connected.count > 1 || volumes.outputs[app.id] != nil }
    /// The title stays empty until the player has said what it plays.
    private var shownSong: NowPlaying.Track? { song?.player.rawValue == app.id ? song : nil }
    private var status: String { app.usesMicrophone ? "In call" : volume > 0 ? "\(Int((volume * 100).rounded()))%" : "Muted" }

    var body: some View {
        VStack(spacing: 10) {
            header
            HStack(spacing: 6) {
                LevelSlider(label: "\(app.name) volume", level: sliderPosition(forVolume: volume), unavailable: app.usesMicrophone ? "In call" : nil,
                            iconWidth: 30, height: 28, fill: 0.3, emptiesAtZero: true, boostFrom: sliderPosition(forVolume: 1),
                            onChange: { volumes.set(appVolume(forSliderPosition: $0), for: app.id) }) {
                    HStack {
                        Image(systemName: "speaker.fill").font(.system(size: 11)).frame(width: 30)
                        Spacer()
                        Image(systemName: "speaker.wave.3.fill").font(.system(size: 11)).frame(width: 30).foregroundStyle(.secondary)
                    }
                }
                if hasMenu { SpeakersMenu(app: app, volumes: volumes, speakers: speakers).frame(width: 30, height: 28) }
            }
        }
        .padding(10)
        .frame(height: Self.height)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
        .opacity(app.isPlaying ? 1 : 0.6)
        .onHover { isHovering = $0 }
        .help(app.usesMicrophone ? "\(app.name) is using the microphone, so its sound can't be changed now" : "")
        .accessibilityElement(children: .contain)
        .accessibilityActions {
            if let song = shownSong {
                Button("Previous") { onSong(.previous) }
                Button(song.isPlaying ? "Pause" : "Play") { onSong(.playOrPause) }
                Button("Next") { onSong(.next) }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            muteButton
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: 12.5, weight: .medium))
                if let subtitle { Text(subtitle).font(.system(size: 10.5)).foregroundStyle(.secondary) }
            }
            .lineLimit(1)
            .help(shownSong.map { [$0.title, $0.artist].filter { !$0.isEmpty }.joined(separator: "\n") } ?? app.name)
            Spacer(minLength: 4)
            if let song = shownSong, isHovering {
                SongButtons(track: song, onSong: onSong, size: 24)
            } else {
                Text(status)
                    .font(.system(size: app.usesMicrophone || volume == 0 ? 11 : 14, weight: .semibold)).monospacedDigit().fixedSize()
                    .foregroundStyle(app.usesMicrophone || volume == 0 ? AnyShapeStyle(.secondary) : volume > 1 ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary))
                    .accessibilityHidden(true)   // the slider says the same
            }
        }
        .frame(height: 32)
    }

    private var title: String {
        guard let song = shownSong, !song.title.isEmpty else { return app.name }
        return song.title
    }

    /// The artist for the song, else the speakers when they're not the Mac's.
    private var subtitle: String? {
        if let song = shownSong, !song.artist.isEmpty { return song.artist }
        guard let output = volumes.outputs[app.id], !app.usesMicrophone else { return nil }
        return speakers.name(output)
    }

    private var muteButton: some View {
        Button {
            if volume > 0 { beforeMute = volume; volumes.set(0, for: app.id) } else { volumes.set(beforeMute, for: app.id) }
        } label: {
            Image(nsImage: app.icon).resizable().frame(width: 30, height: 30)
                .saturation(volume > 0 ? 1 : 0).opacity(volume > 0 ? 1 : 0.4)
                .overlay {
                    if volume == 0 { Image(systemName: "speaker.slash.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(.red) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(app.usesMicrophone)
        .help(volume > 0 ? "Mute \(app.name)" : "Unmute \(app.name)")
        .accessibilityLabel(volume > 0 ? "Mute \(app.name)" : "Unmute \(app.name)")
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
                Rectangle().fill(app.usesMicrophone ? AnyShapeStyle(.primary.opacity(0.05))
                                 : volume > 1 ? AnyShapeStyle(Color.orange.opacity(0.45)) : AnyShapeStyle(.primary.opacity(0.16)))
                    .frame(width: volume > 0 ? Self.iconWidth + (geometry.size.width - Self.iconWidth) * sliderPosition(forVolume: volume) : 0)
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
                volume = appVolume(forSliderPosition: (drag.location.x - Self.iconWidth) / (geometry.size.width - Self.iconWidth))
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
            volume = min(max(volume + (direction == .increment ? 0.1 : -0.1), 0), maxAppVolume)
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

/// Which speakers or microphone the Mac uses, as a dropdown showing the one in use.
private struct DeviceMenu: View {
    let title: String
    @ObservedObject var devices: SoundDevices
    @State private var isHovering = false

    var body: some View {
        let current = devices.current
        Menu {
            Picker(title, selection: Binding(get: { current }, set: { if let id = $0 { devices.use(id) } })) {
                ForEach(devices.list(all: false)) { Label($0.name, systemImage: devices.symbol($0.id)).tag(String?.some($0.id)) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: current.map(devices.symbol) ?? (title == "Microphone" ? "mic.fill" : "hifispeaker.fill"))
                    .font(.system(size: 14, weight: .medium)).foregroundStyle(Color.accentColor).frame(width: 20)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.system(size: 9.5, weight: .semibold)).foregroundStyle(.secondary)
                    Text(current.map(devices.name) ?? "None").font(.system(size: 12, weight: .medium)).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(isHovering ? 0.09 : 0.06)))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .onHover { isHovering = $0 }
        .help(current.map { "\(title): \(devices.name($0))" } ?? title)
        .accessibilityLabel(title)
        .accessibilityValue(current.map(devices.name) ?? "None")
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
            Image(systemName: mute.isMuted ? "mic.slash.fill" : "mic.fill").font(.system(size: 15, weight: .medium))
                .foregroundStyle(mute.isMuted ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 10).fill(mute.isMuted ? AnyShapeStyle(note == nil ? Color.red : Color.orange)
                                                                    : AnyShapeStyle(.primary.opacity(isHovering ? 0.09 : 0.06))))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(note ?? (mute.isMuted ? "Turn the microphones on again" : "Mute all microphones"))
        .accessibilityLabel("Mute microphones")
        .accessibilityAddTraits(mute.isMuted ? .isSelected : [])
    }
}
