import AppKit
import ApplicationServices
import ExtrasCore

extension AXUIElement {
    func value(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success ? value : nil
    }
    func string(_ name: String) -> String? { value(name) as? String }
    func element(_ name: String) -> AXUIElement? {
        value(name).flatMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil }
    }
    var pid: pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(self, &pid)
        return pid
    }

    /// In global coordinates with y growing downwards from the top of the main screen.
    var frame: CGRect? {
        get {
            guard let p = value(kAXPositionAttribute), let s = value(kAXSizeAttribute),
                  CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
            var origin = CGPoint.zero, size = CGSize.zero
            guard AXValueGetValue(p as! AXValue, .cgPoint, &origin), AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
            return CGRect(origin: origin, size: size)
        }
        set {
            guard var frame = newValue else { return }
            let origin = AXValueCreate(.cgPoint, &frame.origin)!, size = AXValueCreate(.cgSize, &frame.size)!
            // Size first so it fits where it goes, and again because macOS limits it to the screen it was on.
            AXUIElementSetAttributeValue(self, kAXSizeAttribute as CFString, size)
            AXUIElementSetAttributeValue(self, kAXPositionAttribute as CFString, origin)
            AXUIElementSetAttributeValue(self, kAXSizeAttribute as CFString, size)
        }
    }
}

@MainActor
final class WindowSnapper {
    /// Where windows were before they were snapped.
    private var original: [AXUIElement: CGRect] = [:]

    func snap(_ direction: Direction) {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.5)
        guard let window = element.element(kAXFocusedWindowAttribute), let frame = window.frame,
              let area = Self.area(for: frame), (window.value("AXFullScreen") as? Bool) != true else { return NSSound.beep() }
        let position = SnapPosition.current(frame, in: area)
        switch ExtrasCore.snap(from: position, direction) {
        case .move(let new):
            if position == nil { original[window] = frame }
            window.frame = new.frame(in: area)
        case .restore:
            window.frame = original.removeValue(forKey: window) ?? area.insetBy(dx: area.width * 0.15, dy: area.height * 0.12)
        case .minimize:
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
        }
    }

    /// The usable part of the screen that holds most of the window.
    private static func area(for frame: CGRect) -> CGRect? {
        guard let height = NSScreen.screens.first?.frame.height else { return nil }
        func flip(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height) }
        func overlap(_ s: NSScreen) -> CGFloat { let i = flip(s.frame).intersection(frame); return i.isNull ? 0 : i.width * i.height }
        return NSScreen.screens.max { overlap($0) < overlap($1) }.map { flip($0.visibleFrame) }
    }
}
