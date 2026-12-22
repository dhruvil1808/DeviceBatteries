import AppKit
import BatteryCore
import SwiftUI

/// Draws the pictures in docs/images from the demo data, then quits:
/// `open ~/Applications/MacExtras.app --args -demo YES -renderPictures "$PWD/docs/images"`.
@MainActor
enum DocPictures {
    static var folder: URL? {
        guard Demo.isOn, let path = UserDefaults.standard.string(forKey: "renderPictures") else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    private static let gradient = LinearGradient(colors: [Color(red: 0.42, green: 0.55, blue: 0.82), Color(red: 0.64, green: 0.53, blue: 0.77)],
                                                 startPoint: .leading, endPoint: .trailing)

    static func render(hub: HubController, extras: Extras, to folder: URL) async {
        let notch = CGSize(width: 185, height: 32)
        let pages = [("notch-home", PanelPage.home), ("notch-batteries", .batteries), ("notch-sound", .sound), ("notch-displays", .displays),
                     ("notch-shelf", .shelf), ("notch-player", .home), ("notch-shortcuts", .home), ("notch-settings", .home), ("notch-customize", .home)]
        for (name, page) in pages {
            let settings: SettingsPage? = name == "notch-shortcuts" ? .shortcuts : name == "notch-settings" ? .general : nil
            let panel = PanelHost(hub: hub, reminders: hub.reminders, extras: extras, page: page, notch: notch, showsPlayer: name == "notch-player",
                                  settings: settings, isEditing: name == "notch-customize")
                .fixedSize()
                .background(IslandShape(flare: 10, radius: 24).fill(.black))
                .padding(.horizontal, 30).padding(.bottom, 20)
                .background(gradient)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            await save(panel, as: name, in: folder)
        }
        for (name, page) in [("panel-home", PanelPage.home), ("panel-batteries", .batteries), ("panel-sound", .sound)] {
            let panel = PanelHost(hub: hub, reminders: hub.reminders, extras: extras, page: page)
                .fixedSize()
                .background(Color(white: 0.17))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            await save(panel, as: name, in: folder)
        }
        await renderLive(to: folder)
    }

    /// What shows beside the closed notch, two to a row.
    private static func renderLive(to folder: URL) async {
        let good = LevelBand.good.color, low = LevelBand.low.color
        let states: [(IslandModel) -> Void] = [
            { $0.notice = Notice(symbol: "battery.100percent.bolt", level: 82, color: good) },
            { $0.notice = Notice(symbol: "airpodspro", level: 78, color: good) },
            { $0.song = .music },
            { $0.notice = Notice(symbol: "speaker.wave.2.fill", level: 45, color: .white) },
            { $0.timerEnd = .now + 301 },
            { $0.notice = Notice(symbol: "sun.max.fill", level: 62, color: .white) },
            { $0.screenshot = IslandModel.Screenshot(url: URL(fileURLWithPath: "/"), picture: Demo.artwork(), goesToShelf: true) },
            { $0.isCameraOn = true },
            { $0.isMicrophoneMuted = true },
            { $0.notice = Notice(symbol: "keyboard", level: 18, color: low) },
            { $0.awake = .until(.now + 42 * 60) },
            { $0.cutFileCount = 3 },
        ]
        let models = states.map { apply in
            let model = IslandModel()
            model.closedSize = CGSize(width: 185, height: 32)
            model.isStill = true
            apply(model)
            return model
        }
        let grid = VStack(spacing: 16) {
            ForEach(0..<models.count / 2, id: \.self) { row in
                HStack(spacing: 16) {
                    ForEach(row * 2..<row * 2 + 2, id: \.self) { index in
                        IslandView(model: models[index], panel: AnyView(EmptyView()))
                            .frame(width: 340, height: 64)
                            .background(gradient)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                }
            }
        }
        await save(grid, as: "notch-live", in: folder)
    }

    /// At twice the size, as on a Retina screen, in the dark appearance.
    private static func save(_ view: some View, as name: String, in folder: URL) async {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
        host.appearance = NSAppearance(named: .darkAqua)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentView = host
        window.setFrameOrigin(CGPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()
        // Lets the pages lay themselves out and load the icons.
        try? await Task.sleep(for: .seconds(1.5))
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        window.setContentSize(host.frame.size)
        host.layoutSubtreeIfNeeded()
        let bounds = host.bounds
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * 2), pixelsHigh: Int(bounds.height * 2),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = bounds.size
        host.cacheDisplay(in: bounds, to: rep)
        window.orderOut(nil)
        do {
            try rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("\(name).png"))
            extrasLog.info("picture \(name, privacy: .public) saved")
        } catch {
            extrasLog.error("picture \(name, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
