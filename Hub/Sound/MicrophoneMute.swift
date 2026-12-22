import CoreAudio
import Foundation

/// Mutes every microphone, so it doesn't matter which one an app uses.
@MainActor
final class MicrophoneMute: ObservableObject {
    @Published private(set) var isMuted = false
    /// Microphones that macOS can't mute, such as an iPhone's.
    @Published private(set) var stillOn: [String] = []
    /// After a try: false when the microphone in use can't be muted.
    var onToggle: (_ worked: Bool) -> Void = { _ in }

    /// What to put back, by device id: the volume, or -1 when the microphone has a mute switch. Saved, so nothing stays muted
    /// after a crash, or on a microphone that wasn't connected.
    private var silenced = UserDefaults.standard.dictionary(forKey: "silencedMicrophones") as? [String: Double] ?? [:] {
        didSet { if silenced != oldValue { UserDefaults.standard.set(silenced, forKey: "silencedMicrophones") } }
    }
    private var devicesListener: ChangeListener?
    private var currentListener: ChangeListener?
    private var muteListeners: [ChangeListener] = []

    init() {
        if Demo.isOn { return }
        apply()
        devicesListener = ChangeListener(.system, kAudioHardwarePropertyDevices) { [weak self] in self?.devicesChanged() }
        currentListener = ChangeListener(.system, kAudioHardwarePropertyDefaultInputDevice) { [weak self] in self?.devicesChanged() }
    }

    func toggle() {
        if set(!isMuted) { onToggle(true) }
    }

    /// Returns false when it couldn't be done.
    @discardableResult
    func set(_ muted: Bool) -> Bool {
        guard muted != isMuted else { return true }
        isMuted = muted
        if Demo.isOn { return true }
        apply()
        watch()
        guard muted, !isCurrentSilent else { return true }
        // Saying "muted" would be wrong.
        extrasLog.error("this microphone can't be muted")
        isMuted = false
        apply()
        watch()
        onToggle(false)
        return false
    }

    private func devicesChanged() {
        apply()
        watch()
        // Switched to one that can't be muted.
        if isMuted, !isCurrentSilent {
            isMuted = false
            apply()
            watch()
            onToggle(false)
        }
    }

    private static var microphones: [(id: String, device: AudioObjectID)] {
        AudioObjectID.system.ids(kAudioHardwarePropertyDevices).compactMap { device in
            guard !device.ids(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput).isEmpty,
                  let id = device.string(kAudioDevicePropertyDeviceUID), !id.hasPrefix(AppTap.deviceIDPrefix) else { return nil }
            return (id, device)
        }
    }

    private var isCurrentSilent: Bool {
        guard let device = AudioObjectID.system.number(kAudioHardwarePropertyDefaultInputDevice), device != 0 else { return true }
        return device.isSilent
    }

    /// Mutes or restores what's connected now.
    private func apply() {
        var stillOn: [String] = []
        for (id, device) in Self.microphones {
            if isMuted {
                guard !device.isSilent else { continue }   // done, or muted by the person before
                let volume = device.inputVolume
                if device.setInputMute(true), device.isSilent {
                    silenced[id] = -1
                } else if let volume, device.setInputVolume(0), device.isSilent {
                    silenced[id] = silenced[id] ?? Double(volume)
                } else {
                    stillOn.append(device.string(kAudioObjectPropertyName) ?? "Another microphone")
                }
            } else if let before = silenced[id] {
                let ok = before < 0 ? device.setInputMute(false) : device.setInputVolume(Float(before))
                if ok { silenced[id] = nil }
            }
        }
        if stillOn != self.stillOn { self.stillOn = stillOn }
    }

    /// Apps that set the microphone's level themselves would turn it on again.
    private func watch() {
        muteListeners.forEach { $0.stop() }
        muteListeners = !isMuted ? [] : Self.microphones.flatMap { _, device in
            [kAudioDevicePropertyMute, kAudioDevicePropertyVolumeScalar].map { property in
                ChangeListener(device, property, scope: kAudioObjectPropertyScopeInput) { [weak self] in self?.apply() }
            }
        }
    }
}

private extension AudioObjectID {
    var isSilent: Bool { inputMute == true || inputVolume == 0 }
    var inputMute: Bool? { value(kAudioDevicePropertyMute, UInt32(0)).map { $0 != 0 } }
    var inputVolume: Float? { value(kAudioDevicePropertyVolumeScalar, Float(0)) }
    func setInputMute(_ on: Bool) -> Bool { setValue(kAudioDevicePropertyMute, UInt32(on ? 1 : 0)) }
    func setInputVolume(_ volume: Float) -> Bool { setValue(kAudioDevicePropertyVolumeScalar, volume) }

    private func input(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
    }

    private func value<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ start: T) -> T? {
        var address = input(selector), value = start, size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectHasProperty(self, &address) else { return nil }
        return AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private func setValue<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ value: T) -> Bool {
        var address = input(selector), value = value, canSet = DarwinBoolean(false)
        guard AudioObjectIsPropertySettable(self, &address, &canSet) == noErr, canSet.boolValue else { return false }
        return AudioObjectSetPropertyData(self, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value) == noErr
    }
}
