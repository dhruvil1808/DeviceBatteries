import Foundation
import IOKit.ps
import BatteryCore

/// Reads the Mac's internal battery via IOKit and notifies on power-source changes.
final class MacPowerSource {
    private var source: CFRunLoopSource?
    private var box: Unmanaged<CallbackBox>?
    /// Updated by `current`. A full battery isn't charging, but can still be plugged in.
    private(set) var isPluggedIn = false
    private(set) var timeLeft: TimeLeft?

    func current(now: Date) -> DeviceReading? {
        isPluggedIn = false
        timeLeft = nil
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let cap = d[kIOPSCurrentCapacityKey] as? Int,
                  let maxCap = d[kIOPSMaxCapacityKey] as? Int, maxCap > 0 else { continue }
            let level = Int((Double(cap) / Double(maxCap) * 100).rounded())
            isPluggedIn = d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            timeLeft = TimeLeft(minutesToEmpty: d[kIOPSTimeToEmptyKey] as? Int, minutesToFull: d[kIOPSTimeToFullChargeKey] as? Int,
                                isCharging: d[kIOPSIsChargingKey] as? Bool == true, isPluggedIn: isPluggedIn)
            return DeviceReading(id: "mac", name: Host.current().localizedName ?? "Mac", kind: .mac,
                                 level: min(100, max(0, level)), isCharging: d[kIOPSIsChargingKey] as? Bool,
                                 isLowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                 isConnected: true, updatedAt: now, source: "iokit")
        }
        return nil
    }

    func observe(_ onChange: @escaping () -> Void) {
        let box = Unmanaged.passRetained(CallbackBox(onChange))
        self.box = box
        guard let src = IOPSNotificationCreateRunLoopSource({ ctx in
            guard let ctx else { return }
            Unmanaged<CallbackBox>.fromOpaque(ctx).takeUnretainedValue().fn()
        }, box.toOpaque())?.takeRetainedValue() else { return }
        source = src
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
    }

    deinit {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode) }
        box?.release()
    }
}

private final class CallbackBox {
    let fn: () -> Void
    init(_ fn: @escaping () -> Void) { self.fn = fn }
}
