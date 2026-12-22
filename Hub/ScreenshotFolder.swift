import AppKit
import SwiftUI

/// Where macOS saves screenshots: its own setting, the same as Options in the Screenshot app (⌘⇧5).
enum ScreenshotFolder {
    private static let domain = "com.apple.screencapture" as CFString
    private static let key = "location" as CFString
    static let changed = Notification.Name("screenshotFolderChanged")

    private static var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    static var desktop: URL { home.appendingPathComponent("Desktop", isDirectory: true) }
    static var suggestions: [URL] {
        [desktop, home.appendingPathComponent("Documents", isDirectory: true), home.appendingPathComponent("Downloads", isDirectory: true),
         home.appendingPathComponent("Pictures/Screenshots", isDirectory: true)]
    }

    /// Read each time: it can be changed in the Screenshot app too.
    static var current: URL {
        CFPreferencesAppSynchronize(domain)
        guard let path = CFPreferencesCopyAppValue(key, domain) as? String, !path.isEmpty else { return desktop }
        return URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true).standardizedFileURL
    }

    static func set(_ folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        CFPreferencesSetAppValue(key, folder.path as CFString, domain)
        CFPreferencesAppSynchronize(domain)
        NotificationCenter.default.post(name: changed, object: nil)
        extrasLog.info("screenshot folder changed")
    }

    static func name(_ folder: URL) -> String {
        folder.standardizedFileURL == suggestions[3].standardizedFileURL ? "Pictures › Screenshots" : FileManager.default.displayName(atPath: folder.path)
    }

    /// Asks for another folder; nil when cancelled.
    @MainActor static func pick() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = current
        panel.prompt = "Save Here"
        panel.message = "Choose where screenshots are saved."
        NSApp.activate()
        return panel.runModal() == .OK ? panel.url : nil
    }
}

/// Settings row: where ⌘⇧3, ⌘⇧4 and ⌘⇧5 save screenshots.
struct ScreenshotFolderRow: View {
    private enum Choice: Hashable { case folder(URL), other }
    @State private var folder = ScreenshotFolder.current

    var body: some View {
        PanelRow(title: "Save To", symbol: "camera.viewfinder", color: .teal) {
            Picker("Save To", selection: selection) {
                ForEach(folders, id: \.self) { Text(ScreenshotFolder.name($0)).tag(Choice.folder($0)) }
                Divider()
                Text("Other…").tag(Choice.other)
            }
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()
        }
        .onAppear { folder = ScreenshotFolder.current }
        .onReceive(NotificationCenter.default.publisher(for: ScreenshotFolder.changed)) { _ in folder = ScreenshotFolder.current }
    }

    private var folders: [URL] {
        let suggestions = ScreenshotFolder.suggestions.map(\.standardizedFileURL)
        return suggestions.contains(folder) ? suggestions : suggestions + [folder]
    }

    private var selection: Binding<Choice> {
        Binding(get: { .folder(folder) }, set: { choice in
            switch choice {
            case .folder(let url): ScreenshotFolder.set(url)
            case .other: if let url = ScreenshotFolder.pick() { ScreenshotFolder.set(url.standardizedFileURL) }
            }
        })
    }
}
