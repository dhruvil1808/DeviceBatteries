import AppKit
import IOKit.pwr_mgt
import SwiftUI

/// Keeps the Mac and its screen from going to sleep by themselves. Closing the lid still puts a MacBook to sleep.
@MainActor
final class KeepAwake: ObservableObject {
    enum State: Equatable {
        case off, on
        case until(Date)
    }

    @Published private(set) var state = State.off
    private var assertion = IOPMAssertionID(0)
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?

    init() {
        // Timers stand still during sleep.
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopIfOver() }
        }
    }

    /// nil keeps it awake until it's turned off.
    func start(for duration: TimeInterval?) {
        stop()
        guard IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                          "Keep Awake is on" as CFString, &assertion) == kIOReturnSuccess else {
            assertion = 0
            return extrasLog.error("couldn't keep the Mac awake")
        }
        guard let duration else { state = .on; return }
        state = .until(.now + duration)
        timer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if assertion != 0 { IOPMAssertionRelease(assertion) }
        assertion = 0
        state = .off
    }

    private func stopIfOver() {
        guard case .until(let end) = state else { return }
        if end <= .now { return stop() }
        timer?.fireDate = end
    }
}

/// The menu for `KeepAwake`, on any button.
struct KeepAwakeChoices<Label: View>: View {
    @ObservedObject var awake: KeepAwake
    @ViewBuilder let label: Label

    private var status: String {
        switch awake.state {
        case .off: "Keep Awake"
        case .on: "Awake until you turn it off"
        case .until(let end): "Awake until \(end.formatted(date: .omitted, time: .shortened))"
        }
    }

    var body: some View {
        Menu {
            Section(status) {
                if awake.state != .off { Button("Turn Off") { awake.stop() } }
                Button("For 1 Hour") { awake.start(for: 3600) }
                Button("Until Turned Off") { awake.start(for: nil) }
            }
        } label: { label }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help(status)
        .accessibilityLabel("Keep Awake")
        .accessibilityValue(awake.state == .off ? "Off" : status)
    }
}

/// The cup beside the other buttons; filled and orange while the Mac is kept awake.
struct KeepAwakeMenu: View {
    @ObservedObject var awake: KeepAwake
    @State private var isHovering = false
    @Environment(\.isWide) private var isWide

    var body: some View {
        let isOn = awake.state != .off
        KeepAwakeChoices(awake: awake) {
            Image(systemName: isOn ? "cup.and.saucer.fill" : "cup.and.saucer").font(.system(size: 12, weight: .medium))
                .foregroundStyle(isOn ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary.opacity(isWide ? 0.6 : 1)))
                .frame(width: isWide ? 32 : 24, height: 22)
                .background(Capsule().fill(.primary.opacity(isHovering ? 0.1 : 0)))
                .contentShape(Capsule())
        }
        .fixedSize()
        .onHover { isHovering = $0 }
    }
}
