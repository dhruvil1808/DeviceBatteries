import AppKit
import BatteryCore
import Combine
import CoreAudio
import SwiftUI

/// Something shown beside the closed notch for a few seconds: a symbol on the left, a level or mark on the right.
struct Notice: Equatable {
    let symbol: String
    /// nil shows `mark`: done or connected, but there's no level.
    var level: Int?
    let color: Color
    var mark = "checkmark"
    /// Instead of the level or mark.
    var text: String?
}

/// Tells the island about the charger, headphones, low and full batteries, brightness keys, the microphone and cut files.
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
    private let microphone: MicrophoneMute
    private let volume = SystemVolume()
    private let volumeKeys: VolumeKeys
    private let camera = CameraWatch()
    private let screenshots = ScreenshotWatch()
    private var screenshotShown: Task<Void, Never>?

    static var isOn: Bool { UserDefaults.standard.object(forKey: "liveInfo") as? Bool ?? true }

    init(hub: HubController, extras: Extras, model: IslandModel) {
        self.hub = hub
        self.model = model
        microphone = extras.microphone
        volumeKeys = VolumeKeys(volume: volume)
        volumeKeys.takesKeys = { [weak model] in model?.isOpen == false }
        volume.onChange = { [weak self] level, isMuted in
            guard LiveItem.volume.isOn else { return }
            let percent = Int((level * 100).rounded())
            if isMuted || percent == 0 {
                self?.showNow(Notice(symbol: "speaker.slash.fill", color: .white, text: isMuted ? "Muted" : nil))
            } else {
                let symbol = level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
                self?.showNow(Notice(symbol: symbol, level: percent, color: .white))
            }
        }
        camera.onChange = { [weak model] in model?.isCameraOn = $0 }
        model.isCameraOn = camera.isOn
        screenshots.onNew = { [weak self] in if LiveItem.screenshots.isOn { self?.showScreenshot($0, shelf: extras.shelf) } }
        model.onScreenshot = { screenshot in
            if let shelf = extras.shelf, UserDefaults.standard.bool(forKey: "welcomed") {
                shelf.add([screenshot.url])
                return true
            }
            NSWorkspace.shared.open(screenshot.url)
            return false
        }
        model.onStopTimer = { [weak timer = extras.timer] in timer?.stop() }
        extras.timer.$state.sink { [weak model] state in
            guard let model else { return }
            if case .running(let end) = state { model.timerEnd = end } else { model.timerEnd = nil }
            model.isTimerDone = state == .done
        }
        .store(in: &subscriptions)
        extras.awake.$state.sink { [weak model] in model?.awake = $0 }.store(in: &subscriptions)
        hub.reminders.onRemind = { [weak self] item, isFull in
            guard LiveItem.batteries.isOn else { return }
            self?.show(Notice(symbol: item.symbol, level: item.level, color: isFull ? LevelBand.good.color : LevelBand.low.color))
        }
        // The first value is only how things are at launch.
        hub.$isPluggedIn.removeDuplicates().dropFirst().filter { $0 }.sink { [weak self] _ in
            // The reading that comes with it is already in place.
            guard LiveItem.charger.isOn, let level = self?.hub.readings.first(where: { $0.kind == .mac })?.level else { return }
            self?.show(Notice(symbol: "battery.100percent.bolt", level: level, color: LevelBand.good.color))
        }
        .store(in: &subscriptions)
        extras.$keys.map { $0?.$cutFileCount.eraseToAnyPublisher() ?? Just(0).eraseToAnyPublisher() }.switchToLatest()
            .removeDuplicates().sink { [weak model] in model?.cutFileCount = $0 }.store(in: &subscriptions)
        extras.$displays.map { $0?.keyChanges.eraseToAnyPublisher() ?? Empty().eraseToAnyPublisher() }.switchToLatest()
            .filter { _ in LiveItem.brightness.isOn }
            .sink { [weak self] in
                self?.showNow(Notice(symbol: "sun.max.fill", level: Int(($0 * 100).rounded()), color: .white))
            }
            .store(in: &subscriptions)
        microphone.$isMuted.sink { [weak model] in model?.isMicrophoneMuted = $0 }.store(in: &subscriptions)
        // The player while a song plays; with Sound off there's none.
        extras.$sound.map { $0?.nowPlaying.$track.eraseToAnyPublisher() ?? Just(nil).eraseToAnyPublisher() }.switchToLatest()
            .map { $0?.isPlaying == true ? $0?.player : nil }.removeDuplicates()
            .sink { [weak model] in model?.song = $0 }.store(in: &subscriptions)
        microphone.onToggle = { [weak self] worked in
            guard let self else { return }
            if !worked {
                showNow(Notice(symbol: "mic.fill", color: .orange, mark: "exclamationmark.triangle.fill"))
            } else {
                // While muted that shows by itself, without a notice in front of it.
                showNow(microphone.isMuted ? nil : Notice(symbol: "mic.fill", color: LevelBand.good.color))
            }
        }
        headphones = Set(Self.findHeadphones().keys)
        devices = ChangeListener(.system, kAudioHardwarePropertyDevices) { [weak self] in self?.devicesChanged() }
    }

    func stop() {
        subscriptions = []
        devices?.stop()
        hub.reminders.onRemind = nil
        microphone.onToggle = { _ in }
        model.isMicrophoneMuted = false
        volume.stop()
        volumeKeys.stop()
        camera.stop()
        screenshots.stop()
        screenshotShown?.cancel()
        model.isCameraOn = false
        model.screenshot = nil
        model.timerEnd = nil
        model.isTimerDone = false
        model.awake = .off
        model.onScreenshot = { _ in false }
        model.onStopTimer = {}
        showing?.cancel()
        waiting = []
        model.notice = nil
        model.cutFileCount = 0
        model.song = nil
    }

    /// One after another. Nothing is shown while the panel is open, since it's all in there.
    func show(_ notice: Notice) {
        guard Self.isOn, !model.isOpen, !waiting.contains(notice), model.notice != notice else { return }
        waiting.append(notice)
        if showing == nil { showWaiting() }
    }

    /// The answer to a key press: right away, before anything that's waiting.
    private func showNow(_ notice: Notice?) {
        guard Self.isOn, !model.isOpen else { return }
        showing?.cancel()
        model.notice = notice
        showWaiting(after: .seconds(1.5))
    }

    private func showWaiting(after pause: Duration? = nil) {
        showing = Task { [weak self] in
            // A cancelled one has been replaced, so it mustn't touch what's shown now.
            if let pause {
                try? await Task.sleep(for: pause)
                guard !Task.isCancelled else { return }
                self?.model.notice = nil
                try? await Task.sleep(for: .milliseconds(500))
            }
            while let self, !Task.isCancelled, !waiting.isEmpty {
                model.notice = waiting.removeFirst()
                try? await Task.sleep(for: Self.duration)
                guard !Task.isCancelled else { return }
                model.notice = nil
                try? await Task.sleep(for: .milliseconds(500))
            }
            if !Task.isCancelled { self?.showing = nil }
        }
    }

    /// For a few seconds; a click puts it on the Shelf.
    private func showScreenshot(_ url: URL, shelf: ShelfStore?) {
        guard Self.isOn, !model.isOpen else { return }
        let picture = NSImage(contentsOf: url) ?? NSWorkspace.shared.icon(forFile: url.path)
        screenshotShown?.cancel()
        model.screenshot = IslandModel.Screenshot(url: url, picture: picture, goesToShelf: shelf != nil)
        screenshotShown = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { self?.model.screenshot = nil }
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
        for name in new.values where hub.isOn && LiveItem.headphones.isOn { announce(name, since: .now) }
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
