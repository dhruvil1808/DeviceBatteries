import CoreGraphics
import Foundation

/// Brightness that macOS controls itself: the Mac's own screen and Apple's monitors. There's no public way to change it.
enum AppleScreen {
    private static let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private static func function<T>(_ name: String, as type: T.Type) -> T? {
        library.flatMap { dlsym($0, name) }.map { unsafeBitCast($0, to: type) }
    }
    private static let canChange = function("DisplayServicesCanChangeBrightness", as: (@convention(c) (CGDirectDisplayID) -> Bool).self)
    private static let get = function("DisplayServicesGetBrightness", as: (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32).self)
    private static let set = function("DisplayServicesSetBrightness", as: (@convention(c) (CGDirectDisplayID, Float) -> Int32).self)

    /// From 0 to 1; nil when macOS doesn't control this screen.
    static func brightness(of display: CGDirectDisplayID) -> Double? {
        var level: Float = 0
        guard let canChange, let get, set != nil, canChange(display), get(display, &level) == 0 else { return nil }
        return min(max(Double(level), 0), 1)
    }

    @discardableResult
    static func setBrightness(_ level: Double, of display: CGDirectDisplayID) -> Bool { set?(display, Float(level)) == 0 }
}

/// The light under the keys of a MacBook.
@MainActor
final class KeyboardLight {
    private typealias Get = @convention(c) (NSObject, Selector, UInt64) -> Float
    private typealias Ask = @convention(c) (NSObject, Selector, UInt64) -> Bool
    private typealias Set = @convention(c) (NSObject, Selector, Float, UInt64) -> Bool

    private static let getter = NSSelectorFromString("brightnessForKeyboard:")
    private static let setter = NSSelectorFromString("setBrightness:forKeyboard:")
    private static let suppressed = NSSelectorFromString("isBacklightSuppressedOnKeyboard:")
    private static let builtIn = NSSelectorFromString("isKeyboardBuiltIn:")

    private let client: NSObject
    private let id: UInt64

    /// nil on Macs without one.
    init?() {
        let list = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW) != nil,
              let type = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let client = type.init()
        guard [list, Self.getter, Self.setter, Self.suppressed, Self.builtIn].allSatisfy(client.responds(to:)),
              let ids = client.perform(list)?.takeRetainedValue() as? [NSNumber] else { return nil }
        let isBuiltIn = unsafeBitCast(client.method(for: Self.builtIn), to: Ask.self)
        guard let id = ids.map(\.uint64Value).first(where: { isBuiltIn(client, Self.builtIn, $0) }) else { return nil }
        self.client = client
        self.id = id
    }

    /// From 0 to 1.
    var level: Double {
        min(max(Double(unsafeBitCast(client.method(for: Self.getter), to: Get.self)(client, Self.getter, id)), 0), 1)
    }

    /// macOS keeps the light off in a bright room, whatever the level.
    var isOffInBrightRoom: Bool { unsafeBitCast(client.method(for: Self.suppressed), to: Ask.self)(client, Self.suppressed, id) }

    @discardableResult
    func set(_ level: Double) -> Bool {
        unsafeBitCast(client.method(for: Self.setter), to: Set.self)(client, Self.setter, Float(level), id)
    }
}
