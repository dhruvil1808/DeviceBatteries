import Foundation
import BatteryCore

/// Reads trusted iPhones, iPads and paired Watches through the bundled DeviceReader helper.
/// Also picks up their Low Power Mode every 10 minutes.
/// Locked phones are only reachable now and then, so it looks often but reads each device at most once a minute.
final class WiFiDevicePoller {
    private static let lookInterval: TimeInterval = 15
    private static let minReadInterval: TimeInterval = 55
    private static let timeout: TimeInterval = 30
    /// Low Power Mode comes from the phone's log, which costs it more than a battery query: check rarely, briefly.
    private static let lowPowerInterval: TimeInterval = 600
    private static let lowPowerTimeout: TimeInterval = 70
    /// How long to wait before looking for libimobiledevice again when it isn't installed.
    private static let missingLibraryDelay: TimeInterval = 600

    // All main-thread only.
    private var timer: Timer?
    private var onResult: (([DeviceReading]) -> Void)?
    private var inFlight = false
    private var lastRead: [String: Date] = [:]
    private var notBefore = Date.distantPast
    private var latest: [String: DeviceReading] = [:]
    private var lowPower = LowPowerTracker()
    private var lowPowerChecked: [String: Date] = [:]
    private var lowPowerInFlight = false

    func start(_ onResult: @escaping ([DeviceReading]) -> Void) {
        self.onResult = onResult
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: Self.lookInterval, repeats: true) { [weak self] _ in self?.poll() }
    }

    /// Reads every reachable device now, even if it was just read.
    func pollNow() {
        guard !inFlight else { return }
        lastRead = [:]
        lowPowerChecked = [:]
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
            let (output, status) = Self.runHelper(skip, timeout: Self.timeout)
            let done = Date()
            let result = WiFiDeviceParser.parse(output, now: done)
            DispatchQueue.main.async {
                guard let self else { return }
                self.inFlight = false
                if status == 2 { self.notBefore = done.addingTimeInterval(Self.missingLibraryDelay) }
                for udid in result.udids { self.lastRead[udid] = done }
                for r in result.readings { self.latest[r.id] = r }
                if !result.readings.isEmpty { self.publish() }
                self.checkLowPower(result.udids)
            }
        }
    }

    private func publish() {
        onResult?(lowPower.apply(to: Array(latest.values), now: Date()))
    }

    /// Checks one device that just answered and is due.
    private func checkLowPower(_ udids: [String]) {
        let now = Date()
        guard !lowPowerInFlight, let udid = udids.first(where: {
            now.timeIntervalSince(lowPowerChecked[$0] ?? .distantPast) >= Self.lowPowerInterval
        }) else { return }
        lowPowerInFlight = true
        lowPowerChecked[udid] = now
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let (output, _) = Self.runHelper(["--low-power", udid], timeout: Self.lowPowerTimeout)
            DispatchQueue.main.async {
                guard let self else { return }
                self.lowPowerInFlight = false
                if self.lowPower.record(output, now: Date()) { self.publish() }
            }
        }
    }

    private static func runHelper(_ arguments: [String], timeout: TimeInterval) -> (Data, Int32) {
        let p = Process()
        guard let url = Bundle.main.url(forAuxiliaryExecutable: "DeviceReader") else { return (Data(), 2) }
        p.executableURL = url
        p.arguments = arguments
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
