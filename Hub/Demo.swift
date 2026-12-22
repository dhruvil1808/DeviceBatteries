import AppKit
import BatteryCore
import CoreGraphics
import ExtrasCore

/// Made-up devices, apps and a song, for the pictures in docs/images. Start the app with `-demo YES`:
/// `open ~/Applications/MacExtras.app --args -demo YES`. Nothing is read from the Mac's devices, and nothing is saved.
enum Demo {
    static let isOn = UserDefaults.standard.bool(forKey: "demo")

    /// Made-up files for the Shelf, written to a temporary folder. `-demoShelfCount` picks how many (4 by default).
    static func shelfFiles() -> [URL] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MacExtras demo", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let text = Data("Passport\nCharger\nSunglasses\nBooks\n".utf8)
        let files: [(String, Data)] = [("Packing list.txt", text), ("Trip plan.pdf", pdf()), ("Holiday photo.png", photo()),
                                       ("Budget.csv", Data("Item,Cost\nTrain,40\nHotel,320\n".utf8))]
        let count = UserDefaults.standard.object(forKey: "demoShelfCount") == nil ? 4 : UserDefaults.standard.integer(forKey: "demoShelfCount")
        return files.prefix(count).map { name, data in
            let url = folder.appendingPathComponent(name)
            try? data.write(to: url)
            return url
        }
    }

    private static func photo() -> Data {
        let image = NSImage(size: CGSize(width: 320, height: 200), flipped: false) { rect in
            NSGradient(colors: [.systemOrange, .systemPink, .systemPurple])?.draw(in: rect, angle: -90)
            return true
        }
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return Data() }
        return rep.representation(using: .png, properties: [:]) ?? Data()
    }

    private static func pdf() -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 300, height: 400)
        guard let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        context.beginPDFPage(nil)
        context.setFillColor(NSColor.systemBlue.cgColor)
        context.fill(CGRect(x: 40, y: 300, width: 220, height: 24))
        context.setFillColor(NSColor.systemGray.cgColor)
        for row in 0..<8 { context.fill(CGRect(x: 40, y: 260 - row * 24, width: 220 - (row % 3) * 40, height: 10)) }
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    static func batteries(now: Date = .now) -> [DeviceReading] {
        func reading(_ id: String, _ name: String, _ kind: DeviceKind, _ level: Int, charging: Bool = false,
                     subLevels: [SubLevel] = []) -> DeviceReading {
            DeviceReading(id: "demo.\(id)", name: name, kind: kind, level: level, subLevels: subLevels, isCharging: charging,
                          isConnected: true, updatedAt: now, source: "demo")
        }
        return [
            // Owners' names as macOS gives them; Home shortens them, the Batteries page shows them whole.
            reading("mac", "Alex’s MacBook Air", .mac, 82, charging: true),
            reading("iphone", "Alex’s iPhone", .iphone, 64),
            reading("airpods", "Alex’s AirPods Pro", .airpods, 71, subLevels: [
                SubLevel(label: "L", level: 74), SubLevel(label: "R", level: 71), SubLevel(label: "Case", level: 45, isCharging: false),
            ]),
            reading("watch", "Alex’s Apple Watch", .watch, 47),
            reading("ipad", "Alex’s iPad Pro 11-inch", .ipad, 93, charging: true),
            reading("mouse", "Alex’s Magic Mouse", .mouse, 15),
        ]
    }

    static let health = BatteryHealth(maximumCapacity: 92, cycleCount: 214, needsService: false)

    static let music = "com.apple.Music"

    static func apps() -> [SoundApp] {
        func app(_ id: String, _ name: String, playing: Bool = true, call: Bool = false) -> SoundApp {
            let icon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage()
            return SoundApp(id: id, name: name, icon: icon, processes: [], isPlaying: playing, usesMicrophone: call)
        }
        return [app(music, "Music"), app("com.apple.TV", "TV"), app("com.apple.podcasts", "Podcasts", playing: false),
                app("com.apple.FaceTime", "FaceTime", call: true)]
    }

    static let volumes: [String: Double] = [music: 0.6, "com.apple.podcasts": 0]
    static let outputs: [String: String] = ["com.apple.TV": "demo.speakers"]

    static func devices(_ kind: SoundDevices.Kind) -> [KnownDevice] {
        kind == .output
            ? [KnownDevice(id: "demo.airpods", name: "AirPods Pro"), KnownDevice(id: "demo.speakers", name: "MacBook Air Speakers")]
            : [KnownDevice(id: "demo.microphone", name: "MacBook Air Microphone"), KnownDevice(id: "demo.airpods.mic", name: "AirPods Pro")]
    }

    static let track = NowPlaying.Track(player: .music, title: "Winter Lights", artist: "The Paper Boats", isPlaying: true, album: "Harbour Songs")

    /// A made-up album cover: a dusk sky over the sea.
    static func artwork() -> NSImage {
        NSImage(size: CGSize(width: 300, height: 300), flipped: false) { rect in
            NSGradient(colors: [NSColor(red: 0.16, green: 0.18, blue: 0.45, alpha: 1), NSColor(red: 0.85, green: 0.42, blue: 0.47, alpha: 1),
                                NSColor(red: 0.98, green: 0.75, blue: 0.45, alpha: 1)])?.draw(in: rect, angle: -90)
            NSColor(white: 1, alpha: 0.9).setFill()
            NSBezierPath(ovalIn: CGRect(x: 110, y: 120, width: 80, height: 80)).fill()
            NSColor(red: 0.1, green: 0.14, blue: 0.32, alpha: 1).setFill()
            NSBezierPath(rect: CGRect(x: 0, y: 0, width: 300, height: 130)).fill()
            NSColor(white: 1, alpha: 0.25).setFill()
            for row in 0..<5 { NSBezierPath(rect: CGRect(x: 100 - row * 10, y: 110 - row * 18, width: 100 + row * 20, height: 3)).fill() }
            return true
        }
    }

    static func monitors() -> [Displays.Monitor] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(8, &ids, &count)
        // The Mac's own screen keeps its real id, so it's drawn as a laptop.
        let builtIn = ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
        var monitors = [Displays.Monitor(id: 0x7E57, name: "Studio Monitor", state: .ready, brightness: 0.62)]
        if let builtIn {
            monitors.insert(Displays.Monitor(id: builtIn, name: "Built-in Display", state: .ready, brightness: 0.8, isApple: true,
                                             isAutomatic: true), at: 0)
        }
        return monitors
    }

    static let keyboard = Displays.Keyboard(brightness: 0.35, isAutomatic: false, isOffInBrightRoom: false)
}
