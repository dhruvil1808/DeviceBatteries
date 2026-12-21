import Foundation
import BatteryCore

/// Reads trusted iPhones, iPads and paired Watches through the bundled DeviceReader helper.
/// Also picks up their Low Power Mode and an iPad's Apple Pencil, as often as the user chose.
/// Locked phones are only reachable now and then, so it looks often but reads each device only as often as the user chose.
final class WiFiDevicePoller {
    private static let lookInterval: TimeInterval = 15
    private static let timeout: TimeInterval = 30
    private static let lowPowerTimeout: TimeInterval = 70
    /// How long to wait before looking for libimobiledevice again when it isn't installed.
    private static let missingLibraryDelay: TimeInterval = 600

    // All main-thread only.
    var batteryCheck = BatteryCheck.standard
    /// Low Power Mode comes from the phone's log, which costs it more than a battery query.
    var lowPowerCheck = LowPowerCheck.standard {
        didSet {
            guard lowPowerCheck == .off, oldValue != .off else { return }
            lowPower = LowPowerTracker()   // forget what we knew, so rings don't stay yellow
            if !latest.isEmpty { publish() }
        }
    }
    private var timer: Timer?
    private var onResult: (([DeviceReading]) -> Void)?
    private var inFlight = false
    private var lastRead: [String: Date] = [:]
    private var notBefore = Date.distantPast
    private var latest: [String: DeviceReading] = [:]
    private var lowPower = LowPowerTracker()
    private var lowPowerChecked: [String: Date] = [:]
    private var lowPowerInFlight = false

    /// `stored`: rows saved before a restart, for the last known Low Power Mode.
    func start(stored: [DeviceReading], _ onResult: @escaping ([DeviceReading]) -> Void) {
        self.onResult = onResult
        if lowPowerCheck != .off { lowPower = LowPowerTracker(stored: stored) }
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: Self.lookInterval, repeats: true) { [weak self] _ in self?.poll() }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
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
        // Slightly under the interval, so timer jitter doesn't skip a turn. A due Low Power Mode check needs
        // the device to be reachable, so it brings the next reading forward.
        lastRead = lastRead.filter {
            now.timeIntervalSince($0.value) < batteryCheck.interval - 5 && !isLowPowerDue($0.key, now: now)
        }
        let skip = Array(lastRead.keys)
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let (output, status) = Self.runHelper(skip, timeout: Self.timeout)
            let done = Date()
            let result = WiFiDeviceParser.parse(output, now: done)
            DispatchQueue.main.async {
                guard let self else { return }
                self.inFlight = false
                guard self.timer != nil else { return }   // stopped meanwhile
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

    private func isLowPowerDue(_ udid: String, now: Date) -> Bool {
        guard !lowPowerInFlight, let interval = lowPowerCheck.interval else { return false }
        return now.timeIntervalSince(lowPowerChecked[udid] ?? .distantPast) >= interval
    }

    /// Checks one device that just answered and is due.
    private func checkLowPower(_ udids: [String]) {
        let now = Date()
        guard let udid = udids.first(where: { isLowPowerDue($0, now: now) }) else { return }
        lowPowerInFlight = true
        lowPowerChecked[udid] = now
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let (output, _) = Self.runHelper(["--low-power", udid], timeout: Self.lowPowerTimeout)
            DispatchQueue.main.async {
                guard let self else { return }
                self.lowPowerInFlight = false
                guard self.lowPowerCheck != .off else { return }
                let pencils = PencilLog.readings(output, now: Date())
                for r in pencils { self.latest[r.id] = r }
                if self.lowPower.record(output, now: Date()) || !pencils.isEmpty { self.publish() }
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
