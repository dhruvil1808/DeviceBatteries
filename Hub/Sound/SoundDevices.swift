import CoreAudio
import Foundation
import ExtrasCore

/// The microphones or the speakers: what's connected, what's in use, and the user's order.
@MainActor
final class SoundDevices: ObservableObject {
    enum Kind: String { case input, output }

    let kind: Kind
    @Published private(set) var connected: [String: AudioObjectID] = [:]
    @Published private(set) var current: String?
    @Published private(set) var order: DeviceOrder { didSet { save(order, "order") } }
    /// Switch by the user's order when devices are connected or disconnected.
    @Published var isAutomatic: Bool { didSet { UserDefaults.standard.set(isAutomatic, forKey: key("automatic")) } }
    /// After the device in use or the connected ones changed.
    var onChange: () -> Void = {}

    private var listeners: [ChangeListener] = []
    /// macOS switches by itself a moment after a device is connected; until then this is what to undo.
    private var recentChange: (added: Set<String>, previous: String?, until: Date)?

    init(_ kind: Kind) {
        self.kind = kind
        let defaults = UserDefaults.standard
        if Demo.isOn {
            isAutomatic = false
            let devices = Demo.devices(kind)
            order = DeviceOrder(devices)
            connected = Dictionary(uniqueKeysWithValues: devices.enumerated().map { ($1.id, AudioObjectID(0xDE00 + $0)) })
            current = devices.first?.id
            return
        }
        isAutomatic = defaults.object(forKey: "\(kind.rawValue).automatic") as? Bool ?? (kind == .input)
        order = defaults.data(forKey: "\(kind.rawValue).order").flatMap { try? JSONDecoder().decode(DeviceOrder.self, from: $0) } ?? DeviceOrder()
        connected = find()
        current = readCurrent()
        listeners = [
            ChangeListener(.system, kAudioHardwarePropertyDevices) { [weak self] in self?.devicesChanged() },
            ChangeListener(.system, defaultSelector) { [weak self] in self?.currentChanged() },
        ]
    }

    /// Devices are no longer watched or switched.
    func stop() {
        listeners.forEach { $0.stop() }
        listeners = []
    }

    /// Connected devices in the user's order; all known ones while reordering.
    func list(all: Bool) -> [KnownDevice] { order.devices.filter { all || connected[$0.id] != nil } }

    func name(_ id: String) -> String { order.devices.first { $0.id == id }?.name ?? "Unknown device" }

    func symbol(_ id: String) -> String {
        let connection: DeviceConnection = switch connected[id]?.number(kAudioDevicePropertyTransportType) {
        case kAudioDeviceTransportTypeBuiltIn: .builtIn
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: .bluetooth
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort, kAudioDeviceTransportTypeThunderbolt: .display
        case kAudioDeviceTransportTypeAirPlay: .airPlay
        default: .other
        }
        return deviceSymbol(name: name(id), connection: connection, isMicrophone: kind == .input)
    }

    func use(_ id: String) {
        recentChange = nil   // picked by hand
        if Demo.isOn { current = id; return }
        select(id)
    }

    func move(_ id: String, to index: Int) { order.move(id, to: index) }

    private func select(_ id: String) {
        guard let device = connected[id] else { return }
        let ok = AudioObjectID.system.set(defaultSelector, to: device)
        extrasLog.info("\(self.kind.rawValue, privacy: .public) switched: \(ok)")
    }

    private func devicesChanged() {
        let before = Set(connected.keys), previous = current
        let found = find()
        connected = found
        guard Set(found.keys) != before else { return }
        onChange()
        let added = Set(found.keys).subtracting(before)
        // Several changes in a row belong together: keep what was in use before the first.
        let first = recentChange.flatMap { $0.until > .now ? $0 : nil }
        recentChange = (added.union(first?.added ?? []), first?.previous ?? previous, .now + 5)
        currentChanged()
    }

    private func currentChanged() {
        let now = readCurrent()
        if now != current { current = now; onChange() }
        guard isAutomatic, let change = recentChange, change.until > .now,
              let id = deviceToUse(order: order, connected: Set(connected.keys), added: change.added,
                                   previous: change.previous, current: now) else { return }
        select(id)
    }

    private func find() -> [String: AudioObjectID] {
        let scope = kind == .input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput
        var found: [String: AudioObjectID] = [:], known: [KnownDevice] = []
        for device in AudioObjectID.system.ids(kAudioHardwarePropertyDevices) {
            guard !device.ids(kAudioDevicePropertyStreams, scope: scope).isEmpty,
                  let id = device.string(kAudioDevicePropertyDeviceUID), !id.hasPrefix(AppTap.deviceIDPrefix) else { continue }
            found[id] = device
            known.append(KnownDevice(id: id, name: device.string(kAudioObjectPropertyName) ?? "Unknown device"))
        }
        // New speakers are usually ones you just put on; a new microphone shouldn't take over.
        var updated = order
        updated.add(known, newOnTop: kind == .output)
        if updated != order { order = updated }
        return found
    }

    private func readCurrent() -> String? {
        AudioObjectID.system.number(defaultSelector).flatMap { $0 == 0 ? nil : $0.string(kAudioDevicePropertyDeviceUID) }
    }

    private var defaultSelector: AudioObjectPropertySelector {
        kind == .input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice
    }

    private func key(_ name: String) -> String { "\(kind.rawValue).\(name)" }
    private func save(_ value: some Encodable, _ name: String) {
        if Demo.isOn { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key(name))
    }
}
