import AppKit
import SwiftUI

/// Draws the pictures in docs/images from the demo data, then quits:
/// `open ~/Applications/MacExtras.app --args -demo YES -renderPictures "$PWD/docs/images"`.
@MainActor
enum DocPictures {
    static var folder: URL? {
        guard Demo.isOn, let path = UserDefaults.standard.string(forKey: "renderPictures") else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    static func render(hub: HubController, extras: Extras, to folder: URL) async {
        let notch = CGSize(width: 185, height: 32)
        let pictures = [("notch-home", PanelPage.home), ("notch-batteries", .batteries), ("notch-sound", .sound), ("notch-displays", .displays),
                        ("notch-shelf", .shelf), ("notch-player", .home), ("notch-shortcuts", .home)]
        for (name, page) in pictures {
            let panel = PanelHost(hub: hub, reminders: hub.reminders, extras: extras, page: page, notch: notch, showsPlayer: name == "notch-player",
                                  settings: name == "notch-shortcuts" ? .shortcuts : nil)
                .fixedSize()
                .background(IslandShape(flare: 10, radius: 24).fill(.black))
                .padding(.horizontal, 30).padding(.bottom, 20)
                .background(LinearGradient(colors: [Color(red: 0.42, green: 0.55, blue: 0.82), Color(red: 0.64, green: 0.53, blue: 0.77)],
                                           startPoint: .leading, endPoint: .trailing))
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
    }

    /// With `-renderEars YES`: what shows beside the closed notch, one picture each, to check how they look.
    static func renderEars(to folder: URL) async {
        guard UserDefaults.standard.bool(forKey: "renderEars") else { return }
        let states: [(String, (IslandModel) -> Void)] = [
            ("ears-volume", { $0.notice = Notice(symbol: "speaker.wave.2.fill", level: 45, color: .white) }),
            ("ears-volume-muted", { $0.notice = Notice(symbol: "speaker.slash.fill", color: .white, text: "Muted") }),
            ("ears-camera", { $0.isCameraOn = true }),
            ("ears-timer", { $0.timerEnd = .now + 299.5 }),
            ("ears-timer-done", { $0.isTimerDone = true }),
            ("ears-awake", { $0.awake = .until(.now + 42 * 60) }),
            ("ears-screenshot", { $0.screenshot = IslandModel.Screenshot(url: URL(fileURLWithPath: "/"), picture: Demo.artwork(), goesToShelf: true) }),
        ]
        for (name, apply) in states {
            let model = IslandModel()
            model.closedSize = CGSize(width: 185, height: 32)
            apply(model)
            let view = IslandView(model: model, panel: AnyView(EmptyView())).frame(width: 340, height: 40)
                .background(Color(white: 0.85))
            await save(view, as: name, in: folder)
        }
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
