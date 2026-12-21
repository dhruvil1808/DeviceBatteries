import AppKit
import SwiftUI

/// Keeps the island around the notch and opens the panel out of it.
@MainActor
final class IslandController {
    let model = IslandModel()
    private var isOpen = false
    private let window: IslandWindow
    private var monitor: Any?
    private var backdrops: [Backdrop] = []
    private var observers: [NSObjectProtocol] = []
    private var shrinking: Task<Void, Never>?
    /// Where dropped files go; nil while the shelf is off.
    var shelf: () -> ShelfStore? = { nil }
    /// While files are dragged, the window is no bigger than the panel, so they can be dropped on what's below it.
    private var isDragging = false
    /// Opened by files dragged onto the notch, and what to go back to.
    private var pageBeforeDrop: Int?
    private var closing: Task<Void, Never>?

    init(panel: (IslandModel) -> some View) {
        window = IslandWindow()
        let view = IslandHostingView(rootView: IslandView(model: model, panel: AnyView(panel(model))))
        window.contentView = view
        view.registerForDraggedTypes([.fileURL])
        view.onDrag = { [weak self] in self?.dragged(to: $0) ?? false }
        view.onDragEnd = { [weak self] in self?.dragEnded(with: $0) }
        model.toggle = { [weak self] in
            guard let self else { return }
            isOpen ? close() : open()
        }
        window.onEscape = { [weak self] in self?.close() }
        observe(NSApplication.didChangeScreenParametersNotification, nil) { $0.close(); $0.place() }
        // Something else took over, such as another app or this app's menu bar panel.
        observe(NSWindow.didResignKeyNotification, window) { $0.close() }
        place()
        window.orderFrontRegardless()
    }

    private func observe(_ name: Notification.Name, _ object: AnyObject?, _ action: @escaping @MainActor (IslandController) -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { action(self) } }
        })
    }

    func open() { open(forDrop: false) }

    private func open(forDrop: Bool) {
        guard !isOpen else { return }
        isOpen = true
        shrinking?.cancel()
        if !forDrop { pageBeforeDrop = nil }
        shelf()?.onDragOut = { [weak self] in
            guard let self, isOpen else { return }
            isDragging = $0
            place()
        }
        window.canTakeKeys = !forDrop   // the app the files come from stays in front
        place()
        if forDrop { window.orderFrontRegardless() } else { window.makeKeyAndOrderFront(nil) }
        // Settle in the bigger window first, or the island would drift there from its old place as part of the animation.
        window.contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.async { self.model.isOpen = self.isOpen }
        backdrops = NSScreen.screens.map { screen in Backdrop(screen) { [weak self] in self?.close() } }
        // Only sees clicks in other apps.
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    func close() {
        guard isOpen else { return }
        isOpen = false
        model.isOpen = false
        closing?.cancel()
        isDragging = false
        shelf()?.isTargeted = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        backdrops.forEach { $0.orderOut(nil) }
        backdrops = []
        window.canTakeKeys = false
        shrinking = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))   // the closing animation
            guard !Task.isCancelled, let self else { return }
            // Going away for a moment hands the keyboard back to the app in front.
            if window.isKeyWindow { window.orderOut(nil) }
            place()
            window.orderFrontRegardless()
            if let page = pageBeforeDrop { UserDefaults.standard.set(page, forKey: "lastPage") }
            pageBeforeDrop = nil
        }
    }

    /// Files are held over the window, at this point from its top centre. Returns whether they can be dropped.
    private func dragged(to point: CGPoint) -> Bool {
        guard let shelf = shelf() else { return false }
        if !isOpen {
            // Only at the notch itself: the window is still bigger while the panel closes.
            guard abs(point.x) < model.closedSize.width / 2 + 24, point.y < model.clickHeight + 14 else { return false }
            pageBeforeDrop = pageBeforeDrop ?? UserDefaults.standard.integer(forKey: "lastPage")
            isDragging = true
            open(forDrop: true)
        }
        closing?.cancel()
        if !isDragging { isDragging = true; place() }
        if UserDefaults.standard.integer(forKey: "lastPage") != PanelPage.shelf.rawValue {
            UserDefaults.standard.set(PanelPage.shelf.rawValue, forKey: "lastPage")
        }
        if !shelf.isTargeted { shelf.isTargeted = true }
        return true
    }

    /// Dropped here, or nil when they were taken away again.
    private func dragEnded(with files: [URL]?) {
        guard let shelf = shelf(), isOpen else { return }
        shelf.isTargeted = false
        isDragging = false
        if let files { shelf.add(files) }
        guard pageBeforeDrop != nil else { return place() }   // opened by hand, so it stays
        closing = Task { [weak self] in
            // Long enough to see the files arrive, or to come back after slipping off the edge.
            try? await Task.sleep(for: .seconds(files == nil ? 0.3 : 1.2))
            if !Task.isCancelled { self?.close() }
        }
    }

    /// For when the app moves to the menu bar.
    func remove() {
        close()
        shrinking?.cancel()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            window.orderOut(nil)
        }
    }

    /// The screen with the notch, or else the one with the menu bar.
    private func place() {
        guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.screens.first else { return }
        let bar = max(screen.frame.maxY - screen.visibleFrame.maxY, 24)
        var center = screen.frame.midX
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea, screen.safeAreaInsets.top > 0 {
            model.closedSize = CGSize(width: right.minX - left.maxX, height: screen.safeAreaInsets.top)
            center = (left.maxX + right.minX) / 2
        } else {
            model.closedSize = CGSize(width: 120, height: bar - 6)
        }
        model.clickHeight = max(bar, model.closedSize.height)
        // Just big enough while closed, so it's never in the way.
        let size = isOpen ? CGSize(width: IslandView.openWidth + (isDragging ? 20 : 80), height: isDragging ? 200 : screen.visibleFrame.height + bar)
            : CGSize(width: model.closedSize.width + 2 * IslandView.earWidth + 40, height: model.clickHeight + 14)
        window.setFrame(CGRect(x: center - size.width / 2, y: screen.frame.maxY - size.height, width: size.width, height: size.height),
                        display: true)
    }
}

