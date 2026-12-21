import Foundation
import BatteryCore

/// Reads trusted iPhones, iPads and paired Watches through the bundled DeviceReader helper.
/// Locked phones are only reachable now and then, so it looks often but reads each device at most once a minute.
final class WiFiDevicePoller {
    private static let lookInterval: TimeInterval = 15
    private static let minReadInterval: TimeInterval = 55
    private static let timeout: TimeInterval = 30
    /// How long to wait before looking for libimobiledevice again when it isn't installed.
    private static let missingLibraryDelay: TimeInterval = 600

    // All main-thread only.
    private var timer: Timer?
    private var onResult: (([DeviceReading]) -> Void)?
    private var inFlight = false
    private var lastRead: [String: Date] = [:]
    private var notBefore = Date.distantPast

    func start(_ onResult: @escaping ([DeviceReading]) -> Void) {
        self.onResult = onResult
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: Self.lookInterval, repeats: true) { [weak self] _ in self?.poll() }
    }

    /// Reads every reachable device now, even if it was just read.
    func pollNow() {
        guard !inFlight else { return }
        lastRead = [:]
        notBefore = .distantPast
        poll()
    }

    private func poll() {
        let now = Date()
        guard !inFlight, now >= notBefore else { return }
        inFlight = true
        lastRead = lastRead.filter { now.timeIntervalSince($0.value) < Self.minReadInterval }
        let skip = Array(lastRead.keys)
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let (output, status) = Self.runHelper(skip: skip)
            let done = Date()
            let result = WiFiDeviceParser.parse(output, now: done)
            DispatchQueue.main.async {
                guard let self else { return }
                self.inFlight = false
                if status == 2 { self.notBefore = done.addingTimeInterval(Self.missingLibraryDelay) }
                for udid in result.udids { self.lastRead[udid] = done }
                if !result.readings.isEmpty { self.onResult?(result.readings) }
            }
        }
    }

    private static func runHelper(skip: [String]) -> (Data, Int32) {
        let p = Process()
        guard let url = Bundle.main.url(forAuxiliaryExecutable: "DeviceReader") else { return (Data(), 2) }
        p.executableURL = url
        p.arguments = skip
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return (Data(), 2) }
        let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        killer.cancel()
        return (data, p.terminationReason == .exit ? p.terminationStatus : -1)
    }
}
