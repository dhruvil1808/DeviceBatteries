import AppKit
import BatteryCore
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DeviceBatteries", category: "energy")

struct EnergyApp: Identifiable {
    let id: String
    let name: String
    let icon: NSImage
}

/// Apps using significant energy. Measures only while `run` is active, i.e. while the panel's This Mac page is open.
@MainActor
final class EnergyMonitor: ObservableObject {
    /// nil until the first measurement.
    @Published private(set) var apps: [EnergyApp]?

    func run() async {
        apps = nil
        while !Task.isCancelled {
            // Measuring costs energy too, so don't count on SwiftUI ending this task when the panel closes.
            guard Self.isPanelOpen else {
                try? await Task.sleep(for: .seconds(1))
                continue
            }
            log.info("measuring")
            if let paths = await Self.measure(), !Task.isCancelled {
                // Only things the user can recognise and quit, not parts of macOS.
                let running = Dictionary(NSWorkspace.shared.runningApplications.compactMap { app in
                    app.bundleURL.map { ($0.path, app) }
                }, uniquingKeysWith: { first, _ in first })
                apps = paths.compactMap { path in
                    guard !path.hasPrefix("/System/Library/"), let app = running[path] else { return nil }
                    return EnergyApp(id: path, name: app.localizedName ?? path, icon: NSWorkspace.shared.icon(forFile: path))
                }
            }
            try? await Task.sleep(for: .seconds(10))
        }
    }

    /// The panel is the app's only wide window; the menu bar icon has a small one.
    private static var isPanelOpen: Bool { NSApp.windows.contains { $0.isVisible && $0.frame.width >= 280 } }

    private nonisolated static func measure() async -> [String]? {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/top")
                process.arguments = ["-l", "2", "-s", "3", "-n", "60", "-o", "power", "-stats", "pid,power"]
                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice
                guard (try? process.run()) != nil else { return done.resume(returning: nil) }
                let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                process.waitUntilExit()
                done.resume(returning: EnergyUse.heavyApps(EnergyUse.parse(top: output), path: executablePath))
            }
        }
    }

    private nonisolated static func executablePath(_ pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : nil
    }
}
