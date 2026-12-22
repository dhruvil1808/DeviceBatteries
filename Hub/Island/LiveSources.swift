import AppKit
import AudioToolbox
import CoreAudio
import CoreMediaIO
import ExtrasCore

/// The volume of the speakers the Mac uses, whoever changes it.
@MainActor
final class SystemVolume {
    /// Not when the speakers themselves change: that's not a change of volume.
    var onChange: (_ volume: Double, _ isMuted: Bool) -> Void = { _, _ in }
    private var device = AudioObjectID(0)
    private var listeners: [ChangeListener] = []
    private var deviceListener: ChangeListener?
    private var last: (volume: Double, isMuted: Bool)?
    private var quietUntil = Date.distantPast

    init() {
        deviceListener = ChangeListener(.system, kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in self?.follow() }
        follow()
    }

    func stop() {
        deviceListener?.stop()
        listeners.forEach { $0.stop() }
        listeners = []
    }

    var volume: Double? { device.output(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(0)).map(Double.init) }
    var isMuted: Bool { device.output(kAudioDevicePropertyMute, UInt32(0)) == 1 }
    /// Some speakers, such as many TVs and monitors, only have their own volume.
    var canChange: Bool { device.outputIsSettable(kAudioHardwareServiceDeviceProperty_VirtualMainVolume) }

    func set(_ volume: Double) {
        if isMuted, volume > 0 { device.setOutput(kAudioDevicePropertyMute, UInt32(0)) }
        device.setOutput(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(min(max(volume, 0), 1)))
    }

    func toggleMute() {
        if device.outputIsSettable(kAudioDevicePropertyMute) {
            device.setOutput(kAudioDevicePropertyMute, UInt32(isMuted ? 0 : 1))
        }
    }

    private func follow() {
        device = AudioObjectID.system.number(kAudioHardwarePropertyDefaultOutputDevice) ?? 0
        listeners.forEach { $0.stop() }
        listeners = [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute].map { property in
            ChangeListener(device, property, scope: kAudioObjectPropertyScopeOutput) { [weak self] in self?.changed() }
        }
        last = volume.map { ($0, isMuted) }
        // New speakers settle their volume for a moment.
        quietUntil = .now + 1
    }

    private func changed() {
        guard let volume else { return }
        let now = (volume: volume, isMuted: isMuted)
        // Each channel says so separately.
        if let last, abs(last.volume - now.volume) < 0.001, last.isMuted == now.isMuted { return }
        last = now
        if Date.now >= quietUntil { onChange(now.volume, now.isMuted) }
    }
}

private extension AudioObjectID {
    private func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    }

    func output<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ start: T) -> T? {
        var address = address(selector), value = start, size = UInt32(MemoryLayout<T>.size)
        guard self != 0, AudioObjectHasProperty(self, &address) else { return nil }
        return AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    func outputIsSettable(_ selector: AudioObjectPropertySelector) -> Bool {
        var address = address(selector), canSet = DarwinBoolean(false)
        guard self != 0, AudioObjectHasProperty(self, &address) else { return false }
        return AudioObjectIsPropertySettable(self, &address, &canSet) == noErr && canSet.boolValue
    }

    @discardableResult
    func setOutput<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ value: T) -> Bool {
        var address = address(selector), value = value
        return AudioObjectSetPropertyData(self, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value) == noErr
    }
}

/// Takes the volume keys from macOS, so the notch shows the volume instead of macOS's own picture. Needs the same
/// permission as the shortcuts; without it, or for speakers whose volume can't be changed, the keys stay with macOS.
@MainActor
final class VolumeKeys {
    private let volume: SystemVolume
    /// While the panel is open nothing shows beside the notch, so macOS shows the volume.
    var takesKeys: () -> Bool = { true }
    private var tap: CFMachPort?
    private var timer: Timer?
    private var tookPress = false
    private static let mediaKeys = CGEventType(rawValue: UInt32(NSEvent.EventType.systemDefined.rawValue))!

    init(volume: SystemVolume) {
        self.volume = volume
        update()
        // macOS doesn't say when the permission changes.
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        timer?.tolerance = 1
    }

    func stop() {
        timer?.invalidate()
        removeTap()
    }

    private func removeTap() {
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
    }

    private func update() {
        let wanted = LiveInfo.isOn && LiveItem.volume.isOn && LiveItem.volumeKeys.isOn
        if wanted, AXIsProcessTrusted() { if tap == nil { start() } } else { removeTap() }
    }

    private func start() {
        let events = CGEventMask(1 << Self.mediaKeys.rawValue | 1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: events,
                                callback: { _, type, event, info in
            let keys = Unmanaged<VolumeKeys>.fromOpaque(info!).takeUnretainedValue()
            return MainActor.assumeIsolated { keys.handle(type, event) } ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return extrasLog.error("couldn't listen for volume keys") }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    }

    /// Returns true to keep the event from macOS.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        let key: VolumeKey?
        if type == Self.mediaKeys {
            guard let media = NSEvent(cgEvent: event), media.subtype.rawValue == 8 else { return false }
            key = VolumeKey(mediaKeyData: media.data1)
        } else {
            key = VolumeKey(keyCode: event.getIntegerValueField(.keyboardEventKeycode), isDown: type == .keyDown)
        }
        guard let key else { return false }
        if key.isDown {
            tookPress = takesKeys() && volume.canChange
            guard tookPress, let level = volume.volume else { return tookPress }
            switch key.action {
            case .mute: volume.toggleMute()
            case .up, .down:
                // macOS's own steps: 16, or 64 with Option and Shift held.
                let isFine = event.flags.isSuperset(of: [.maskAlternate, .maskShift])
                volume.set(brightnessStep(from: volume.isMuted && key.action == .up ? 0 : level, up: key.action == .up, isFine: isFine))
            }
        }
        return tookPress
    }
}

