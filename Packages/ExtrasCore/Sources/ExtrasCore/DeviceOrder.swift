import Foundation

public struct KnownDevice: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public init(id: String, name: String) { self.id = id; self.name = name }
}

/// The user's order of microphones or speakers, including ones that aren't connected now.
public struct DeviceOrder: Codable, Equatable, Sendable {
    public private(set) var devices: [KnownDevice]

    public init(_ devices: [KnownDevice] = []) { self.devices = devices }

    /// Adds devices not seen before, on top or at the bottom, and picks up new names.
    public mutating func add(_ connected: [KnownDevice], newOnTop: Bool) {
        for device in connected {
            if let i = devices.firstIndex(where: { $0.id == device.id }) { devices[i].name = device.name }
            else if newOnTop { devices.insert(device, at: 0) }
            else { devices.append(device) }
        }
    }

    public mutating func move(_ id: String, to index: Int) {
        guard let from = devices.firstIndex(where: { $0.id == id }), devices.indices.contains(index) else { return }
        devices.insert(devices.remove(at: from), at: index)
    }

    public func best(of connected: Set<String>) -> String? { devices.first { connected.contains($0.id) }?.id }
}

/// Which device to switch to after some were connected or disconnected, or nil to leave things as they are.
/// Only undoes what the change caused, so a device the user picked by hand stays.
/// - previous: in use before the change. current: in use now, perhaps because macOS switched by itself.
public func deviceToUse(order: DeviceOrder, connected: Set<String>, added: Set<String>,
                        previous: String?, current: String?) -> String? {
    guard let best = order.best(of: connected) else { return nil }
    let wanted: String? = if added.contains(best) { best }
        else if previous.map(connected.contains) != true { best }
        else if let current, added.contains(current) { previous }
        else { nil }
    return wanted == current ? nil : wanted
}

/// The speakers to play an app's sound on, or nil when macOS can do it without help.
/// - chosen: the user's pick for this app, used while it's connected. current: what the Mac uses.
public func speakersForApp(volume: Double, chosen: String?, connected: Set<String>, current: String?) -> String? {
    let wanted = chosen.flatMap { connected.contains($0) ? $0 : nil } ?? current
    return volume != 1 || wanted != current ? wanted : nil   // quieter or boosted
}

/// Where a row lands when dragged.
public func dropIndex(from index: Int, distance: Double, rowHeight: Double, count: Int) -> Int {
    min(max(index + Int((distance / rowHeight).rounded()), 0), max(count - 1, 0))
}
