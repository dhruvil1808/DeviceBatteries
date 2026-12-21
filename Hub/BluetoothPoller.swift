import Foundation
import BatteryCore

/// Polls `system_profiler SPBluetoothDataType -json`, plus IOKit accessory power sources for devices it
/// reports without a level and for charging status, off the main thread on a regular interval.
final class BluetoothPoller {
    private var timer: Timer?
    private var onResult: (([DeviceReading]) -> Void)?

    func start(interval: TimeInterval, _ onResult: @escaping ([DeviceReading]) -> Void) {
        self.onResult = onResult
        pollNow()
        setInterval(interval)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func setInterval(_ interval: TimeInterval) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in self?.pollNow() }
    }

    private var inFlight = false   // main-thread only

    /// One poll at a time (prevents pile-ups and out-of-order results); system_profiler killed after 20 s.
    func pollNow() {
        guard !inFlight else { return }
        inFlight = true
        let callback = onResult
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let readings = Self.runProfiler()
            DispatchQueue.main.async {
                self?.inFlight = false
                if let readings { callback?(readings) }   // keep last good readings on failure
            }
        }
    }

    private static func runProfiler() -> [DeviceReading]? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        p.arguments = ["SPBluetoothDataType", "-json"]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: killer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        killer.cancel()
        guard p.terminationStatus == 0 else { return nil }
        let now = Date()
        return AccessoryParser.merge(profiler: BluetoothParser.parse(data, now: now),
                                     accessories: AccessoryParser.parse(AccessoryPowerSources.descriptions(), now: now))
    }
}
