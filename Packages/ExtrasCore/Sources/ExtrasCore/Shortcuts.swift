import Foundation

/// The Windows habits that can be switched on and off.
public enum Shortcut: String, CaseIterable, Sendable {
    case cut, open, trash, snap, finder, desktop, lock, screenshot, activity, microphone, clipboard, windows
}

public enum Key: Equatable, Sendable {
    case x, v, e, d, l, s, m, tab, enter, f2, delete, escape, left, right, up, down
}

public struct Modifiers: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let command = Modifiers(rawValue: 1)
    public static let option = Modifiers(rawValue: 2)
    public static let control = Modifiers(rawValue: 4)
    public static let shift = Modifiers(rawValue: 8)
    /// Stands in for the Windows key where ⌘ can't: ⌘V pastes and ⌘M minimizes.
    public static let windows: Modifiers = [.control, .option]
}

public enum KeyAction: Equatable, Sendable {
    // Only when files, not text, have the keyboard focus in Finder.
    case cutFiles, moveFiles, openFiles, renameFile, trashFiles
    // Anywhere.
    case snap(Direction), openFinder, showDesktop, lockScreen, takeScreenshot, openActivityMonitor, muteMicrophone, openClipboard, switchWindows(backward: Bool)

    public var isForFiles: Bool {
        switch self {
        case .cutFiles, .moveFiles, .openFiles, .renameFile, .trashFiles: true
        default: false
        }
    }
}

/// What a key press means, or nil to leave it alone.
/// - hasCutFiles: files were cut and nothing else has been copied since.
public func keyAction(_ key: Key, _ modifiers: Modifiers, enabled: Set<Shortcut>, hasCutFiles: Bool) -> KeyAction? {
    let match: (Shortcut, KeyAction)? = switch (key, modifiers) {
    case (.x, .command): (.cut, .cutFiles)
    case (.v, .command): hasCutFiles ? (.cut, .moveFiles) : nil
    case (.enter, []): (.open, .openFiles)
    case (.f2, []): (.open, .renameFile)
    case (.delete, []): (.trash, .trashFiles)
    // ⌘ takes these over from macOS: the start or end of a line, Find, Duplicate, the address bar.
    case (.left, .command): (.snap, .snap(.left))
    case (.right, .command): (.snap, .snap(.right))
    case (.up, .command): (.snap, .snap(.up))
    case (.down, .command): (.snap, .snap(.down))
    case (.e, .command): (.finder, .openFinder)
    case (.d, .command): (.desktop, .showDesktop)
    case (.l, .command): (.lock, .lockScreen)
    case (.tab, .option): (.windows, .switchWindows(backward: false))
    case (.tab, [.option, .shift]): (.windows, .switchWindows(backward: true))
    case (.v, .windows): (.clipboard, .openClipboard)
    case (.m, .windows): (.microphone, .muteMicrophone)
    case (.s, [.command, .shift]): (.screenshot, .takeScreenshot)
    case (.escape, .command): (.activity, .openActivityMonitor)
    default: nil
    }
    guard let (shortcut, action) = match, enabled.contains(shortcut) else { return nil }
    return action
}

/// Remembers a cut until something else is copied. The clipboard's change count says when that happens.
public struct CutState: Equatable, Sendable {
    private var countBeforeCut: Int?
    private var cutCount: Int?

    public init() {}

    public mutating func cut(changeCount: Int) {
        countBeforeCut = changeCount
        cutCount = nil
    }

    /// Whether the clipboard still holds the cut files. Call with the clipboard's current state.
    public mutating func isReady(changeCount: Int, hasFiles: Bool) -> Bool {
        if let before = countBeforeCut {
            // Finder hasn't put the files on the clipboard yet, or nothing was selected.
            guard changeCount != before else { return false }
            countBeforeCut = nil
            cutCount = hasFiles ? changeCount : nil
        }
        return cutCount == changeCount
    }

    public mutating func clear() { self = CutState() }
}
