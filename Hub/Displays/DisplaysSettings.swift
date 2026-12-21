import SwiftUI

/// The settings' Displays page.
struct DisplaysSettings: View {
    @ObservedObject var keys: BrightnessKeys

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if keys.isOn, !keys.isAllowed { PermissionCard(title: "Brightness keys need your permission") }
            PanelCard(note: "The keyboard's brightness keys change the screen your mouse is on. Hold ⌥⇧ for smaller steps.") {
                SwitchRow(title: "Brightness Keys for Monitors", symbol: "sun.max.fill", color: .orange, isOn: $keys.isOn)
            }
        }
    }
}
