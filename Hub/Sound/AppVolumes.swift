import AppKit
import CoreAudio
import ExtrasCore

struct SoundApp: Identifiable {
    let id: String
    let name: String
    let icon: NSImage
    var processes: [AudioObjectID]
    var isPlaying: Bool
    /// In a call or recording. Its sound is left alone: macOS turns down everything else during a call, which would
    /// include the copy played by this app.
    var usesMicrophone: Bool
}

/// Volume and speakers for each app that plays sound. Apps at full volume on the Mac's usual speakers aren't touched at all.
@MainActor
final class AppVolumes: ObservableObject {
    @Published private(set) var apps: [SoundApp] = []
    /// From 0 to 1 by bundle id; missing means full volume.
    @Published private(set) var volumes: [String: Double]
    /// Chosen speakers (device ids) by bundle id; missing means the ones the Mac uses.
    @Published private(set) var outputs: [String: String]
    @Published private(set) var isBlocked = false

    private let speakers: SoundDevices
    private var taps: [String: AppTap] = [:]
    private var listListener: ChangeListener?
    private var watched: [AudioObjectID: [ChangeListener]] = [:]
    private var isStopped = false
    private var lastPlayed: [String: Date] = [:]
    private var pending: Task<Void, Never>?

    init(speakers: SoundDevices) {
        self.speakers = speakers
        if Demo.isOn {
            volumes = Demo.volumes
            outputs = Demo.outputs
            apps = Demo.apps()
            return
        }
        volumes = UserDefaults.standard.dictionary(forKey: "appVolumes") as? [String: Double] ?? [:]
        outputs = UserDefaults.standard.dictionary(forKey: "appOutputs") as? [String: String] ?? [:]
        listListener = ChangeListener(.system, kAudioHardwarePropertyProcessObjectList) { [weak self] in self?.refreshSoon() }
        refresh()
    }

    /// Every app is heard at full volume again, and none is watched. Can't be started again.
    func stop() {
        isStopped = true
        pending?.cancel()
        listListener?.stop()
        watched.values.joined().forEach { $0.stop() }
        watched = [:]
        taps.values.forEach { $0.stop() }
        taps = [:]
    }

    func volume(_ id: String) -> Double { volumes[id] ?? 1 }

    func set(_ volume: Double, for id: String) {
        volumes[id] = abs(volume - 1) < 0.005 ? nil : min(max(volume, 0), maxAppVolume)
        if Demo.isOn { return }
        UserDefaults.standard.set(volumes, forKey: "appVolumes")
        updateTaps()
    }

    /// nil for the ones the Mac uses.
    func setOutput(_ device: String?, for id: String) {
        outputs[id] = device
        if Demo.isOn { return }
        UserDefaults.standard.set(outputs, forKey: "appOutputs")
        updateTaps()
    }

