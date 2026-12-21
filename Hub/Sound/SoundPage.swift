import SwiftUI
import ExtrasCore

/// The panel's Sound page: app volumes, and which speakers and microphone to use. Their order is in the settings.
struct SoundPage: View {
    @ObservedObject var microphones: SoundDevices
    @ObservedObject var speakers: SoundDevices
    @ObservedObject var volumes: AppVolumes
    let mute: MicrophoneMute
    let nowPlaying: NowPlaying

    @Environment(\.isWide) private var isWide

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NowPlayingCard(playing: nowPlaying)
            columns
        }
    }

    @ViewBuilder private var columns: some View {
        if isWide {
            HStack(alignment: .top, spacing: 0) {
                apps.frame(width: 268)
                DevicePicker(title: "Speakers", devices: speakers).frame(maxWidth: .infinity)
                DevicePicker(title: "Microphone", devices: microphones, mute: mute).frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                apps
                DevicePicker(title: "Speakers", devices: speakers)
                DevicePicker(title: "Microphone", devices: microphones, mute: mute)
            }
        }
    }

    @ViewBuilder private var apps: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Apps").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).padding(.horizontal, 10)
            if volumes.apps.isEmpty {
                Label("Apps show up here when they play sound", systemImage: "music.note")
                    .font(.system(size: isWide ? 11 : 12)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.05)))
            } else if volumes.apps.count > 4 {
                // Beyond four, the list scrolls; half a row shows that there's more.
                ScrollView { rows }.frame(height: (AppVolumeRow.height + 6) * 4 + AppVolumeRow.height / 2)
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

    private var rows: some View {
        VStack(spacing: 6) {
            ForEach(volumes.apps) { app in
                AppVolumeRow(app: app,
                             volume: Binding(get: { volumes.volume(app.id) }, set: { volumes.set($0, for: app.id) }),
                             speakers: speakers,
                             output: Binding(get: { volumes.outputs[app.id] }, set: { volumes.setOutput($0, for: app.id) }))
            }
        }
    }
}

/// One wide slider with the app's icon and name inside, like the ones in Control Center. The icon mutes.
private struct AppVolumeRow: View {
    let app: SoundApp
    @Binding var volume: Double
    @ObservedObject var speakers: SoundDevices
    /// nil for the ones the Mac uses.
    @Binding var output: String?
    @State private var beforeMute = 1.0
    @State private var isHovering = false
    static let height: CGFloat = 38
    private static let iconWidth: CGFloat = 40

    var body: some View {
        HStack(spacing: 6) {
            slider
            // With one pair of speakers there's nothing to choose.
            if speakers.connected.count > 1 || output != nil { outputMenu }
        }
        .frame(height: Self.height)
        .opacity(app.isPlaying ? 1 : 0.6)
        .help(app.usesMicrophone ? "\(app.name) is using the microphone, so its sound can't be changed now" : "")
    }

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
                        Text(app.name).font(.system(size: 12.5, weight: .medium))
                        if let caption { Text(caption).font(.system(size: 10)).foregroundStyle(.secondary) }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 6)
                    Text(status).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(.secondary).padding(.trailing, 12)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                volume = min(max((drag.location.x - Self.iconWidth) / (geometry.size.width - Self.iconWidth), 0), 1)
            }, isEnabled: !app.usesMicrophone)
            .onHover { isHovering = $0 }
            .overlay(alignment: .leading) { muteButton }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(app.name) volume")
        .accessibilityValue(status)
        .accessibilityAdjustableAction { direction in
            guard !app.usesMicrophone else { return }
            volume = min(max(volume + (direction == .increment ? 0.1 : -0.1), 0), 1)
        }
        .accessibilityAction(named: volume > 0 ? "Mute" : "Unmute") { if !app.usesMicrophone { toggleMute() } }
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

    private var caption: String? {
        guard let output, !app.usesMicrophone else { return nil }
        return speakers.connected[output] == nil ? "\(speakers.name(output)), not connected" : speakers.name(output)
    }

    private func toggleMute() {
        if volume > 0 { beforeMute = volume; volume = 0 } else { volume = beforeMute }
    }

    private var outputMenu: some View {
        Menu {
            Picker("Play \(app.name) on", selection: $output) {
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
        .frame(width: 30, height: Self.height)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
        .disabled(app.usesMicrophone)
        .help("Choose speakers for \(app.name)")
        .accessibilityLabel("Speakers for \(app.name)")
    }
}

/// The connected devices; click one to use it. The one in use has a filled circle, like in macOS's Sound menu.
private struct DevicePicker: View {
    let title: String
    @ObservedObject var devices: SoundDevices
    var mute: MicrophoneMute?
    @Environment(\.isWide) private var isWide

    var body: some View {
        if isWide {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).padding(.horizontal, 7)
                list
            }
            .padding(.horizontal, 3)
        } else {
            PanelCard(heading: title) { list.padding(3) }
        }
    }

    private var list: some View {
            VStack(spacing: 0) {
                ForEach(devices.list(all: false)) { device in
                    let isCurrent = device.id == devices.current
                    Button { devices.use(device.id) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: devices.symbol(device.id)).font(.system(size: 12, weight: .medium))
                                .foregroundStyle(isCurrent ? .white : .primary)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(isCurrent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.1))))
                            Text(device.name).font(.system(size: isWide ? 12 : 13, weight: isCurrent ? .medium : .regular)).lineLimit(isWide ? 2 : 1)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 7)
                        .frame(height: 36)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PanelButtonStyle(shape: .row))
                    .help(isWide ? device.name : "")
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                }
                if let mute { MuteRow(mute: mute) }
            }
    }
}

/// Mutes all microphones; red while they are.
private struct MuteRow: View {
    @ObservedObject var mute: MicrophoneMute

    private var note: String? {
        mute.isMuted && !mute.stillOn.isEmpty ? "Except \(mute.stillOn.formatted())" : nil
    }

    var body: some View {
        Button { mute.toggle() } label: {
            HStack(spacing: 10) {
                Image(systemName: mute.isMuted ? "mic.slash.fill" : "mic.fill").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(mute.isMuted ? .white : .primary)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(mute.isMuted ? AnyShapeStyle(.red) : AnyShapeStyle(.primary.opacity(0.1))))
                VStack(alignment: .leading, spacing: 0) {
                    Text(mute.isMuted ? "Muted" : "Mute").font(.system(size: 12.5, weight: mute.isMuted ? .medium : .regular))
                    if let note { Text(note).font(.system(size: 10)).foregroundStyle(.orange).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7)
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .row))
        .help(note ?? (mute.isMuted ? "Turn the microphones on again" : "Mute all microphones"))
        .accessibilityLabel("Mute microphones")
        .accessibilityAddTraits(mute.isMuted ? .isSelected : [])
    }
}
