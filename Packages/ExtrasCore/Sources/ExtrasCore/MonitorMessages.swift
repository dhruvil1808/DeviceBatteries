import Foundation

/// The messages of DDC/CI, the standard that monitors use for their settings, sent over the display cable.
public enum MonitorMessages {
    /// The monitor's address, and where messages to it are written.
    public static let address: UInt32 = 0x37, offset: UInt32 = 0x51
    public static let replyLength = 11
    private static let brightness: UInt8 = 0x10

    public struct Level: Equatable, Sendable {
        public let current: Int, max: Int
        public init(current: Int, max: Int) { self.current = current; self.max = max }
    }

    public static func setBrightness(_ value: Int) -> [UInt8] {
        let value = UInt16(clamping: value)
        return finished([0x84, 0x03, brightness, UInt8(value >> 8), UInt8(value & 0xFF)], seed: 0x6E ^ 0x51)
    }

    /// Monitors differ in whether the checksum covers the offset, so ask in both ways.
    public static func askForBrightness(checksumCoversOffset: Bool) -> [UInt8] {
        finished([0x82, 0x01, brightness], seed: checksumCoversOffset ? 0x6E ^ 0x51 : 0x6E)
    }

    /// nil when it's damaged, about something else, or says that brightness isn't supported.
    public static func level(from reply: [UInt8]) -> Level? {
        guard reply.count == replyLength, reply.dropLast().reduce(0x50, ^) == reply.last,
              reply[2] == 0x02, reply[3] == 0, reply[4] == brightness else { return nil }
        let max = Int(reply[6]) << 8 | Int(reply[7]), current = Int(reply[8]) << 8 | Int(reply[9])
        return max > 0 ? Level(current: min(current, max), max: max) : nil
    }

    private static func finished(_ bytes: [UInt8], seed: UInt8) -> [UInt8] { bytes + [bytes.reduce(seed, ^)] }
}

/// Who made a monitor and which one it is, from the description it sends (EDID). Matches macOS's own numbers.
public struct MonitorIdentity: Equatable, Sendable {
    public let vendor: UInt32, model: UInt32, serial: UInt32
    public init(vendor: UInt32, model: UInt32, serial: UInt32) { self.vendor = vendor; self.model = model; self.serial = serial }

    public init?(edid: Data) {
        let bytes = [UInt8](edid.prefix(16))
        guard bytes.count == 16, bytes.prefix(8) == [0, 255, 255, 255, 255, 255, 255, 0] else { return nil }
        vendor = UInt32(bytes[8]) << 8 | UInt32(bytes[9])
        model = UInt32(bytes[11]) << 8 | UInt32(bytes[10])
        serial = (0..<4).reduce(0) { $0 | UInt32(bytes[12 + $1]) << (8 * $1) }
    }
}
