import Foundation
import IOKit.ps

/// Accessory batteries known to macOS. The public IOPSCopyPowerSourcesInfo omits accessories, and
/// IOPSCopyPowerSourcesByType isn't in the SDK headers, so it's looked up at runtime (none if it's gone).
enum AccessoryPowerSources {
    private typealias CopyByType = @convention(c) (Int32) -> Unmanaged<CFTypeRef>?
    private static let accessoryType: Int32 = 4

    private static let copyByType: CopyByType? = {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY),
              let sym = dlsym(handle, "IOPSCopyPowerSourcesByType") else { return nil }
        return unsafeBitCast(sym, to: CopyByType.self)
    }()

    static func descriptions() -> [[String: Any]] {
        guard let info = copyByType?(accessoryType)?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return [] }
        return list.compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
    }
}