/// Whether any app uses a camera. macOS tells this without asking for the camera.
@MainActor
final class CameraWatch {
    var onChange: (Bool) -> Void = { _ in }
    private(set) var isOn = false
    private var watched: [CMIOObjectID] = []
    private lazy var listener: CMIOObjectPropertyListenerBlock = { [weak self] _, _ in
        DispatchQueue.main.async { MainActor.assumeIsolated { self?.check() } }
    }

    init() {
        var address = Self.address(kCMIOHardwarePropertyDevices)
        CMIOObjectAddPropertyListenerBlock(CMIOObjectID(kCMIOObjectSystemObject), &address, .main, listener)
        watchDevices()
    }

    func stop() {
        var address = Self.address(kCMIOHardwarePropertyDevices)
        CMIOObjectRemovePropertyListenerBlock(CMIOObjectID(kCMIOObjectSystemObject), &address, .main, listener)
        unwatch()
    }

    private static func address(_ selector: Int) -> CMIOObjectPropertyAddress {
        CMIOObjectPropertyAddress(mSelector: CMIOObjectPropertySelector(selector), mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                                  mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
    }

    private static func devices() -> [CMIOObjectID] {
        var address = address(kCMIOHardwarePropertyDevices), size: UInt32 = 0, used: UInt32 = 0
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        guard CMIOObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var list = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        guard CMIOObjectGetPropertyData(system, &address, 0, nil, size, &used, &list) == noErr else { return [] }
        return list
    }

    private static func isRunning(_ device: CMIOObjectID) -> Bool {
        var address = address(kCMIODevicePropertyDeviceIsRunningSomewhere), value: UInt32 = 0, used: UInt32 = 0
        return CMIOObjectGetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &used, &value) == noErr && value != 0
    }

    private func unwatch() {
        var address = Self.address(kCMIODevicePropertyDeviceIsRunningSomewhere)
        for device in watched { CMIOObjectRemovePropertyListenerBlock(device, &address, .main, listener) }
        watched = []
    }

    private func watchDevices() {
        unwatch()
        watched = Self.devices()
        var address = Self.address(kCMIODevicePropertyDeviceIsRunningSomewhere)
        for device in watched { CMIOObjectAddPropertyListenerBlock(device, &address, .main, listener) }
        check(devicesChanged: false)
    }

    private func check(devicesChanged: Bool = true) {
        if devicesChanged, Set(Self.devices()) != Set(watched) { return watchDevices() }
        let now = watched.contains(where: Self.isRunning)
        if now != isOn { isOn = now; onChange(now) }
    }
}

/// New screenshots, wherever macOS saves them, found with Spotlight.
@MainActor
final class ScreenshotWatch {
    var onNew: (URL) -> Void = { _ in }
    private let query = NSMetadataQuery()
    private var seen: Set<String> = []
    private var observer: NSObjectProtocol?
    private var folderObserver: NSObjectProtocol?
    private var timer: Timer?
    private let start = Date.now

    init() {
        query.predicate = NSPredicate(format: "kMDItemIsScreenCapture == 1 AND kMDItemContentCreationDate >= %@", start as NSDate)
        query.searchScopes = [ScreenshotFolder.current]   // not the whole Mac: Spotlight would check contacts and calendars too
        observer = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidUpdate, object: query, queue: .main) { [weak self] note in
            let added = note.userInfo?[NSMetadataQueryUpdateAddedItemsKey] as? [NSMetadataItem] ?? []
            let paths = added.compactMap { $0.value(forAttribute: NSMetadataItemPathKey) as? String }
            MainActor.assumeIsolated { self?.found(paths) }
        }
        query.start()
        // Changed in the settings, or in the Screenshot app, which doesn't say so.
        folderObserver = NotificationCenter.default.addObserver(forName: ScreenshotFolder.changed, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.follow() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }
        timer?.tolerance = 10
    }

    /// Watches the folder screenshots are saved to now.
    private func follow() {
        let folder = ScreenshotFolder.current
        guard (query.searchScopes.first as? URL)?.standardizedFileURL != folder else { return }
        query.stop()
        query.searchScopes = [folder]
        query.start()
    }

    func stop() {
        query.stop()
        timer?.invalidate()
        timer = nil
        for observer in [observer, folderObserver].compactMap({ $0 }) { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        folderObserver = nil
    }

    private func found(_ paths: [String]) {
        // Screen recordings are screen captures too; only pictures are shown.
        for path in paths where seen.insert(path).inserted {
            let url = URL(fileURLWithPath: path)
            if ["png", "jpg", "jpeg", "heic", "tiff"].contains(url.pathExtension.lowercased()) { onNew(url) }
        }
    }
}
