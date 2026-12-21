import AppKit
import ExtrasCore

/// Watches the keyboard's brightness keys. Other keys are passed on without looking at them further.
@MainActor
final class BrightnessKeys: ObservableObject {
    @Published private(set) var isAllowed = AXIsProcessTrusted()
    @Published var isOn = UserDefaults.standard.object(forKey: "brightnessKeys") as? Bool ?? true {
        didSet { UserDefaults.standard.set(isOn, forKey: "brightnessKeys"); update() }
    }
    /// Returns false to leave the key to macOS.
    private let onPress: (_ isUp: Bool, _ isFine: Bool) -> Bool
    private var tap: CFMachPort?
    private var timer: Timer?
    /// The release belongs to whoever got the press.
    private var tookPress = false
    private static let mediaKeys = CGEventType(rawValue: UInt32(NSEvent.EventType.systemDefined.rawValue))!

    init(onPress: @escaping (_ isUp: Bool, _ isFine: Bool) -> Bool) {
        self.onPress = onPress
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
        let allowed = AXIsProcessTrusted()
        if allowed != isAllowed { isAllowed = allowed }
        if allowed, isOn { if tap == nil { start() } } else { removeTap() }
    }

    private func start() {
        let events = CGEventMask(1 << Self.mediaKeys.rawValue | 1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: events,
                                callback: { _, type, event, info in
            let keys = Unmanaged<BrightnessKeys>.fromOpaque(info!).takeUnretainedValue()
            return MainActor.assumeIsolated { keys.handle(type, event) } ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return extrasLog.error("couldn't listen for brightness keys") }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        extrasLog.info("listening for brightness keys")
    }

    /// Returns true to keep the event from macOS.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        let key: BrightnessKey?
        if type == Self.mediaKeys {
            guard let media = NSEvent(cgEvent: event), media.subtype.rawValue == 8 else { return false }
            key = BrightnessKey(mediaKeyData: media.data1)
        } else {
            key = BrightnessKey(keyCode: event.getIntegerValueField(.keyboardEventKeycode), isDown: type == .keyDown)
        }
        guard let key else { return false }
        if key.isDown {
            tookPress = onPress(key.isUp, event.flags.isSuperset(of: [.maskAlternate, .maskShift]))
            extrasLog.info("brightness key, \(type == Self.mediaKeys ? "media" : "ordinary", privacy: .public), ours: \(self.tookPress)")
        }
        return tookPress
    }
}
