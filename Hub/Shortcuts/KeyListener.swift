import AppKit
import Carbon.HIToolbox
import ExtrasCore

/// Watches key presses and swaps the Windows ones for what the Mac understands. Nothing typed is stored or logged.
@MainActor
final class KeyListener: ObservableObject {
    @Published private(set) var isAllowed = AXIsProcessTrusted()
    @Published private(set) var cutFileCount = 0
    @Published var enabled: Set<Shortcut> {
        didSet { UserDefaults.standard.set(Shortcut.allCases.filter { !enabled.contains($0) }.map(\.rawValue), forKey: "shortcutsOff") }
    }

    private let onMuteMicrophone: () -> Void
    private var tap: CFMachPort?
    private var cut = CutState()
    private var held: Set<Int64> = []
    private var timer: Timer?
    private let snapper = WindowSnapper()
    private let switcher = WindowSwitcher()
    /// Marks key presses sent by this app, so it doesn't react to them.
    private static let mark: Int64 = 0x4D455854

    init(onMuteMicrophone: @escaping () -> Void) {
        self.onMuteMicrophone = onMuteMicrophone
        let off = UserDefaults.standard.stringArray(forKey: "shortcutsOff") ?? []
        enabled = Set(Shortcut.allCases.filter { !off.contains($0.rawValue) })
        update()
        // macOS doesn't say when the permission or the clipboard changes.
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        timer?.tolerance = 0.5
    }

    func stop() {
        switcher.cancel()
        timer?.invalidate()
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
    }

    private func update() {
        let allowed = AXIsProcessTrusted()
        if allowed != isAllowed { isAllowed = allowed }
        if allowed, tap == nil { start() }
        if !allowed, let tap { CFMachPortInvalidate(tap); self.tap = nil }
        let count = hasCutFiles() ? NSPasteboard.general.pasteboardItems?.filter { $0.types.contains(.fileURL) }.count ?? 0 : 0
        if count != cutFileCount { cutFileCount = count }
    }

    private func start() {
        let events = CGEventMask(1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue
                                 | 1 << CGEventType.flagsChanged.rawValue)
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: events,
                                callback: { proxy, type, event, info in
            let listener = Unmanaged<KeyListener>.fromOpaque(info!).takeUnretainedValue()
            return MainActor.assumeIsolated { listener.handle(type, event, proxy) } ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return extrasLog.error("couldn't listen for shortcuts") }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        extrasLog.info("listening for shortcuts")
    }

    /// Returns true to swallow the key press.
    private func handle(_ type: CGEventType, _ event: CGEvent, _ proxy: CGEventTapProxy) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        guard event.getIntegerValueField(.eventSourceUserData) != Self.mark else { return false }
        if type == .flagsChanged {
            if !event.flags.contains(.maskAlternate) { switcher.release() }
            return false
        }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyUp { return held.remove(code) != nil }
        if switcher.isActive, steerSwitcher(code, backward: event.flags.contains(.maskShift)) {
            held.insert(code)
            return true
        }
        let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        if isRepeat, held.contains(code) { return true }   // holding Delete shouldn't empty the folder

