// Reads battery levels of trusted iPhones/iPads (and their paired Watches) over Wi-Fi or USB using
// libimobiledevice, loaded at runtime if Homebrew has it. Prints one JSON line per device.
// Runs as a separate process so a hang or crash in the library can't affect the Hub.
//
// Usage: DeviceReader [udid to skip ...]       battery levels
//        DeviceReader --low-power <udid>       Low Power Mode of that device and its Watch, and its Apple Pencil
// Exit codes: 0 ok, 2 library not installed (or too old for the requested mode).
import Foundation
import BatteryCore

typealias Ptr = UnsafeMutableRawPointer
typealias CStr = UnsafePointer<CChar>

let libraryPaths = ["/opt/homebrew/lib/libimobiledevice-1.0.dylib", "/usr/local/lib/libimobiledevice-1.0.dylib"]
guard let lib = libraryPaths.lazy.compactMap({ dlopen($0, RTLD_NOW | RTLD_GLOBAL) }).first else { exit(2) }

func symbol<T>(_ name: String, _ type: T.Type) -> T {
    // dlsym on the handle also searches the library's own dependencies (libplist, libusbmuxd).
    guard let s = dlsym(lib, name) else { exit(2) }
    return unsafeBitCast(s, to: type)
}

let listDevices = symbol("idevice_get_device_list_extended", (@convention(c) (UnsafeMutablePointer<Ptr?>, UnsafeMutablePointer<Int32>) -> Int32).self)
let freeDeviceList = symbol("idevice_device_list_extended_free", (@convention(c) (Ptr) -> Int32).self)
let openDevice = symbol("idevice_new_with_options", (@convention(c) (UnsafeMutablePointer<Ptr?>, CStr, UInt32) -> Int32).self)
let closeDevice = symbol("idevice_free", (@convention(c) (Ptr) -> Int32).self)
let openLockdown = symbol("lockdownd_client_new_with_handshake", (@convention(c) (Ptr, UnsafeMutablePointer<Ptr?>, CStr) -> Int32).self)
let closeLockdown = symbol("lockdownd_client_free", (@convention(c) (Ptr) -> Int32).self)
let lockdownValue = symbol("lockdownd_get_value", (@convention(c) (Ptr, CStr?, CStr?, UnsafeMutablePointer<Ptr?>) -> Int32).self)
let openCompanion = symbol("companion_proxy_client_start_service", (@convention(c) (Ptr, UnsafeMutablePointer<Ptr?>, CStr) -> Int32).self)
let closeCompanion = symbol("companion_proxy_client_free", (@convention(c) (Ptr) -> Int32).self)
let companionList = symbol("companion_proxy_get_device_registry", (@convention(c) (Ptr, UnsafeMutablePointer<Ptr?>) -> Int32).self)
let companionValue = symbol("companion_proxy_get_value_from_registry", (@convention(c) (Ptr, CStr, CStr, UnsafeMutablePointer<Ptr?>) -> Int32).self)
let plistToXML = symbol("plist_to_xml", (@convention(c) (Ptr, UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>, UnsafeMutablePointer<UInt32>) -> Int32).self)
let plistFree = symbol("plist_free", (@convention(c) (Ptr) -> Void).self)
let plistMemFree = symbol("plist_mem_free", (@convention(c) (Ptr) -> Void).self)
let readPairRecord = symbol("usbmuxd_read_pair_record", (@convention(c) (CStr, UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>, UnsafeMutablePointer<UInt32>) -> Int32).self)

let label = "DeviceBatteries"
let usbOrNetwork: UInt32 = (1 << 1) | (1 << 2)   // IDEVICE_LOOKUP_USBMUX | IDEVICE_LOOKUP_NETWORK

/// Converts and frees a plist_t.
func take(_ node: Ptr?) -> Any? {
    guard let node else { return nil }
    defer { plistFree(node) }
    var xml: UnsafeMutablePointer<CChar>?, length: UInt32 = 0
    guard plistToXML(node, &xml, &length) == 0, let xml else { return nil }
    defer { plistMemFree(xml) }
    return try? PropertyListSerialization.propertyList(from: Data(bytes: xml, count: Int(length)), format: nil)
}

