import AppKit
import ExtrasCore
import ScreenCaptureKit
import SwiftUI

/// Option-Tab: goes through all windows while Option is held, and to the chosen one when it's let go.
@MainActor
final class WindowSwitcher: ObservableObject {
    @Published private(set) var windows: [OpenWindow] = []
    @Published private(set) var selection = SwitcherSelection(count: 0, backward: false)
    /// Pictures by window number. Only in memory, and only of windows that are still open.
    @Published private(set) var previews: [Int: CGImage] = [:]
    private(set) var columns = 1
    /// Set right away, so that the next keys go to the switcher.
    private(set) var isActive = false

    private var isLoaded = false
    private var isReleased = false
    /// Presses while the windows are still being listed.
    private var earlySteps = 0
    private var panel: SwitcherPanel?
    private var work: Task<Void, Never>?

    func press(backward: Bool) {
        guard !isActive else { return move(by: backward ? -1 : 1) }
        isActive = true
        isLoaded = false
        isReleased = false
        earlySteps = 0
        work = Task { [weak self] in
            let start = Date()
            let windows = await OpenWindow.all()
            guard let self, !Task.isCancelled else { return }
            extrasLog.info("switcher: \(windows.count) windows in \(Int(Date().timeIntervalSince(start) * 1000)) ms")
            self.windows = windows
            selection = SwitcherSelection(count: windows.count, backward: backward)
            selection.move(by: earlySteps)
            isLoaded = true
            if isReleased { return finish() }
            // A quick press only goes back and forth, without anything flashing up.
            try? await Task.sleep(for: .seconds(max(0.12 - Date().timeIntervalSince(start), 0)))
            guard !Task.isCancelled else { return }
            show()
            await loadPreviews()
            while !Task.isCancelled {
                // In case macOS didn't tell us that the key was let go.
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled, !CGEventSource.flagsState(.combinedSessionState).contains(.maskAlternate) { return finish() }
            }
        }
    }

    func move(by steps: Int) {
        if isLoaded { selection.move(by: steps) } else { earlySteps += steps }
    }

    func moveRow(by rows: Int) { if isLoaded { selection.moveRow(by: rows, columns: columns) } }

    /// Option was let go.
    func release() {
        guard isActive else { return }
        if isLoaded { finish() } else { isReleased = true }
    }

    func choose(_ index: Int) {
        selection.select(index)
        finish()
    }

    func cancel() {
        work?.cancel()
        work = nil
        isActive = false
        panel?.orderOut(nil)
        panel = nil
    }

    private func finish() {
        let chosen = windows.indices.contains(selection.index) ? windows[selection.index] : nil
        cancel()
        guard let chosen else { return }
        DispatchQueue.global(qos: .userInteractive).async { chosen.activate() }
    }

    private func show() {
        guard !windows.isEmpty else { return }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else { return }
        columns = switcherColumns(count: windows.count, tile: SwitcherView.tile.width, width: screen.visibleFrame.width * 0.9 - 32)
        panel = SwitcherPanel(SwitcherView(switcher: self, columns: columns, maxHeight: screen.visibleFrame.height * 0.85), on: screen)
    }

    static var showsPreviews: Bool { UserDefaults.standard.bool(forKey: "switcherPreviews") }

    private func loadPreviews() async {
        let ids = Set(windows.map(\.id))
        previews = previews.filter { ids.contains($0.key) }
        guard Self.showsPreviews, CGPreflightScreenCaptureAccess(),
              let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true) else { return }
        await withTaskGroup(of: (Int, CGImage?).self) { group in
            for window in content.windows where ids.contains(Int(window.windowID)) && window.frame.width > 0 && window.frame.height > 0 {
                group.addTask {
                    let scale = min(SwitcherView.picture.width / window.frame.width, SwitcherView.picture.height / window.frame.height) * 2
                    let settings = SCStreamConfiguration()
                    settings.width = max(Int(window.frame.width * scale), 1)
                    settings.height = max(Int(window.frame.height * scale), 1)
                    settings.showsCursor = false
                    settings.ignoreShadowsSingleWindow = true
                    let image = try? await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: window),
                                                                            configuration: settings)
                    return (Int(window.windowID), image)
                }
            }
            for await (id, image) in group where !Task.isCancelled { if let image { previews[id] = image } }
        }
    }
}

/// In the middle of the screen, above everything. Never takes the keyboard from the app in front.
private final class SwitcherPanel: NSPanel {
    init(_ view: SwitcherView, on screen: NSScreen) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        appearance = NSAppearance(named: .darkAqua)
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        let host = ClickableHostingView(rootView: view)
        contentView = host
        let size = host.fittingSize
        setFrame(NSRect(x: screen.visibleFrame.midX - size.width / 2, y: screen.visibleFrame.midY - size.height / 2,
                        width: size.width, height: size.height), display: true)
        orderFrontRegardless()
    }
    override var canBecomeKey: Bool { false }
}

private final class ClickableHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