        let modifiers = Modifiers(event.flags)
        guard let key = key(code, modifiers, event),
              let action = keyAction(key, modifiers, enabled: enabled, hasCutFiles: key == .v && hasCutFiles()) else { return false }
        if action.isForFiles {
            guard Self.filesHaveFocus() else { return false }
        } else if modifiers.isSuperset(of: .windows), NSWorkspace.shared.isVoiceOverEnabled {
            return false   // Control-Option belongs to VoiceOver
        }
        held.insert(code)
        perform(action, proxy)
        return true
    }

    /// Keys while the switcher is open. Returns false for those it doesn't use.
    private func steerSwitcher(_ code: Int64, backward: Bool) -> Bool {
        switch Int(code) {
        case kVK_Tab: switcher.move(by: backward ? -1 : 1)
        case kVK_LeftArrow: switcher.move(by: -1)
        case kVK_RightArrow: switcher.move(by: 1)
        case kVK_UpArrow: switcher.moveRow(by: -1)
        case kVK_DownArrow: switcher.moveRow(by: 1)
        case kVK_Return, kVK_ANSI_KeypadEnter: switcher.release()
        case kVK_Escape: switcher.cancel()
        default: return false
        }
        return true
    }

    private func key(_ code: Int64, _ modifiers: Modifiers, _ event: CGEvent) -> Key? {
        switch Int(code) {
        case kVK_Return, kVK_ANSI_KeypadEnter: return .enter
        case kVK_F2: return .f2
        case kVK_Delete, kVK_ForwardDelete: return .delete
        case kVK_Escape: return .escape
        case kVK_Tab: return .tab
        case kVK_LeftArrow: return .left
        case kVK_RightArrow: return .right
        case kVK_UpArrow: return .up
        case kVK_DownArrow: return .down
        default: break
        }
        // Plain typing is left alone; ⌘⇧S has Shift too.
        guard modifiers.contains(.command) || modifiers.isSuperset(of: .windows) else { return nil }
        for (letter, key) in [("x", Key.x), ("v", .v), ("e", .e), ("d", .d), ("l", .l), ("s", .s), ("m", .m)]
        where KeyboardLayout.code(for: letter) == CGKeyCode(code) { return key }
        return nil
    }

    private func perform(_ action: KeyAction, _ proxy: CGEventTapProxy) {
        func press(_ code: Int, _ flags: CGEventFlags) {
            for event in Self.events(CGKeyCode(code), flags) { event.tapPostEvent(proxy) }
        }
        switch action {
        case .cutFiles:
            cut.cut(changeCount: NSPasteboard.general.changeCount)
            press(Int(KeyboardLayout.code(for: "c")), .maskCommand)
        case .moveFiles:
            press(Int(KeyboardLayout.code(for: "v")), [.maskCommand, .maskAlternate])
            cut.clear()
            cutFileCount = 0
        case .openFiles: press(Int(KeyboardLayout.code(for: "o")), .maskCommand)
        case .renameFile: press(kVK_Return, [])
        case .trashFiles: press(kVK_Delete, .maskCommand)
        // Off the event callback: macOS drops the listener if it takes long.
        case .snap(let direction): DispatchQueue.main.async { self.snapper.snap(direction) }
        case .openFinder: NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser)
        case .showDesktop:
            let app = URL(fileURLWithPath: "/System/Applications/Mission Control.app/Contents/MacOS/Mission Control")
            _ = try? Process.run(app, arguments: ["1"])
        case .lockScreen: lockScreen()
        case .takeScreenshot:   // the Mac's own "copy part of the screen"
            for event in Self.events(CGKeyCode(kVK_ANSI_4), [.maskCommand, .maskShift, .maskControl]) { event.post(tap: .cghidEventTap) }
        case .muteMicrophone: DispatchQueue.main.async { self.onMuteMicrophone() }
        case .switchWindows(let backward): switcher.press(backward: backward)
        case .openClipboard: Task { await SystemClipboard.open() }
        case .openActivityMonitor:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
        }
    }

    fileprivate static func events(_ code: CGKeyCode, _ flags: CGEventFlags) -> [CGEvent] {
        [true, false].compactMap { down in
            let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
            event?.flags = flags
            event?.setIntegerValueField(.eventSourceUserData, value: mark)
            return event
        }
    }

    private func lockScreen() {
        let login = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_NOW)
        guard let symbol = dlsym(login, "SACLockScreenImmediate") else { return extrasLog.error("couldn't lock the screen") }
        _ = unsafeBitCast(symbol, to: (@convention(c) () -> Int32).self)()
    }

    private func hasCutFiles() -> Bool {
        let board = NSPasteboard.general
        return cut.isReady(changeCount: board.changeCount, hasFiles: board.types?.contains(.fileURL) == true)
    }

    /// False while renaming, searching, in a dialog or menu, or in Spotlight on top of Finder.
    private static func filesHaveFocus() -> Bool {
        guard let finder = NSWorkspace.shared.frontmostApplication, finder.bundleIdentifier == "com.apple.finder" else { return false }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.25)
        guard let focus = system.element(kAXFocusedUIElementAttribute), focus.pid == finder.processIdentifier else { return false }
        let fileViews: Set = ["AXList", "AXOutline", "AXTable", "AXBrowser", "AXGrid", "AXScrollArea", "AXGroup", "AXImage", "AXRow", "AXCell"]
        guard let role = focus.string(kAXRoleAttribute), fileViews.contains(role) else {
            extrasLog.info("not a file view: \(focus.string(kAXRoleAttribute) ?? "none", privacy: .public)")
            return false
        }
        // The desktop has no window.
        guard let window = focus.element(kAXWindowAttribute) else { return true }
        return window.string(kAXSubroleAttribute).map { $0 == kAXStandardWindowSubrole } ?? true
    }
}