func connectedUDIDs() -> [String] {
    var list: Ptr?, count: Int32 = 0
    guard listDevices(&list, &count) == 0, let list else { return [] }
    defer { _ = freeDeviceList(list) }
    // Array of pointers to structs whose first member is `char *udid`.
    let entries = list.assumingMemoryBound(to: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?.self)
    var udids: [String] = []
    for i in 0..<Int(count) {
        guard let c = entries[i]?.pointee else { continue }
        let udid = String(cString: c)
        if !udids.contains(udid) { udids.append(udid) }   // listed once per connection type
    }
    return udids
}

/// The lockdown handshake would ask an unknown device to trust this Mac; only talk to ones that already do.
func isTrusted(_ udid: String) -> Bool {
    var data: UnsafeMutablePointer<CChar>?, size: UInt32 = 0
    guard readPairRecord(udid, &data, &size) == 0 else { return false }
    free(data)
    return size > 0
}

func watches(of device: Ptr) -> [[String: Any]] {
    // The service answers one request per connection.
    func ask(_ request: (Ptr, UnsafeMutablePointer<Ptr?>) -> Int32) -> Any? {
        var client: Ptr?, node: Ptr?
        guard openCompanion(device, &client, label) == 0, let client else { return nil }
        defer { _ = closeCompanion(client) }
        guard request(client, &node) == 0 else { return nil }
        return take(node)
    }
    let ids = ask { companionList($0, $1) } as? [String] ?? []
    return ids.compactMap { id in
        func value(_ key: String) -> Any? {
            let v = ask { companionValue($0, id, key, $1) }
            return (v as? [String: Any])?[key] ?? v
        }
        guard let name = value("DeviceName") as? String, let level = value("BatteryCurrentCapacity") as? Int else { return nil }
        var out: [String: Any] = ["name": name, "level": level, "model": value("ProductType") as? String ?? "Watch"]
        if let charging = value("BatteryIsCharging") as? Bool { out["charging"] = charging }
        return out
    }
}

func read(_ udid: String) -> [String: Any]? {
    var device: Ptr?
    guard openDevice(&device, udid, usbOrNetwork) == 0, let device else { return nil }
    defer { _ = closeDevice(device) }

    var lockdown: Ptr?
    guard openLockdown(device, &lockdown, label) == 0, let lockdown else { return nil }
    func value(_ domain: String?, _ key: String?) -> Any? {
        var node: Ptr?
        guard lockdownValue(lockdown, domain, key, &node) == 0 else { return nil }
        return take(node)
    }
    let name = value(nil, "DeviceName") as? String
    let model = value(nil, "ProductType") as? String ?? ""
    let battery = value("com.apple.mobile.battery", nil) as? [String: Any]
    _ = closeLockdown(lockdown)

    guard let name, let level = battery?["BatteryCurrentCapacity"] as? Int else { return nil }
    var out: [String: Any] = ["udid": udid, "name": name, "model": model, "level": level]
    if let charging = battery?["BatteryIsCharging"] as? Bool { out["charging"] = charging }
    if model.hasPrefix("iPhone") { out["watches"] = watches(of: device) }
    return out
}

