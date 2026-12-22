import AppKit
import IOKit.pwr_mgt
import SwiftUI

/// Blocks the keyboard, trackpad and mouse and blacks out every screen, to wipe them. Ends by itself, or when both ⌘ keys
/// are held for 3 seconds, which wiping doesn't do. The power button and Touch ID still work: macOS keeps those.
@MainActor
final class CleaningMode: ObservableObject {
    @Published private(set) var end: Date?
    /// How far holding both ⌘ keys has got, 0 to 1.
    @Published private(set) var holdProgress = 0.0
    static let holdTime: TimeInterval = 3

    private var tap: CFMachPort?
    private var windows: [NSWindow] = []
    private var timer: Timer?
    private var holding: Task<Void, Never>?
    private var assertion = IOPMAssertionID(0)

    var isOn: Bool { end != nil }
    /// The same permission as the shortcuts; without it nothing can be blocked.
    var isAllowed: Bool { AXIsProcessTrusted() }

    func start(for duration: TimeInterval) {
        guard !isOn, isAllowed, startTap() else { return }
        end = .now + duration
        timer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        // Nobody touches the Mac meanwhile, so it would dim and sleep.
        IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                    "Cleaning the keyboard and screen" as CFString, &assertion)
        windows = NSScreen.screens.map(cover)
        NSApp.activate()
        NSCursor.hide()
        extrasLog.info("cleaning mode on")
    }

    func stop() {
        guard isOn else { return }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        timer?.invalidate()
        timer = nil
        holding?.cancel()
        holdProgress = 0
        if assertion != 0 { IOPMAssertionRelease(assertion) }
        assertion = 0
        windows.forEach { $0.orderOut(nil) }
        windows = []
        NSCursor.unhide()
        end = nil
        extrasLog.info("cleaning mode off")
    }

    private func cover(_ screen: NSScreen) -> NSWindow {
        let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.backgroundColor = .black
        window.ignoresMouseEvents = true
        window.contentView = NSHostingView(rootView: CleaningScreen(cleaning: self))
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        return window
    }

    private func startTap() -> Bool {
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: CGEventMask.max,
                                callback: { _, type, event, info in
            let cleaning = Unmanaged<CleaningMode>.fromOpaque(info!).takeUnretainedValue()
            return MainActor.assumeIsolated { cleaning.handle(type, event) } ? Unmanaged.passUnretained(event) : nil
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else {
            extrasLog.error("couldn't block the keyboard for cleaning")
            return false
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        return true
    }

    /// Returns true only to let the event through: nothing is.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        if type == .flagsChanged {
            // Each ⌘ key has its own bit in the low, device-dependent part of the flags.
            let flags = event.flags.rawValue
            let bothCommands = flags & 0x08 != 0 && flags & 0x10 != 0
            bothCommands ? startHolding() : stopHolding()
        }
        return false
    }

    private func startHolding() {
        guard holding == nil else { return }
        holding = Task { [weak self] in
            let start = Date.now
            while !Task.isCancelled {
                let progress = Date.now.timeIntervalSince(start) / Self.holdTime
                self?.holdProgress = min(progress, 1)
                if progress >= 1 { self?.stop(); return }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private func stopHolding() {
        holding?.cancel()
        holding = nil
        withAnimation(.easeOut(duration: 0.2)) { holdProgress = 0 }
    }
}

/// What each screen shows while cleaning: black, with the time left and the way out.
private struct CleaningScreen: View {
    @ObservedObject var cleaning: CleaningMode

    var body: some View {
        ZStack {
            Color.black
            VStack(spacing: 18) {
                Image(systemName: "bubbles.and.sparkles.fill").font(.system(size: 34)).foregroundStyle(.white.opacity(0.35))
                Text("Cleaning").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                if let end = cleaning.end {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(timeLeft(end.timeIntervalSince(context.date)))
                            .font(.system(size: 54, weight: .light).monospacedDigit()).foregroundStyle(.white.opacity(0.5))
                    }
                }
                Text("Keyboard and trackpad are off. Hold both ⌘ keys for 3 seconds to stop.")
                    .font(.system(size: 14)).foregroundStyle(.white.opacity(0.4))
                ZStack {
                    Capsule().fill(.white.opacity(0.1))
                    GeometryReader { geometry in
                        Capsule().fill(.white.opacity(0.6)).frame(width: geometry.size.width * cleaning.holdProgress)
                    }
                }
                .frame(width: 220, height: 4)
                .opacity(cleaning.holdProgress > 0 ? 1 : 0)
            }
        }
        .ignoresSafeArea()
    }

    private func timeLeft(_ seconds: TimeInterval) -> String {
        let seconds = Int(max(seconds, 0).rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

/// The menu that starts cleaning, on any button.
struct CleaningChoices<Label: View>: View {
    let cleaning: CleaningMode
    @ViewBuilder let label: Label

    var body: some View {
        Menu {
            if cleaning.isAllowed {
                Section("Block the keyboard and trackpad, and black out the screens") {
                    Button("For 1 Minute") { cleaning.start(for: 60) }
                    Button("For 2 Minutes") { cleaning.start(for: 120) }
                    Button("For 5 Minutes") { cleaning.start(for: 300) }
                }
                Section("Hold both ⌘ keys for 3 seconds to stop early.") {}
            } else {
                Section("Cleaning needs the same permission as the shortcuts.") {
                    Button("Open Privacy Settings…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                    }
                }
            }
        } label: { label }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help("Clean the keyboard and screen")
        .accessibilityLabel("Cleaning mode")
    }
}

/// The button beside the others that starts cleaning.
struct CleaningMenu: View {
    let cleaning: CleaningMode
    @State private var isHovering = false
    @Environment(\.isWide) private var isWide

    var body: some View {
        CleaningChoices(cleaning: cleaning) {
            Image(systemName: "bubbles.and.sparkles").font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary.opacity(isWide ? 0.6 : 1))
                .frame(width: isWide ? 32 : 24, height: 22)
                .background(Capsule().fill(.primary.opacity(isHovering ? 0.1 : 0)))
                .contentShape(Capsule())
        }
        .fixedSize()
        .onHover { isHovering = $0 }
    }
}
