import AppKit
import Combine
import ExtrasCore

/// Brightness of the Mac's own screen, external monitors and the keyboard.
@MainActor
final class Displays: ObservableObject {
    struct Monitor: Identifiable, Equatable {
        enum State { case checking, ready, unsupported }
        let id: CGDirectDisplayID
        let name: String
        var state = State.checking
        /// From 0 to 1.
        var brightness = 1.0
        /// Controlled by macOS, not over the cable.
        var isApple = false
        /// Brightness follows the light sensor; nil without one.
        var isAutomatic: Bool?

        /// The Mac's own screen, drawn as a laptop. Only screens macOS controls can be, since it answers yes for unknown ids.
        var isBuiltIn: Bool { isApple && CGDisplayIsBuiltin(id) != 0 }
    }

    struct Keyboard: Equatable {
        var brightness: Double
        /// Follows the light sensor ("Adjust keyboard brightness in low light"); nil when this Mac can't say.
        var isAutomatic: Bool?
        /// macOS keeps the light off and ignores levels set here, until isAutomatic is turned off.
        var isOffInBrightRoom: Bool
    }

    @Published private(set) var monitors: [Monitor] = []
    @Published private(set) var keyboard: Keyboard?
    /// A monitor's new level, after a brightness key.
    let keyChanges = PassthroughSubject<Double, Never>()
    private(set) lazy var keys = BrightnessKeys { [weak self] in self?.keyPressed(isUp: $0, isFine: $1) ?? false }
    private let light = KeyboardLight()
    private var lastKeyboardChange = Date.distantPast
    private var links: [CGDirectDisplayID: MonitorLink] = [:]
    private var highest: [CGDirectDisplayID: Int] = [:]
    /// The latest wanted level; while one is being sent, those in between are skipped.
    private var wanted: [CGDirectDisplayID: Int] = [:]
    private var isSending = false
    private var lastChange = Date.distantPast
    private var checking: Task<Void, Never>?
    private var observer: NSObjectProtocol?

