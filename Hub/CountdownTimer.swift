import AppKit
import ExtrasCore
import SwiftUI

/// A countdown, shown beside the closed notch. When it's over it rings until it's stopped, or for a minute.
@MainActor
final class CountdownTimer: ObservableObject {
    enum State: Equatable {
        case off
        case running(end: Date)
        case done
    }

    @Published private(set) var state = State.off
    private var timer: Timer?
    private var ringing: Task<Void, Never>?

    func start(for duration: TimeInterval) {
        stop()
        schedule(end: .now + duration)
    }

    func add(_ duration: TimeInterval) {
        guard case .running(let end) = state else { return start(for: duration) }
        schedule(end: end + duration)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        ringing?.cancel()
        ringing = nil
        state = .off
    }

    private func schedule(end: Date) {
        timer?.invalidate()
        state = .running(end: end)
        // A timer also fires after sleep, if its time went by meanwhile.
        timer = Timer.scheduledTimer(withTimeInterval: max(end.timeIntervalSinceNow, 0), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.finish() }
        }
        timer?.tolerance = 0.1
    }

    private func finish() {
        timer = nil
        state = .done
        ringing = Task { [weak self] in
            for _ in 0..<4 {
                NSSound(named: "Glass")?.play()
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
            }
            try? await Task.sleep(for: .seconds(52))
            if !Task.isCancelled, self?.state == .done { self?.state = .off }
        }
    }
}

private let timerMinutes = [1, 3, 5, 10, 15, 25, 30, 45, 60]

/// The menu for `CountdownTimer`, on any button.
struct TimerChoices<Label: View>: View {
    @ObservedObject var timer: CountdownTimer
    @ViewBuilder let label: Label

    private var status: String {
        switch timer.state {
        case .off: "Timer"
        case .running(let end): "Ends at \(end.formatted(date: .omitted, time: .shortened))"
        case .done: "Time's up"
        }
    }

    var body: some View {
        Menu {
            Section(status) {
                if timer.state != .off { Button("Stop") { timer.stop() } }
                if case .running = timer.state {
                    Button("Add 1 Minute") { timer.add(60) }
                    Button("Add 5 Minutes") { timer.add(5 * 60) }
                }
            }
            Section(timer.state == .off ? "Start" : "Start Again") {
                ForEach(timerMinutes, id: \.self) { minutes in
                    Button(minutes == 60 ? "1 Hour" : "\(minutes) Minute\(minutes == 1 ? "" : "s")") { timer.start(for: Double(minutes) * 60) }
                }
            }
        } label: { label }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help(status)
        .accessibilityLabel("Timer")
        .accessibilityValue(timer.state == .off ? "Off" : status)
    }
}

/// The timer beside the other buttons; orange while it runs.
struct TimerMenu: View {
    @ObservedObject var timer: CountdownTimer
    @State private var isHovering = false
    @Environment(\.isWide) private var isWide

    var body: some View {
        let isOn = timer.state != .off
        TimerChoices(timer: timer) {
            HStack(spacing: 3) {
                // The symbol keeps its own colours unless they're all given.
                Image(systemName: "timer").font(.system(size: 12, weight: .medium)).symbolRenderingMode(.palette)
                if case .running(let end) = timer.state {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(timerText(end.timeIntervalSince(context.date))).font(.system(size: 11, weight: .semibold).monospacedDigit())
                    }
                }
            }
            .foregroundStyle(isOn ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary.opacity(isWide ? 0.6 : 1)))
            .padding(.horizontal, isOn ? 8 : 0)
            .frame(minWidth: isWide ? 32 : 24, minHeight: 22)
            .background(Capsule().fill(.primary.opacity(isHovering ? 0.1 : 0)))
            .contentShape(Capsule())
        }
        .fixedSize()
        .onHover { isHovering = $0 }
    }
}