/// Listens to the home screen process's log until it mentions Low Power Mode, for at most `listenLimit` seconds.
/// Every other message is discarded right away; only device names and on/off, and an Apple Pencil's battery, are printed.
func printLowPowerMode(_ udid: String) {
    typealias Callback = @convention(c) (UnsafeRawPointer?, Int, Ptr?) -> Void
    let open = symbol("ostrace_client_start_service", (@convention(c) (Ptr, UnsafeMutablePointer<Ptr?>, CStr) -> Int32).self)
    let close = symbol("ostrace_client_free", (@convention(c) (Ptr) -> Int32).self)
    let pidList = symbol("ostrace_get_pid_list", (@convention(c) (Ptr, UnsafeMutablePointer<Ptr?>) -> Int32).self)
    let start = symbol("ostrace_start_activity", (@convention(c) (Ptr, Ptr, Callback, Ptr?) -> Int32).self)
    let newDict = symbol("plist_new_dict", (@convention(c) () -> Ptr?).self)
    let newInt = symbol("plist_new_int", (@convention(c) (Int64) -> Ptr?).self)
    let setItem = symbol("plist_dict_set_item", (@convention(c) (Ptr, CStr, Ptr) -> Void).self)
    let listenLimit: TimeInterval = 45

    var device: Ptr?
    guard openDevice(&device, udid, usbOrNetwork) == 0, let device else { return }

    var client: Ptr?, node: Ptr?
    guard open(device, &client, label) == 0, let lister = client else { return }
    let listed = pidList(lister, &node) == 0
    _ = close(lister)
    let processes = (listed ? take(node) as? [String: Any] : nil) ?? [:]
    guard let pid = processes.first(where: {
        (($0.value as? [String: Any])?["ProcessName"] ?? $0.value) as? String == "SpringBoard"
    }).flatMap({ Int64($0.key) }) else { return }

    client = nil
    guard open(device, &client, label) == 0, let client, let options = newDict() else { return }
    for (key, value) in [("Pid", pid), ("MessageFilter", 65535), ("StreamFlags", 60)] {
        if let v = newInt(value) { setItem(options, key, v) }
    }
    defer { plistFree(options) }

    let callback: Callback = { buffer, length, _ in
        guard let buffer, let message = logMessage(UnsafeRawBufferPointer(start: buffer, count: length)),
              let entry = LowPowerLog.parse(message) else { return }
        lowPowerLock.withLock {
            if let pencil = PencilLog.parse(message) { pencilFound = pencil; return }
            lowPowerFound[entry.name] = entry.isLowPower
            if LowPowerLog.isDeviceItself(message) { ownName = entry.name }
        }
    }
    guard start(client, options, callback, nil) == 0 else { return }

    let deadline = Date().addingTimeInterval(listenLimit)
    while Date() < deadline, lowPowerLock.withLock({ lowPowerFound.isEmpty }) { usleep(200_000) }
    usleep(1_000_000)   // the devices are logged one after another
    for (name, on) in lowPowerLock.withLock({ lowPowerFound }) {
        guard let json = try? JSONEncoder().encode(LowPowerLog(name: name, isLowPower: on)) else { continue }
        FileHandle.standardOutput.write(json + Data("\n".utf8))
    }
    let (pencil, iPad) = lowPowerLock.withLock { (pencilFound, ownName) }
    if var pencil, let iPad {
        pencil.iPad = iPad
        if let json = try? JSONEncoder().encode(pencil) { FileHandle.standardOutput.write(json + Data("\n".utf8)) }
    }
    exit(0)   // ends the stream; tearing it down politely can block on a phone that went away
}

let lowPowerLock = NSLock()
var lowPowerFound: [String: Bool] = [:]
var pencilFound: PencilLog?
var ownName: String?

/// The text of an os_trace_relay packet (layout: `ostrace_packet_header_t` in libimobiledevice).
func logMessage(_ p: UnsafeRawBufferPointer) -> String? {
    guard p.count >= 129 else { return nil }
    func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: p.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }
    func u32(_ at: Int) -> Int { Int(UInt32(littleEndian: p.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
    let start = u32(5) + u16(37) + u16(107), length = u32(109)   // header, process path, image path
    guard start < p.count, length > 0 else { return nil }
    return String(decoding: p[start..<min(p.count, start + length)], as: UTF8.self)
}

if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--low-power" {
    let udid = CommandLine.arguments[2]
    if isTrusted(udid) { printLowPowerMode(udid) }
    exit(0)
}

let skip = Set(CommandLine.arguments.dropFirst())
for udid in connectedUDIDs() where !skip.contains(udid) && isTrusted(udid) {
    guard let result = read(udid), let json = try? JSONSerialization.data(withJSONObject: result) else { continue }
    FileHandle.standardOutput.write(json + Data("\n".utf8))
}
