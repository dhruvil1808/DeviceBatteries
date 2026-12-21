import AppKit
import BatteryCore
import Combine
import CoreAudio
import SwiftUI

/// Something shown beside the closed notch for a few seconds: a symbol on the left, a level on the right.
struct Notice: Equatable {
    let symbol: String
    /// nil shows a checkmark: connected, but the level isn't known.
    var level: Int?
    let color: Color
}

/// Tells the island about the charger, headphones, low and full batteries, and files waiting to be pasted.
@MainActor
final class LiveInfo {
    private let hub: HubController
    private let model: IslandModel
    private var subscriptions: Set<AnyCancellable> = []
    private var devices: ChangeListener?
    private var headphones: Set<String> = []
    private var waiting: [Notice] = []
    private var showing: Task<Void, Never>?
    private static let duration: Duration = .seconds(4)

    static var isOn: Bool { UserDefaults.standard.object(forKey: "liveInfo") as? Bool ?? true }

    init(hub: HubController, extras: Extras, model: IslandModel) {
        self.hub = hub
        self.model = model
        hub.reminders.onRemind = { [weak self] item, isFull in
            self?.show(Notice(symbol: item.symbol, level: item.level, color: isFull ? LevelBand.good.color : LevelBand.low.color))
        }
        // The first value is only how things are at launch.
        hub.$isPluggedIn.removeDuplicates().dropFirst().filter { $0 }.sink { [weak self] _ in
            // The reading that comes with it is already in place.
            guard let level = self?.hub.readings.first(where: { $0.kind == .mac })?.level else { return }
            self?.show(Notice(symbol: "battery.100percent.bolt", level: level, color: LevelBand.good.color))
        }
        .store(in: &subscriptions)
        extras.$keys.map { $0?.$cutFileCount.eraseToAnyPublisher() ?? Just(0).eraseToAnyPublisher() }.switchToLatest()
            .removeDuplicates().sink { [weak model] in model?.cutFileCount = $0 }.store(in: &subscriptions)
        headphones = Set(Self.findHeadphones().keys)
        devices = ChangeListener(.system, kAudioHardwarePropertyDevices) { [weak self] in self?.devicesChanged() }
    }

    func stop() {
        subscriptions = []
        devices?.stop()
        hub.reminders.onRemind = nil
        showing?.cancel()
        waiting = []
        model.notice = nil
        model.cutFileCount = 0
    }

    /// One after another. Nothing is shown while the panel is open, since it's all in there.
    func show(_ notice: Notice) {
        guard Self.isOn, !model.isOpen, !waiting.contains(notice), model.notice != notice else { return }
        waiting.append(notice)
        guard showing == nil else { return }
        showing = Task { [weak self] in
            while let self, !Task.isCancelled, !waiting.isEmpty {
                model.notice = waiting.removeFirst()
                try? await Task.sleep(for: Self.duration)
                model.notice = nil
                try? await Task.sleep(for: .milliseconds(500))
            }
            self?.showing = nil
        }
    }

    /// Bluetooth headphones and speakers by id, with their names.
    private static func findHeadphones() -> [String: String] {
        var found: [String: String] = [:]
        for device in AudioObjectID.system.ids(kAudioHardwarePropertyDevices) {
            let transport = device.number(kAudioDevicePropertyTransportType)
            guard transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE,
                  !device.ids(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput).isEmpty,
                  let id = device.string(kAudioDevicePropertyDeviceUID) else { continue }
            found[id] = device.string(kAudioObjectPropertyName) ?? ""
        }
        return found
    }

    private func devicesChanged() {
        let found = Self.findHeadphones()
        let new = found.filter { !headphones.contains($0.key) }
        headphones = Set(found.keys)
        for name in new.values where hub.isOn { announce(name, since: .now) }
    }

    /// The level comes from Bluetooth, which can take a moment to know it.
    private func announce(_ name: String, since start: Date) {
        Task { [weak self] in
            var item: DisplayItem?
            for _ in 0..<3 where item == nil {
                self?.hub.pollBluetooth()
                try? await Task.sleep(for: .seconds(1.5))
                item = self?.hub.items.first {
                    $0.reading.name.localizedCaseInsensitiveCompare(name) == .orderedSame && $0.reading.isConnected
                        && $0.reading.updatedAt >= start
                }
            }
            // Gone again meanwhile.
            guard let self, Self.findHeadphones().values.contains(name) else { return }
            let band = item.map { LevelBand(level: $0.level) } ?? .good
            show(Notice(symbol: item?.symbol ?? "headphones", level: item?.level, color: band.color))
        }
    }
}
