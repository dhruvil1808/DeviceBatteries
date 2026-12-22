import Combine
import Foundation
import os

/// For the sound and shortcut parts.
let extrasLog = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MacExtras", category: "extras")

/// The parts that aren't about batteries. Each is off until it's turned on in the settings, so nobody is asked for a
/// permission they don't need.
@MainActor
final class Extras: ObservableObject {
    let awake = KeepAwake()
    let timer = CountdownTimer()
    let cleaning = CleaningMode()
    /// Turned off, they're on neither Home nor beside the gear.
    @Published var isAwakeOn = UserDefaults.standard.object(forKey: "awakeOn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(isAwakeOn, forKey: "awakeOn"); if !isAwakeOn { awake.stop() } }
    }
    @Published var isTimerOn = UserDefaults.standard.object(forKey: "timerOn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(isTimerOn, forKey: "timerOn"); if !isTimerOn { timer.stop() } }
    }
    @Published var isCleaningOn = UserDefaults.standard.object(forKey: "cleaningOn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(isCleaningOn, forKey: "cleaningOn") }
    }
    let microphone = MicrophoneMute()
    @Published private(set) var sound: Sound?
    @Published private(set) var keys: KeyListener?
    @Published private(set) var displays: Displays?
    @Published private(set) var shelf: ShelfStore?
    /// The Displays page is only there while it has something to show.
    @Published private(set) var hasDisplays = false

    @Published var isSoundOn = UserDefaults.standard.bool(forKey: "soundOn") {
        didSet { UserDefaults.standard.set(isSoundOn, forKey: "soundOn"); update() }
    }
    @Published var areShortcutsOn = UserDefaults.standard.bool(forKey: "shortcutsOn") {
        didSet { UserDefaults.standard.set(areShortcutsOn, forKey: "shortcutsOn"); update() }
    }

    @Published var areDisplaysOn = UserDefaults.standard.bool(forKey: "displaysOn") {
        didSet { UserDefaults.standard.set(areDisplaysOn, forKey: "displaysOn"); update() }
    }

    /// Only in the notch, since nothing can be dropped on a menu bar icon.
    @Published var isShelfOn = UserDefaults.standard.bool(forKey: "shelfOn") {
        didSet { UserDefaults.standard.set(isShelfOn, forKey: "shelfOn"); update() }
    }

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "soundOn") != nil || defaults.object(forKey: "shortcutsOn") != nil {
            defaults.set(true, forKey: "welcomed")   // set up before there was a welcome page
        }
        update()
    }

    private func update() {
        if isSoundOn, sound == nil { sound = Sound() }
        if !isSoundOn, let old = sound { old.stop(); sound = nil }
        if areShortcutsOn, keys == nil { keys = KeyListener { [microphone] in microphone.toggle() } }
        if !areShortcutsOn, let old = keys { old.stop(); keys = nil }
        if areDisplaysOn, displays == nil {
            let new = Displays()
            displays = new
            new.$monitors.combineLatest(new.$keyboard) { !$0.isEmpty || $1 != nil }.removeDuplicates().assign(to: &$hasDisplays)
        }
        if !areDisplaysOn, let old = displays { old.stop(); displays = nil }
        if isShelfOn != (shelf != nil) { shelf = isShelfOn ? ShelfStore() : nil }
        if sound == nil, keys == nil { microphone.set(false) }   // nothing left to turn it on again with
    }
}

@MainActor
final class Sound {
    let microphones = SoundDevices(.input)
    let speakers = SoundDevices(.output)
    let volumes: AppVolumes
    let nowPlaying = NowPlaying()

    init() {
        volumes = AppVolumes(speakers: speakers)
        speakers.onChange = { [weak volumes] in volumes?.refreshSoon() }
    }

    func stop() {
        volumes.stop()
        nowPlaying.stop()
        microphones.stop()
        speakers.stop()
    }
}
