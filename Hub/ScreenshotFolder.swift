import AppKit
import SwiftUI

/// Settings row for where screenshots are saved. macOS keeps that folder in the Screenshot app, where other apps can't change
/// or read it, so this opens the Screenshot app's toolbar: its Options menu has Save To.
struct ScreenshotFolderRow: View {
    var body: some View {
        PanelRow(title: "Save To", symbol: "camera.viewfinder", color: .teal) {
            Button("Choose…") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"))
            }
            .controlSize(.small)
            .help("Opens the Screenshot toolbar: Options → Save To")
        }
    }
}
