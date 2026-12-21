import CoreAudio
import Foundation

/// Small wrappers around Core Audio's property calls.
extension AudioObjectID {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    private func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    func ids(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [AudioObjectID] {
        var address = address(selector, scope), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(self, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var list = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &list) == noErr else { return [] }
        return Array(list.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    func number(_ selector: AudioObjectPropertySelector) -> UInt32? {
        var address = address(selector, kAudioObjectPropertyScopeGlobal), value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    func string(_ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector, kAudioObjectPropertyScopeGlobal), value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    @discardableResult
    func set(_ selector: AudioObjectPropertySelector, to value: AudioObjectID) -> Bool {
        var address = address(selector, kAudioObjectPropertyScopeGlobal), value = value
        return AudioObjectSetPropertyData(self, &address, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), &value) == noErr
    }
}

/// Calls back on the main queue when a Core Audio property changes, until it's stopped.
@MainActor
final class ChangeListener {
    /// Core Audio only gets a number, so a late callback can't reach something that's gone.
    private static var handlers: [Int: @MainActor () -> Void] = [:]
    private static var lastID = 0
    // A function, not a block: Swift wraps a block anew each time, so Core Audio couldn't find it to remove it.
    private static let callback: AudioObjectPropertyListenerProc = { _, _, _, info in
        let id = Int(bitPattern: info)
        DispatchQueue.main.async { MainActor.assumeIsolated { ChangeListener.handlers[id]?() } }
        return noErr
    }

    private let object: AudioObjectID
    private var address: AudioObjectPropertyAddress
    private let id: Int

    init(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
         _ handler: @escaping @MainActor () -> Void) {
        Self.lastID += 1
        id = Self.lastID
        self.object = object
        address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope,
                                             mElement: kAudioObjectPropertyElementMain)
        Self.handlers[id] = handler
        AudioObjectAddPropertyListener(object, &address, Self.callback, UnsafeMutableRawPointer(bitPattern: id))
    }

    func stop() {
        Self.handlers[id] = nil
        AudioObjectRemovePropertyListener(object, &address, Self.callback, UnsafeMutableRawPointer(bitPattern: id))
    }
}
