import SwiftUI
import ExtrasCore

/// The panel's Sound page: app volumes, and which speakers and microphone to use. Their order is in the settings.
struct SoundPage: View {
    @ObservedObject var microphones: SoundDevices
    @ObservedObject var speakers: SoundDevices
    @ObservedObject var volumes: AppVolumes

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            apps
            DevicePicker(title: "Speakers", devices: speakers)
            DevicePicker(title: "Microphones", devices: microphones)
        }
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(volumes.apps) { app in
                VolumeRow(app: app, volume: Binding(get: { volumes.volume(app.id) }, set: { volumes.set($0, for: app.id) }),
                          speakers: speakers,
                          output: Binding(get: { volumes.outputs[app.id] }, set: { volumes.setOutput($0, for: app.id) }))
            }
        }
    }

    @ViewBuilder private var apps: some View {
        PanelCard(heading: "Apps", warning: volumes.isBlocked ? "Allow MacExtras under System Audio Recording to change volumes." : nil) {
            if volumes.apps.isEmpty {
                Text("No apps are playing sound").font(.system(size: 13)).foregroundStyle(.secondary)
                    .padding(.horizontal, 10).frame(height: 36)
            }
            // Beyond four, the list scrolls; half a row shows that there's more.
            if volumes.apps.count > 4 {
                ScrollView { rows }.frame(height: VolumeRow.height * 4.5)
            } else {
                rows
            }
        }
        if volumes.isBlocked {
            Button("Open Privacy Settings…") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")!)
            }
            .controlSize(.small).padding(.horizontal, 20)
        }
    }
}

private struct VolumeRow: View {
    let app: SoundApp
    @Binding var volume: Double
    @ObservedObject var speakers: SoundDevices
    /// nil for the ones the Mac uses.
    @Binding var output: String?
    @State private var beforeMute = 1.0
    static let height: CGFloat = 34

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: app.icon).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(app.name).font(.system(size: 12))
                if let output {
                    Text(speakers.name(output)).font(.system(size: 9.5))
                        .foregroundStyle(speakers.connected[output] == nil ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint))
                }
            }
            .lineLimit(1).frame(width: 80, alignment: .leading).help(app.name)
            Slider(value: $volume, in: 0...1).controlSize(.mini).disabled(app.usesMicrophone).accessibilityLabel("\(app.name) volume")
            Text(app.usesMicrophone ? "In call" : "\(Int((volume * 100).rounded()))%").font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
                .frame(width: 38, alignment: .trailing)
            Button {
                if volume > 0 { beforeMute = volume; volume = 0 } else { volume = beforeMute }
            } label: {
                Image(systemName: volume > 0 ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 11)).frame(width: 18, height: 18).contentShape(Rectangle())
                    .foregroundStyle(volume > 0 ? .secondary : Color.red)
            }
            .buttonStyle(PanelButtonStyle(shape: .icon))
            .disabled(app.usesMicrophone)
            .help(volume > 0 ? "Mute" : "Unmute").accessibilityLabel(volume > 0 ? "Mute \(app.name)" : "Unmute \(app.name)")
            // With one pair of speakers there's nothing to choose.
            if speakers.connected.count > 1 || output != nil { outputMenu }
        }
        .padding(.horizontal, 10)
        .frame(height: Self.height)
        .opacity(app.isPlaying ? 1 : 0.6)
        .help(app.usesMicrophone ? "\(app.name) is using the microphone, so its sound can't be changed now" : "")
    }
}

private extension VolumeRow {
    var outputMenu: some View {
        Menu {
            Picker("Play \(app.name) on", selection: $output) {
                Text("Same as Mac").tag(String?.none)
                ForEach(speakers.list(all: false)) { Text($0.name).tag(String?.some($0.id)) }
                if let output, speakers.connected[output] == nil {
                    Text("\(speakers.name(output)) (not connected)").tag(String?.some(output))
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "hifispeaker.fill").font(.system(size: 11))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(output == nil ? .secondary : .accentColor)
        .frame(width: 18)
        .disabled(app.usesMicrophone)
        .help("Choose speakers for \(app.name)")
        .accessibilityLabel("Speakers for \(app.name)")
    }
}

/// The connected devices; click one to use it.
private struct DevicePicker: View {
    let title: String
    @ObservedObject var devices: SoundDevices

    var body: some View {
        PanelCard(heading: title) {
            ForEach(devices.list(all: false)) { device in
                let isCurrent = device.id == devices.current
                Button { devices.use(device.id) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.tint)
                            .opacity(isCurrent ? 1 : 0).frame(width: 14)
                        Text(device.name).font(.system(size: 13)).lineLimit(1)
                        Spacer(minLength: 4)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PanelButtonStyle(shape: .row))
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
    }
}
