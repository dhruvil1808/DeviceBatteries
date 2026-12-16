import Foundation
import BatteryCore

/// Runs `system_profiler SPBluetoothDataType -json` off the main thread on a fixed interval.
final class BluetoothPoller {
    private var timer: Timer?
    private var onResult: (([DeviceReading]) -> Void)?

    func start(interval: TimeInterval, _ onResult: @escaping ([DeviceReading]) -> Void) {
        self.onResult = onResult
        pollNow()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in self?.pollNow() }
    }

    func pollNow() {
        let callback = onResult
        DispatchQueue.global(qos: .utility).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
            p.arguments = ["SPBluetoothDataType", "-json"]
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            guard p.terminationStatus == 0 else { return }   // keep last good readings on failure
            let readings = BluetoothParser.parse(data, now: Date())
            DispatchQueue.main.async { callback?(readings) }
        }
    }
}