    init() {
        if Demo.isOn {
            monitors = Demo.monitors()
            keyboard = Demo.keyboard
            return
        }
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.screensChanged() }
        }
        screensChanged()
        _ = keys
    }

    /// False when macOS should do it: on its own screens, or when the monitor doesn't answer.
    private func keyPressed(isUp: Bool, isFine: Bool) -> Bool {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }),
              let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let monitor = monitors.first(where: { $0.id == id }), !monitor.isApple, monitor.state == .ready else { return false }
        let level = brightnessStep(from: monitor.brightness, up: isUp, isFine: isFine)
        set(level, for: id)
        keyChanges.send(level)
        return true
    }

    func stop() {
        if !Demo.isOn { keys.stop() }
        observer.map(NotificationCenter.default.removeObserver)
        checking?.cancel()
        monitors = []
        keyboard = nil
    }

    private func screensChanged() {
        let connected = NSScreen.screens.compactMap { screen -> Monitor? in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { return nil }
            if let level = AppleScreen.brightness(of: id) {
                return Monitor(id: id, name: screen.localizedName, state: .ready, brightness: level, isApple: true,
                               isAutomatic: AppleScreen.isAutomatic(id))
            }
            // Sidecar and AirPlay screens ("aapl") have no cable; real monitors have a much smaller number.
            guard CGDisplayIsBuiltin(id) == 0, CGDisplayVendorNumber(id) != 0x6161_706C else { return nil }
            return monitors.first { $0.id == id && !$0.isApple } ?? Monitor(id: id, name: screen.localizedName)
        }
        .sorted { CGDisplayIsBuiltin($0.id) > CGDisplayIsBuiltin($1.id) }
        if connected != monitors { monitors = connected }
        follow()
        check(attempts: 4)
    }

    /// Picks up changes made with the keys or by macOS itself. Quick, unlike asking a monitor.
    func follow() {
        if Demo.isOn { return }
        if lastChange < .now - 1 {
            for index in monitors.indices where monitors[index].isApple {
                if let level = AppleScreen.brightness(of: monitors[index].id), level != monitors[index].brightness { monitors[index].brightness = level }
                let isAutomatic = AppleScreen.isAutomatic(monitors[index].id)
                if isAutomatic != monitors[index].isAutomatic { monitors[index].isAutomatic = isAutomatic }
            }
        }
        if let light, lastKeyboardChange < .now - 1 {
            let new = Keyboard(brightness: light.level, isAutomatic: light.isAutomatic, isOffInBrightRoom: light.isOffInBrightRoom)
            if new != keyboard { keyboard = new }
        }
    }

    func setKeyboard(_ brightness: Double) {
        if Demo.isOn { keyboard?.brightness = brightness; return }
        guard let light else { return }
        keyboard?.brightness = brightness
        lastKeyboardChange = .now
        if !light.set(brightness) { extrasLog.error("keyboard didn't take the brightness") }
    }

    func setKeyboardAutomatic(_ isOn: Bool) {
        if Demo.isOn { keyboard?.isAutomatic = isOn; return }
        guard let light else { return }
        if !light.setAutomatic(isOn) { extrasLog.error("keyboard didn't take automatic brightness") }
        keyboard?.isAutomatic = isOn
        if isOn {
            // Let the next look at the light show what macOS does with it.
            lastKeyboardChange = .distantPast
        } else {
            // A light macOS kept off stays off until a level is set.
            if keyboard?.isOffInBrightRoom == true { setKeyboard(max(keyboard?.brightness ?? 0, 0.5)) }
            keyboard?.isOffInBrightRoom = false
        }
    }

    /// For the Mac's own screen and Apple's monitors.
    func setAutomatic(_ isOn: Bool, for id: CGDirectDisplayID) {
        guard let index = monitors.firstIndex(where: { $0.id == id }), monitors[index].isAutomatic != nil else { return }
        if Demo.isOn { monitors[index].isAutomatic = isOn; return }
        if !AppleScreen.setAutomatic(isOn, of: id) { extrasLog.error("screen didn't take automatic brightness") }
        monitors[index].isAutomatic = isOn
    }

    /// Reads the levels again, since the monitor's own buttons change them too.
    func refresh() { if !Demo.isOn { check(attempts: 1) } }

    /// A monitor that was just connected may need a few seconds before it answers.
    private func check(attempts: Int) {
        checking?.cancel()
        let ids = monitors.filter { !$0.isApple }.map(\.id)
        guard !ids.isEmpty else { return }
        checking = Task { [weak self] in
            for attempt in 1...attempts {
                let start = Date()
                let (links, levels) = await Self.read(ids)
                guard let self, !Task.isCancelled else { return }
                self.links = links
                for index in self.monitors.indices where !self.monitors[index].isApple {
                    let id = self.monitors[index].id
                    if let level = levels[id] {
                        self.highest[id] = level.max
                        self.monitors[index].state = .ready
                        // Not while it's being changed here: the answer would be out of date.
                        if self.lastChange < start - 1 { self.monitors[index].brightness = Double(level.current) / Double(level.max) }
                    } else if attempt == attempts, self.monitors[index].state == .checking {
                        self.monitors[index].state = .unsupported
                    }
                }
                extrasLog.info("monitors \(ids.count), linked \(links.count), answered \(levels.count)")
                if levels.count == ids.count { return }
                try? await Task.sleep(for: .seconds(2))
                if Task.isCancelled { return }
            }
        }
    }

    private static func read(_ ids: [CGDirectDisplayID]) async -> ([CGDirectDisplayID: MonitorLink], [CGDirectDisplayID: MonitorMessages.Level]) {
        await withCheckedContinuation { done in
            MonitorLink.queue.async {
                let links = MonitorLink.find(for: ids)
                done.resume(returning: (links, links.compactMapValues { $0.brightness() }))
            }
        }
    }

    func set(_ brightness: Double, for id: CGDirectDisplayID) {
        guard let index = monitors.firstIndex(where: { $0.id == id }) else { return }
        if Demo.isOn { monitors[index].brightness = brightness; return }
        if monitors[index].isApple {
            monitors[index].brightness = brightness
            lastChange = .now
            if !AppleScreen.setBrightness(brightness, of: id) { extrasLog.error("screen didn't take the brightness") }
            return
        }
        guard let highest = highest[id] else { return }
        monitors[index].brightness = brightness
        lastChange = .now
        wanted[id] = Int((brightness * Double(highest)).rounded())
        sendNext()
    }

    private func sendNext() {
        guard !isSending, let (id, value) = wanted.first else { return }
        wanted[id] = nil
        guard let link = links[id] else { return sendNext() }
        isSending = true
        MonitorLink.queue.async {
            let ok = link.setBrightness(value)
            DispatchQueue.main.async {
                if !ok { extrasLog.error("monitor didn't take the brightness") }
                self.isSending = false
                self.sendNext()
            }
        }
    }
}