    /// Several changes come at once when an app starts or stops playing.
    func refreshSoon() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(50))
            if !Task.isCancelled { self?.refresh() }
        }
    }

    func refresh() {
        guard !isStopped, !Demo.isOn else { return }
        let processes = AudioObjectID.system.ids(kAudioHardwarePropertyProcessObjectList)
        for gone in Set(watched.keys).subtracting(processes) { watched.removeValue(forKey: gone)?.forEach { $0.stop() } }
        var found: [String: SoundApp] = [:]
        for process in processes {
            if watched[process] == nil {
                watched[process] = [kAudioProcessPropertyIsRunningOutput, kAudioProcessPropertyIsRunningInput].map {
                    ChangeListener(process, $0) { [weak self] in self?.refreshSoon() }
                }
            }
            guard let pid = process.number(kAudioProcessPropertyPID).map({ pid_t(bitPattern: $0) }), pid != getpid(),
                  let app = Self.app(owning: pid), let id = app.bundleIdentifier else { continue }
            let isPlaying = process.number(kAudioProcessPropertyIsRunningOutput) == 1
            if isPlaying { lastPlayed[id] = .now }
            if found[id] == nil {
                found[id] = SoundApp(id: id, name: app.localizedName ?? id, icon: app.icon ?? NSImage(), processes: [], isPlaying: false, usesMicrophone: false)
            }
            found[id]?.processes.append(process)
            if isPlaying { found[id]?.isPlaying = true }
            if process.number(kAudioProcessPropertyIsRunningInput) == 1 { found[id]?.usesMicrophone = true }
        }
        apps = found.values
            .filter { $0.isPlaying || volumes[$0.id] != nil || outputs[$0.id] != nil || lastPlayed[$0.id, default: .distantPast] > .now - 300 }
            // Playing ones first, so they show without scrolling.
            .sorted { $0.isPlaying != $1.isPlaying ? $0.isPlaying : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        updateTaps()
    }

    private func updateTaps() {
        guard !isStopped else { return }
        let connected = Set(speakers.connected.keys)
        let wanted: [(id: String, processes: [AudioObjectID], output: String)] = apps.compactMap { app in
            guard app.isPlaying, !app.usesMicrophone,
                  let output = speakersForApp(volume: volume(app.id), chosen: outputs[app.id], connected: connected,
                                              current: speakers.current) else { return nil }
            return (app.id, app.processes, output)
        }
        for id in taps.keys where !wanted.contains(where: { $0.id == id }) { taps.removeValue(forKey: id)?.stop() }
        guard !wanted.isEmpty else { return }
        // Without permission macOS hands over silence, so the app would just go quiet.
        switch AudioPermission.status {
        case .granted: isBlocked = false
        case .denied: isBlocked = true; return
        case .unknown: AudioPermission.request { [weak self] in self?.updateTaps() }; return
        }
        for app in wanted {
            let gain = Float(pow(volume(app.id), 2))   // closer to how loudness is heard
            if let tap = taps[app.id], tap.processes == app.processes, tap.outputID == app.output { tap.gain = gain; continue }
            taps.removeValue(forKey: app.id)?.stop()
            do {
                taps[app.id] = try AppTap(processes: app.processes, outputID: app.output, gain: gain)
                extrasLog.info("volume control started")
            } catch {
                extrasLog.error("volume control failed: \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// Browsers and others play sound from a helper process; this finds the app it belongs to.
    private static func app(owning pid: pid_t) -> NSRunningApplication? {
        let owner = responsiblePID?(pid) ?? pid
        for candidate in [owner, pid] where candidate > 0 {
            if let app = NSRunningApplication(processIdentifier: candidate), app.bundleIdentifier != nil { return app }
        }
        return nil
    }

    private static let responsiblePID: (@convention(c) (pid_t) -> pid_t)? =
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid")
            .map { unsafeBitCast($0, to: (@convention(c) (pid_t) -> pid_t).self) }
}

/// macOS has no public way to ask about the System Audio Recording permission, only to run into it.
enum AudioPermission {
    enum Status { case granted, denied, unknown }

    private static let tcc = dlopen("/System/Library/PrivateFrameworks/TCC.framework/TCC", RTLD_NOW)
    private static let service = "kTCCServiceAudioCapture" as CFString
    @MainActor private static var isAsking = false

    static var status: Status {
        guard let symbol = dlsym(tcc, "TCCAccessPreflight") else { return .granted }   // then macOS asks by itself
        let preflight = unsafeBitCast(symbol, to: (@convention(c) (CFString, CFDictionary?) -> Int).self)
        return switch preflight(service, nil) { case 0: .granted; case 1: .denied; default: .unknown }
    }

    @MainActor static func request(_ done: @escaping @MainActor () -> Void) {
        guard !isAsking, let symbol = dlsym(tcc, "TCCAccessRequest") else { return }
        isAsking = true
        let request = unsafeBitCast(symbol, to: (@convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void).self)
        request(service, nil) { granted in
            extrasLog.info("audio permission granted: \(granted)")
            DispatchQueue.main.async { isAsking = false; if status != .unknown { done() } }
        }
    }
}
