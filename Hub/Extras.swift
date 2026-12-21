import Foundation
import os

/// For the sound and shortcut parts.
let extrasLog = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MacExtras", category: "extras")

/// The parts that aren't about batteries. Each is off until it's turned on in the settings, so nobody is asked for a
/// permission they don't need.
@MainActor
final class Extras: ObservableObject {
    @Published private(set) var sound: Sound?
    @Published private(set) var keys: KeyListener?

    @Published var isSoundOn = UserDefaults.standard.bool(forKey: "soundOn") {
        didSet { UserDefaults.standard.set(isSoundOn, forKey: "soundOn"); update() }
    }
    @Published var areShortcutsOn = UserDefaults.standard.bool(forKey: "shortcutsOn") {
        didSet { UserDefaults.standard.set(areShortcutsOn, forKey: "shortcutsOn"); update() }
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
        if areShortcutsOn, keys == nil { keys = KeyListener() }
        if !areShortcutsOn, let old = keys { old.stop(); keys = nil }
    }
}

@MainActor
final class Sound {
    let microphones = SoundDevices(.input)
    let speakers = SoundDevices(.output)
    let volumes: AppVolumes

    init() {
        volumes = AppVolumes(speakers: speakers)
        speakers.onChange = { [weak volumes] in volumes?.refreshSoon() }
    }

    func stop() {
        volumes.stop()
        microphones.stop()
        speakers.stop()
    }
}
