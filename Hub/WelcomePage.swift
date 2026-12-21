import SwiftUI

/// Shown once, before anything else: what the app does, and a switch for each part.
struct WelcomePage: View {
    @ObservedObject var extras: Extras
    @Binding var batteriesOn: Bool
    @Binding var openAtLogin: Bool
    let onDone: () -> Void

    @Environment(\.isWide) private var isWide

    var body: some View {
        if isWide {
            HStack(spacing: 6) {
                VStack(spacing: 14) { title; done.frame(width: 180); later }.frame(maxWidth: .infinity)
                choices.frame(width: 330)
            }
            .padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 18)
        } else {
            VStack(spacing: 14) { title; choices; done; later }.padding(.top, 18).padding(.bottom, 14)
        }
    }

    private var title: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 60, height: 60)
                .accessibilityHidden(true)
            Text("Welcome to MacExtras").font(.system(size: 17, weight: .semibold))
            Text("Choose what you'd like to use.").font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }

    private var choices: some View {
        PanelCard {
            row("Batteries", "Levels of all your devices", "battery.75percent", .green, $batteriesOn)
            RowDivider()
            row("Sound", "Volume and speakers for each app", "speaker.wave.2.fill", .blue, $extras.isSoundOn)
            RowDivider()
            row("Shortcuts", "Cut files, snap windows", "command", .purple, $extras.areShortcutsOn)
            RowDivider()
            row("Displays", "Brightness of screens and keyboard", "sun.max.fill", .orange, $extras.areDisplaysOn)
            RowDivider()
            if isWide {
                row("Shelf", "Keep files you drag onto the notch", "tray.fill", .teal, $extras.isShelfOn)
                RowDivider()
            }
            row("Open at Login", "Ready when you start your Mac", "power", .gray, $openAtLogin)
        }
    }

    private var done: some View {
        Button(action: onDone) {
            Text("Get Started").font(.system(size: 13, weight: .medium)).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .keyboardShortcut(.defaultAction)
        .padding(.horizontal, 10)
    }

    private var later: some View {
        Text("You can change these later in the settings.").font(.system(size: 11)).foregroundStyle(.secondary)
    }

    private func row(_ title: String, _ detail: String, _ symbol: String, _ color: Color, _ isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 26, height: 26).background(RoundedRectangle(cornerRadius: 6).fill(color.gradient))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.mini)
        }
        .padding(.horizontal, 10)
        .frame(height: 48)
    }
}
