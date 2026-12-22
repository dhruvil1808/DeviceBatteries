import SwiftUI

/// Each thing that can show beside the closed notch, with its own switch. All are on until turned off.
enum LiveItem: String, CaseIterable {
    // For a few seconds.
    case charger, headphones, batteries, volume, volumeKeys, brightness, screenshots
    // For as long as it lasts.
    case song, timer, camera, microphone, awake, cut

    var key: String { "live." + rawValue }
    var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }

    static let brief: [LiveItem] = [.charger, .headphones, .batteries, .volume, .volumeKeys, .brightness, .screenshots]
    static let lasting: [LiveItem] = [.song, .timer, .camera, .microphone, .awake, .cut]

    var title: String {
        switch self {
        case .charger: "Charger"
        case .headphones: "Headphones Connect"
        case .batteries: "Low and Full Batteries"
        case .volume: "Volume"
        case .volumeKeys: "Use the Volume Keys"
        case .brightness: "Monitor Brightness Keys"
        case .screenshots: "Screenshots"
        case .song: "Song"
        case .timer: "Timer"
        case .camera: "Camera On"
        case .microphone: "Microphone Muted"
        case .awake: "Keep Awake"
        case .cut: "Cut Files"
        }
    }

    var symbol: String {
        switch self {
        case .charger: "battery.100percent.bolt"
        case .headphones: "headphones"
        case .batteries: "battery.25percent"
        case .volume: "speaker.wave.2.fill"
        case .volumeKeys: "keyboard"
        case .brightness: "sun.max.fill"
        case .screenshots: "camera.viewfinder"
        case .song: "music.note"
        case .timer: "timer"
        case .camera: "video.fill"
        case .microphone: "mic.slash.fill"
        case .awake: "cup.and.saucer.fill"
        case .cut: "scissors"
        }
    }

    var color: Color {
        switch self {
        case .charger, .camera: .green
        case .headphones, .volume, .volumeKeys: .blue
        case .batteries, .microphone: .red
        case .brightness, .timer: .orange
        case .screenshots: .teal
        case .song: .pink
        case .awake: .brown
        case .cut: .gray
        }
    }

    var help: String? {
        switch self {
        case .volumeKeys: "Takes the volume keys from macOS, so the volume shows here instead of in macOS's own picture. Needs the shortcuts' permission."
        case .song: "While Spotify or Music plays. Clicking it opens the player."
        case .screenshots: "A small picture of a new screenshot. Clicking it puts it on the Shelf."
        default: nil
        }
    }
}

/// The Live Info page of the settings: the main switch, and one for each thing.
struct LiveInfoSettings: View {
    @AppStorage("liveInfo") private var isOn = true
    @AppStorage(LiveItem.volume.key) private var showsVolume = true

    var body: some View {
        Columns {
            VStack(alignment: .leading, spacing: 12) {
                PanelCard(note: isOn ? nil : "Nothing shows beside the notch.") {
                    SwitchRow(title: "Live Info", symbol: "sparkles", color: .indigo, isOn: $isOn)
                }
                PanelCard(heading: "For a Few Seconds") { rows(LiveItem.brief) }
            }
            PanelCard(heading: "For As Long As It Lasts", note: "The most pressing one shows when several are on.") { rows(LiveItem.lasting) }
        }
        .disabled(!isOn)
    }

    private func rows(_ items: [LiveItem]) -> some View {
        ForEach(items, id: \.self) { item in
            if item != items.first { RowDivider() }
            LiveSwitch(item: item).disabled(item == .volumeKeys && !showsVolume)
        }
    }
}

private struct LiveSwitch: View {
    let item: LiveItem
    @AppStorage private var isOn: Bool

    init(item: LiveItem) {
        self.item = item
        _isOn = AppStorage(wrappedValue: true, item.key)
    }

    var body: some View {
        SwitchRow(title: item.title, symbol: item.symbol, color: item.color, isOn: $isOn).help(item.help ?? "")
    }
}
