import CoreGraphics
import ExtrasCore
import Foundation
import IOKit

/// The connection to one monitor's settings, over its cable. macOS has no public way to do this on Apple silicon.
/// Slow, so only for use on `queue`.
final class MonitorLink: @unchecked Sendable {
    static let queue = DispatchQueue(label: "monitors", qos: .userInitiated)

    private typealias Create = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?
    private typealias Transfer = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn
    private typealias CopyEDID = @convention(c) (CFTypeRef, UnsafeMutablePointer<Unmanaged<CFData>?>) -> IOReturn

    private static func function<T>(_ name: String, as type: T.Type) -> T? {
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), name).map { unsafeBitCast($0, to: type) }
    }
    private static let create = function("IOAVServiceCreateWithService", as: Create.self)
    private static let read = function("IOAVServiceReadI2C", as: Transfer.self)
    private static let write = function("IOAVServiceWriteI2C", as: Transfer.self)
    private static let copyEDID = function("IOAVServiceCopyEDID", as: CopyEDID.self)

    private let service: CFTypeRef
    private let identity: MonitorIdentity?

    private init(service: CFTypeRef) {
        self.service = service
        var data: Unmanaged<CFData>?
        let result = Self.copyEDID?(service, &data)
        identity = result == kIOReturnSuccess ? data.flatMap { MonitorIdentity(edid: $0.takeRetainedValue() as Data) } : nil
    }

    /// Links for these displays; those without one can't be controlled.
    static func find(for displays: [CGDirectDisplayID]) -> [CGDirectDisplayID: MonitorLink] {
        guard let create, !displays.isEmpty else { return [:] }
        var iterator = io_iterator_t()
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iterator) == KERN_SUCCESS else { return [:] }
        defer { IOObjectRelease(iterator) }
        var links: [MonitorLink] = []
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            let location = IORegistryEntryCreateCFProperty(entry, "Location" as CFString, nil, 0)?.takeRetainedValue() as? String
            if location == "External", let service = create(nil, entry)?.takeRetainedValue() { links.append(MonitorLink(service: service)) }
        }
        var found: [CGDirectDisplayID: MonitorLink] = [:]
        for display in displays {
            let wanted = MonitorIdentity(vendor: CGDisplayVendorNumber(display), model: CGDisplayModelNumber(display), serial: CGDisplaySerialNumber(display))
            // Two of the same monitor can share a serial number, so each link is used once.
            guard let index = links.firstIndex(where: { $0.identity == wanted })
                ?? links.firstIndex(where: { $0.identity?.vendor == wanted.vendor && $0.identity?.model == wanted.model }) else { continue }
            found[display] = links.remove(at: index)
        }
        // With one left on each side there's no doubt.
        let rest = displays.filter { found[$0] == nil }
        if rest.count == 1, links.count == 1 { found[rest[0]] = links[0] }
        return found
    }

    /// Monitors often miss a message, so it's asked a few times.
    func brightness() -> MonitorMessages.Level? {
        guard let read = Self.read else { return nil }
        for attempt in 0..<6 {
            guard send(MonitorMessages.askForBrightness(checksumCoversOffset: attempt % 2 == 1)) else { usleep(20_000); continue }
            usleep(50_000)
            var reply = [UInt8](repeating: 0, count: MonitorMessages.replyLength)
            if read(service, MonitorMessages.address, 0, &reply, UInt32(reply.count)) == kIOReturnSuccess,
               let level = MonitorMessages.level(from: reply) { return level }
            usleep(20_000)
        }
        return nil
    }

    @discardableResult
    func setBrightness(_ value: Int) -> Bool {
        let message = MonitorMessages.setBrightness(value)
        for _ in 0..<4 where send(message) {
            usleep(10_000)
            send(message)   // some monitors ignore the first one
            return true
        }
        return false
    }

    @discardableResult
    private func send(_ message: [UInt8]) -> Bool {
        guard let write = Self.write else { return false }
        var message = message
        usleep(10_000)   // monitors need a pause between messages
        return write(service, MonitorMessages.address, MonitorMessages.offset, &message, UInt32(message.count)) == kIOReturnSuccess
    }
}
