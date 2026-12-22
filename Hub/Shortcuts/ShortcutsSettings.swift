import SwiftUI
import ExtrasCore

/// The settings' Shortcuts page: a switch for each one.
struct ShortcutsSettings: View {
    @ObservedObject var keys: KeyListener
    @AppStorage("switcherPreviews") private var showsPreviews = false
    @State private var canRecord = CGPreflightScreenCaptureAccess()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !keys.isAllowed {
                PermissionCard(title: "Shortcuts need your permission")
            }
            Columns {
                VStack(alignment: .leading, spacing: 12) {
                    card("In Finder", [.cut, .open, .trash], note: keys.cutFileCount > 0 ? cutNote : nil)
                    windows
                }
                card("Anywhere", [.finder, .desktop, .lock, .screenshot, .activity, .microphone] + (hasClipboard ? [.clipboard] : []),
                     note: "⌘ stands in for the Windows key, and these take its usual jobs in every app. ⌘V and ⌘M stay Paste and Minimize, so those two use ⌃⌥.")
            }
        }
    }

    /// Older versions have no clipboard history to open.
    private var hasClipboard: Bool { if #available(macOS 26, *) { true } else { false } }

    private var cutNote: String {
        keys.cutFileCount == 1 ? "1 item cut. ⌘V moves it." : "\(keys.cutFileCount) items cut. ⌘V moves them."
    }

    @ViewBuilder private var windows: some View {
        let needsPermission = showsPreviews && keys.enabled.contains(.windows) && !canRecord
        PanelCard(heading: "Windows", warning: needsPermission ? "Previews need the Screen Recording permission. Nothing is saved." : nil) {
            rows([.snap, .windows])
            if keys.enabled.contains(.windows) {
                RowDivider()
                SwitchRow(title: "Show Previews", symbol: "photo.fill", color: .teal, isOn: $showsPreviews)
                    .help("Shows what's in each window, not only the app's icon")
            }
        }
        .onChange(of: showsPreviews) { _, on in if on, !canRecord { canRecord = CGRequestScreenCaptureAccess() } }
        if needsPermission {
            Button("Open Privacy Settings…") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
            }
            .controlSize(.small).padding(.horizontal, 20)
        }
    }

    private func card(_ heading: String, _ shortcuts: [Shortcut], note: String?) -> some View {
        PanelCard(heading: heading, note: note) { rows(shortcuts) }
    }

    private func rows(_ shortcuts: [Shortcut]) -> some View {
        ForEach(shortcuts, id: \.self) { shortcut in
            if shortcut != shortcuts.first { RowDivider() }
            PanelRow(title: shortcut.title, symbol: shortcut.symbol, color: shortcut.color) {
                Text(shortcut.keys).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize()
                Toggle(shortcut.title, isOn: Binding(
                    get: { keys.enabled.contains(shortcut) },
                    set: { if $0 { keys.enabled.insert(shortcut) } else { keys.enabled.remove(shortcut) } }))
                    .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            }
        }
    }
}

/// macOS has one permission for shortcuts, brightness keys and moving windows.
struct PermissionCard: View {
    let title: String
    var body: some View {
        PanelCard {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(.orange)
                Text("Add or turn on MacExtras in Privacy & Security, under the permission to control your Mac. What you type is never saved.")
                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Button("Open Privacy Settings…") {
                    AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
                .controlSize(.small)
            }
            .padding(10)
        }
    }
}

private extension Shortcut {
    var title: String {
        switch self {
        case .cut: "Cut and Paste Files"
        case .open: "Open and Rename"
        case .trash: "Move to Trash"
        case .snap: "Snap Windows"
        case .finder: "Open Finder"
        case .desktop: "Show Desktop"
        case .lock: "Lock Screen"
        case .screenshot: "Copy Screenshot"
        case .activity: "Activity Monitor"
        case .microphone: "Mute Microphone"
        case .clipboard: "Clipboard History"
        case .windows: "Switch Windows"
        }
    }

    var keys: String {
        switch self {
        case .cut: "⌘X ⌘V"
        case .open: "Enter, F2"
        case .trash: "Delete"
        case .snap: "⌘ ← → ↑ ↓"
        case .finder: "⌘E"
        case .desktop: "⌘D"
        case .lock: "⌘L"
        case .screenshot: "⌘⇧S"
        case .activity: "⌘Esc"
        case .microphone: "⌃⌥M"
        case .clipboard: "⌃⌥V"
        case .windows: "⌥Tab"
        }
    }

    var symbol: String {
        switch self {
        case .cut: "scissors"
        case .open: "return"
        case .trash: "trash.fill"
        case .snap: "rectangle.split.2x1.fill"
        case .finder: "folder.fill"
        case .desktop: "desktopcomputer"
        case .lock: "lock.fill"
        case .screenshot: "camera.viewfinder"
        case .activity: "chart.bar.fill"
        case .microphone: "mic.slash.fill"
        case .clipboard: "list.clipboard.fill"
        case .windows: "macwindow.on.rectangle"
        }
    }

    var color: Color {
        switch self {
        case .cut: .orange
        case .open, .finder, .clipboard: .blue
        case .trash, .microphone: .red
        case .snap: .purple
        case .desktop: .teal
        case .windows: .indigo
        case .lock: .gray
        case .screenshot: .indigo
        case .activity: .green
        }
    }
}