private final class IslandWindow: NSPanel {
    var canTakeKeys = false
    var onEscape: () -> Void = {}

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .mainMenu + 3
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        appearance = NSAppearance(named: .darkAqua)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { canTakeKeys }
    override func cancelOperation(_ sender: Any?) { onEscape() }
    /// macOS would otherwise push it below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Covers the desktop, below every app's windows, while the island is open. Clicking the desktop makes macOS slide all
/// windows away, and doing that while the island closes looks like it closes twice. This way the click only closes it.
private final class Backdrop: NSPanel {
    private let onClick: () -> Void

    init(_ screen: NSScreen, onClick: @escaping () -> Void) {
        self.onClick = onClick
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .normal - 1
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .black.withAlphaComponent(0.01)   // fully clear would let clicks through
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        setFrame(screen.frame, display: true)
        orderFrontRegardless()
    }

    override var canBecomeKey: Bool { false }
    override func mouseDown(with event: NSEvent) { onClick() }
    override func rightMouseDown(with event: NSEvent) { onClick() }
}

private final class IslandHostingView: NSHostingView<IslandView> {
    var onDrag: (CGPoint) -> Bool = { _ in false }
    var onDragEnd: ([URL]?) -> Void = { _ in }

    private func update(_ info: NSDraggingInfo) -> NSDragOperation {
        // Not the shelf's own files.
        guard info.draggingSource == nil else { return [] }
        let point = CGPoint(x: info.draggingLocation.x - bounds.midX, y: bounds.height - info.draggingLocation.y)
        guard onDrag(point) else { return [] }
        // The files stay where they are, but not every app offers a link.
        return [.link, .copy, .generic].first { info.draggingSourceOperationMask.contains($0) } ?? []
    }

    override func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation { update(info) }
    override func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation { update(info) }
    override func draggingExited(_ info: NSDraggingInfo?) { if info?.draggingSource == nil { onDragEnd(nil) } }
    override func prepareForDragOperation(_ info: NSDraggingInfo) -> Bool { true }
    override func performDragOperation(_ info: NSDraggingInfo) -> Bool {
        let files = info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        onDragEnd(files.isEmpty ? nil : files)
        return !files.isEmpty
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    required init(rootView: IslandView) {
        super.init(rootView: rootView)
        sizingOptions = []   // the window decides
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}