/// The clipboard history that's part of Spotlight since macOS 26.
@MainActor
private enum SystemClipboard {
    static func open() async {
        guard #available(macOS 26, *) else { return NSSound.beep() }
        let address = URL(string: "spotlight://apps")!
        // On macOS 27 it's part of the Siri app.
        let owner = NSWorkspace.shared.urlForApplication(toOpen: address).flatMap(Bundle.init(url:))?.bundleIdentifier
        let owners = Set(["com.apple.Spotlight", owner].compactMap { $0 })
        if !isOpen(owners) {
            // The address works whatever the keys for Spotlight are.
            if owner != nil { NSWorkspace.shared.open(address) } else { press(kVK_Space) }
            for _ in 0..<40 where !isOpen(owners) { try? await Task.sleep(for: .milliseconds(50)) }
            guard isOpen(owners) else { return extrasLog.error("Spotlight didn't open") }
            try? await Task.sleep(for: .milliseconds(150))   // until it listens to keys
        }
        press(kVK_ANSI_4)   // its own way to the clipboard
        extrasLog.info("opened the clipboard")
    }

    private static func press(_ code: Int) {
        for event in KeyListener.events(CGKeyCode(code), .maskCommand) { event.post(tap: .cghidEventTap) }
    }

    /// Whether one of these apps has a big floating window on screen.
    private static func isOpen(_ owners: Set<String>) -> Bool {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.contains { window in
            guard let layer = window[kCGWindowLayer as String] as? Int, layer > 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: Double], bounds["Width"] ?? 0 > 400,
                  let pid = window[kCGWindowOwnerPID as String] as? pid_t,
                  let id = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier else { return false }
            return owners.contains(id)
        }
    }
}

private extension Modifiers {
    init(_ flags: CGEventFlags) {
        self = []
        if flags.contains(.maskCommand) { insert(.command) }
        if flags.contains(.maskAlternate) { insert(.option) }
        if flags.contains(.maskControl) { insert(.control) }
        if flags.contains(.maskShift) { insert(.shift) }
    }
}

/// Finds keys by letter, so shortcuts work on layouts such as AZERTY.
@MainActor
enum KeyboardLayout {
    private static var source = ""
    private static var codes: [String: CGKeyCode] = [:]
    private static let usCodes: [String: Int] = ["x": kVK_ANSI_X, "c": kVK_ANSI_C, "v": kVK_ANSI_V, "o": kVK_ANSI_O, "e": kVK_ANSI_E,
                                                 "d": kVK_ANSI_D, "l": kVK_ANSI_L, "s": kVK_ANSI_S, "m": kVK_ANSI_M]

    static func code(for letter: String) -> CGKeyCode {
        let layout = TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue()
        let id = TISGetInputSourceProperty(layout, kTISPropertyInputSourceID)
            .map { Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String } ?? "?"
        if id != source { source = id; codes = read(layout) }
        return codes[letter] ?? CGKeyCode(usCodes[letter] ?? 0)
    }

    private static func read(_ layout: TISInputSource) -> [String: CGKeyCode] {
        guard let pointer = TISGetInputSourceProperty(layout, kTISPropertyUnicodeKeyLayoutData) else { return [:] }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var found: [String: CGKeyCode] = [:]
        data.withUnsafeBytes { bytes in
            let keys = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress!
            for code in UInt16(0)..<50 {
                var dead: UInt32 = 0, length = 0, characters = [UniChar](repeating: 0, count: 4)
                UCKeyTranslate(keys, code, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                               OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &length, &characters)
                let text = String(utf16CodeUnits: characters, count: length)
                if found[text] == nil { found[text] = code }
            }
        }
        return found
    }
}
