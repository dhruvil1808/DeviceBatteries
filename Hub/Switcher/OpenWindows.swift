import AppKit
import ApplicationServices
import ExtrasCore

/// A window to switch to.
struct OpenWindow: Identifiable, @unchecked Sendable {
    /// macOS's window number; negative for an app whose windows are on another Space.
    let id: Int
    let app: NSRunningApplication
    let title: String
    let isMinimized: Bool
    fileprivate let element: AXUIElement?

    var name: String { title.isEmpty ? app.localizedName ?? "" : title }

    /// Brings it to the front. Can wait for a slow app, so not for the main thread.
    func activate() {
        let owner = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(owner, 1)
        if app.isHidden { app.unhide() }
        if let element {
            AXUIElementSetMessagingTimeout(element, 1)
            if isMinimized { AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, kCFBooleanFalse) }
            AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        }
        // macOS doesn't always let an app in the background activate another one, but this it does.
        AXUIElementSetAttributeValue(owner, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        app.activate()
    }

    /// Every window on this Space, also minimized ones, most recently used first. Slow apps are left out after a moment.
    static func all() async -> [OpenWindow] {
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        return await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInteractive).async { done.resume(returning: find(apps)) }
        }
    }

    private static func find(_ apps: [NSRunningApplication]) -> [OpenWindow] {
        let lock = NSLock()
        var found: [Int: [OpenWindow]] = [:]
        DispatchQueue.concurrentPerform(iterations: apps.count) { index in
            let windows = windows(of: apps[index])
            lock.withLock { found[index] = windows }
        }
        var windows = apps.indices.flatMap { found[$0] ?? [] }
        // Apps with windows only on another Space or in full screen: macOS goes there when the app comes to the front.
        let elsewhere = Set(list([.optionAll]).filter { $0.width > 400 && $0.height > 300 }.map(\.pid))
        let covered = Set(windows.map(\.app.processIdentifier))
        for app in apps where elsewhere.contains(app.processIdentifier) && !covered.contains(app.processIdentifier) {
            windows.append(OpenWindow(id: -Int(app.processIdentifier), app: app, title: "", isMinimized: false, element: nil))
        }
        let order = switcherOrder(windows.map(\.id), frontToBack: list([.optionOnScreenOnly]).map(\.id))
        let byID = Dictionary(windows.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var used: Set<Int> = []
        return order.compactMap { used.insert($0).inserted ? byID[$0] : nil }
    }

    private static func windows(of app: NSRunningApplication) -> [OpenWindow] {
        let owner = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(owner, 0.2)
        guard let elements = owner.value(kAXWindowsAttribute) as? [AXUIElement] else { return [] }
        return elements.compactMap { element in
            AXUIElementSetMessagingTimeout(element, 0.2)
            guard let kind = element.string(kAXSubroleAttribute), kind == kAXStandardWindowSubrole || kind == kAXDialogSubrole,
                  let id = windowID(element) else { return nil }
            return OpenWindow(id: id, app: app, title: element.string(kAXTitleAttribute) ?? "",
                              isMinimized: element.value(kAXMinimizedAttribute) as? Bool ?? false, element: element)
        }
    }

    /// There's no public way from an accessibility window to macOS's window number.
    private static func windowID(_ element: AXUIElement) -> Int? {
        typealias GetWindow = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_AXUIElementGetWindow") else { return nil }
        var id = CGWindowID(0)
        return unsafeBitCast(symbol, to: GetWindow.self)(element, &id) == .success && id != 0 ? Int(id) : nil
    }

    private static func list(_ options: CGWindowListOption) -> [(id: Int, pid: pid_t, width: Double, height: Double)] {
        let windows = CGWindowListCopyWindowInfo(options.union(.excludeDesktopElements), kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.compactMap { window in
            guard window[kCGWindowLayer as String] as? Int == 0, let id = window[kCGWindowNumber as String] as? Int,
                  let pid = window[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = window[kCGWindowBounds as String] as? [String: Double] else { return nil }
            return (id, pid, bounds["Width"] ?? 0, bounds["Height"] ?? 0)
        }
    }
}
