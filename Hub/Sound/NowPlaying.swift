import AppKit
import SwiftUI

/// The players that tell other apps what they play. macOS keeps what's playing elsewhere, such as in a browser, to itself.
enum MusicPlayer: String, CaseIterable, Sendable {
    case spotify = "com.spotify.client"
    case music = "com.apple.Music"

    var name: String { self == .spotify ? "Spotify" : "Music" }
    fileprivate var announcement: Notification.Name {
        .init(self == .spotify ? "com.spotify.client.PlaybackStateChanged" : "com.apple.Music.playerInfo")
    }
    var isRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: rawValue).isEmpty }
    /// Spotify's green and Music's red.
    var color: Color { self == .spotify ? Color(red: 0.12, green: 0.84, blue: 0.38) : Color(red: 0.98, green: 0.24, blue: 0.35) }
    var icon: NSImage {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: rawValue).map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage()
    }
}

/// The song in Spotify or Apple Music, and buttons for it.
@MainActor
final class NowPlaying: ObservableObject {
    struct Track: Equatable {
        let player: MusicPlayer
        /// Empty until the player has said what it plays.
        var title = ""
        var artist = ""
        var isPlaying = false
        var album = ""
    }

    /// Where the song is, as of a moment; it moves on from there while playing.
    struct Progress: Equatable {
        var position: Double
        var duration: Double
        var at = Date.now

        func position(at now: Date, isPlaying: Bool) -> Double {
            min(max(position + (isPlaying ? now.timeIntervalSince(at) : 0), 0), duration)
        }
    }

    enum Command { case playOrPause, next, previous }

    @Published private(set) var track: Track?
    /// The person didn't allow this app to control the player.
    @Published private(set) var isBlocked = false
    /// Read only while the player is shown, since it means asking the player.
    @Published private(set) var progress: Progress?
    @Published private(set) var artwork: NSImage?
    private var artworkFor: String?
    /// The player is on screen, so the details are kept up to date.
    var showsDetails = false {
        didSet { if showsDetails, !oldValue { loadDetails() } }
    }
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private nonisolated static let queue = DispatchQueue(label: "players", qos: .userInitiated)

    init() {
        if Demo.isOn {
            track = Demo.track
            progress = Progress(position: 74, duration: 215)
            artwork = Demo.artwork()
            return
        }
        for player in MusicPlayer.allCases {
            let center = DistributedNotificationCenter.default()
            observers.append((center, center.addObserver(forName: player.announcement, object: nil, queue: .main) { [weak self] note in
                let info = note.userInfo ?? [:]
                let track = Track(player: player, title: info["Name"] as? String ?? "", artist: info["Artist"] as? String ?? "",
                                  isPlaying: info["Player State"] as? String == "Playing", album: info["Album"] as? String ?? "")
                // Spotify says where it is; Music only how long the song is.
                let duration = ((info["Duration"] ?? info["Total Time"]) as? Double).map { $0 / 1000 }
                let position = info["Playback Position"] as? Double
                MainActor.assumeIsolated {
                    self?.changed(track)
                    if let duration, let position, self?.track == track { self?.progress = Progress(position: position, duration: duration) }
                    if self?.showsDetails == true { self?.loadDetails() }
                }
            }))
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append((workspace, workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard let id = app?.bundleIdentifier, let player = MusicPlayer(rawValue: id) else { return }
                MainActor.assumeIsolated { self?.openedOrQuit(player, isOpen: name == NSWorkspace.didLaunchApplicationNotification) }
            }))
        }
        findPlayer()
    }

    func stop() {
        for (center, observer) in observers { center.removeObserver(observer) }
        observers = []
        track = nil
        progress = nil
        artwork = nil
    }

    /// Where the song is, its length, album and art.
    func loadDetails() {
        guard !Demo.isOn, let track, !track.title.isEmpty, track.player.isRunning else { return }
        let key = "\(track.player.rawValue)\n\(track.title)\n\(track.artist)"
        if artworkFor != key { artwork = nil }
        let needsArtwork = artworkFor != key
        Self.queue.async { [weak self] in
            guard PlayerEvents.permission(for: track.player, ask: false) == noErr else { return }
            let details = PlayerEvents.details(of: track.player, artwork: needsArtwork)
            var image = details.artwork.flatMap(NSImage.init(data:))
            if image == nil, let url = details.artworkURL, let data = Self.download(url) { image = NSImage(data: data) }
            DispatchQueue.main.async {
                guard let self, self.track?.title == track.title else { return }
                if let position = details.position, let duration = details.duration, duration > 0 {
                    self.progress = Progress(position: position, duration: duration)
                }
                if let album = details.album, self.track?.album != album { self.track?.album = album }
                if needsArtwork { self.artwork = image; self.artworkFor = key }
            }
        }
    }

    /// Only from the web, with a time limit: the address comes from another app.
    nonisolated private static func download(_ url: URL) -> Data? {
        guard url.scheme == "https" else { return nil }
        let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 5)
        let done = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var result: Data?
        URLSession.shared.dataTask(with: request) { data, response, _ in
            if let data, data.count < 5_000_000, (response as? HTTPURLResponse)?.statusCode == 200 { result = data }
            done.signal()
        }.resume()
        done.wait()
        return result
    }

    func seek(to position: Double) {
        guard var progress else { return }
        progress.position = position
        progress.at = .now
        self.progress = progress
        guard !Demo.isOn, let player = track?.player, player.isRunning else { return }
        Self.queue.async { PlayerEvents.seek(player, to: position) }
    }

    private func changed(_ new: Track) {
        // The other player stopping says nothing about this one.
        if !new.isPlaying, let track, track.isPlaying, track.player != new.player { return }
        if new != track { track = new }
    }

    private func openedOrQuit(_ player: MusicPlayer, isOpen: Bool) {
        if isOpen {
            if track == nil { track = Track(player: player) }
        } else if track?.player == player {
            track = nil
            findPlayer(except: player)
        }
    }

    /// The song started before this app did. Asks the player only if that's allowed already.
    private func findPlayer(except gone: MusicPlayer? = nil) {
        guard let player = MusicPlayer.allCases.first(where: { $0 != gone && $0.isRunning }) else { return }
        track = Track(player: player)
        read(player)
    }

    private func read(_ player: MusicPlayer) {
        Self.queue.async { [weak self] in
            guard PlayerEvents.permission(for: player, ask: false) == noErr, let found = PlayerEvents.track(of: player) else { return }
            DispatchQueue.main.async {
                // Unless the player announced something meanwhile.
                if let self, self.track == Track(player: player) { self.track = found }
            }
        }
    }

    func send(_ command: Command) {
        if Demo.isOn {
            if command == .playOrPause {
                if let progress, let track { self.progress = Progress(position: progress.position(at: .now, isPlaying: track.isPlaying), duration: progress.duration) }
                track?.isPlaying.toggle()
            }
            return
        }
        guard let player = track?.player, player.isRunning else { return }
        Self.queue.async { [weak self] in
            let answer = PlayerEvents.permission(for: player, ask: true)   // waits for the person, the first time
            if answer == noErr { PlayerEvents.send(command, to: player) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.isBlocked = answer == OSStatus(errAEEventNotPermitted)
                if self.track?.title.isEmpty == true { self.read(player) }
                if self.showsDetails { self.loadDetails() }
            }
        }
    }
}

/// Apple events to the players: the same as in their AppleScript dictionaries.
private enum PlayerEvents {
    private static func code(_ text: String) -> FourCharCode { text.utf8.reduce(0) { $0 << 8 | FourCharCode($1) } }

    static func permission(for player: MusicPlayer, ask: Bool) -> OSStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: player.rawValue)
        return AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, ask)
    }

    private static func event(_ kind: String, _ id: String, _ player: MusicPlayer) -> NSAppleEventDescriptor {
        NSAppleEventDescriptor(eventClass: code(kind), eventID: code(id), targetDescriptor: NSAppleEventDescriptor(bundleIdentifier: player.rawValue),
                               returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
    }

    static func send(_ command: NowPlaying.Command, to player: MusicPlayer) {
        let id = switch command {
        case .playOrPause: "PlPs"
        case .next: "Next"
        case .previous: player == .music ? "Back" : "Prev"   // Music's own button starts the song over first
        }
        do { _ = try event(player == .spotify ? "spfy" : "hook", id, player).sendEvent(options: .waitForReply, timeout: 3) } catch {
            extrasLog.error("the player didn't take the command: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func track(of player: MusicPlayer) -> NowPlaying.Track? {
        guard let state = get(property("pPlS"), from: player)?.enumCodeValue else { return nil }
        let current = property("pTrk")
        guard state != code("kPSS"), let title = get(property("pnam", of: current), from: player)?.stringValue else {
            return NowPlaying.Track(player: player)
        }
        return NowPlaying.Track(player: player, title: title, artist: get(property("pArt", of: current), from: player)?.stringValue ?? "",
                                isPlaying: state == code("kPSP"))
    }

    struct Details {
        var position: Double?
        var duration: Double?
        var album: String?
        var artwork: Data?
        var artworkURL: URL?
    }

    static func details(of player: MusicPlayer, artwork: Bool) -> Details {
        let current = property("pTrk")
        var details = Details(position: get(property("pPos"), from: player)?.doubleValue,
                              duration: get(property("pDur", of: current), from: player)?.doubleValue,
                              album: get(property("pAlb", of: current), from: player)?.stringValue)
        // Spotify says seconds, but gives milliseconds.
        if player == .spotify { details.duration = details.duration.map { $0 / 1000 } }
        if artwork {
            if player == .spotify {
                details.artworkURL = get(property("aUrl", of: current), from: player)?.stringValue.flatMap(URL.init(string:))
            } else {
                details.artwork = get(property("pRaw", of: element("cArt", 1, of: current)), from: player)?.data
            }
        }
        return details
    }

    static func seek(_ player: MusicPlayer, to position: Double) {
        let event = event("core", "setd", player)
        event.setParam(property("pPos"), forKeyword: keyDirectObject)
        event.setParam(NSAppleEventDescriptor(double: position), forKeyword: code("data"))
        _ = try? event.sendEvent(options: .waitForReply, timeout: 3)
    }

    private static func element(_ kind: String, _ index: Int32, of owner: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        let object = NSAppleEventDescriptor.record()
        object.setDescriptor(NSAppleEventDescriptor(typeCode: code(kind)), forKeyword: code("want"))
        object.setDescriptor(NSAppleEventDescriptor(enumCode: code("indx")), forKeyword: code("form"))
        object.setDescriptor(NSAppleEventDescriptor(int32: index), forKeyword: code("seld"))
        object.setDescriptor(owner, forKeyword: code("from"))
        return object.coerce(toDescriptorType: typeObjectSpecifier) ?? object
    }

    private static func get(_ object: NSAppleEventDescriptor, from player: MusicPlayer) -> NSAppleEventDescriptor? {
        let event = event("core", "getd", player)
        event.setParam(object, forKeyword: keyDirectObject)
        return try? event.sendEvent(options: .waitForReply, timeout: 3).paramDescriptor(forKeyword: keyDirectObject)
    }

    private static func property(_ name: String, of owner: NSAppleEventDescriptor? = nil) -> NSAppleEventDescriptor {
        let object = NSAppleEventDescriptor.record()
        object.setDescriptor(NSAppleEventDescriptor(typeCode: code("prop")), forKeyword: code("want"))
        object.setDescriptor(NSAppleEventDescriptor(enumCode: code("prop")), forKeyword: code("form"))
        object.setDescriptor(NSAppleEventDescriptor(typeCode: code(name)), forKeyword: code("seld"))
        object.setDescriptor(owner ?? .null(), forKeyword: code("from"))
        return object.coerce(toDescriptorType: typeObjectSpecifier) ?? object
    }
}

/// On top of the Sound page while a player is open.
struct NowPlayingCard: View {
    @ObservedObject var playing: NowPlaying
    /// False while the song is in its player's card; the permission note still shows here.
    var showsSong = true

    var body: some View {
        if let track = playing.track, showsSong || playing.isBlocked {
            VStack(alignment: .leading, spacing: 5) {
                if showsSong { SongRow(playing: playing, height: 48) }
                if playing.isBlocked {
                    Label("Allow MacExtras to control \(track.player.name) under Automation.", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5, weight: .medium)).foregroundStyle(.orange).padding(.horizontal, 10)
                    Button("Open Privacy Settings…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                    }
                    .controlSize(.small).padding(.horizontal, 10)
                }
            }
            .padding(.horizontal, 10)
        }
    }
}

/// The song with its buttons; nothing while no player is open.
struct SongRow: View {
    @ObservedObject var playing: NowPlaying
    var height = HomePage.rowHeight

    var body: some View {
        if let track = playing.track {
            let isTall = height > HomePage.rowHeight
            HStack(spacing: isTall ? 10 : 8) {
                Image(nsImage: icon(track.player)).resizable().frame(width: isTall ? 32 : 24, height: isTall ? 32 : 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: isTall ? 1 : 0) {
                    Text(track.title.isEmpty ? track.player.name : track.title).font(.system(size: 12.5, weight: .medium))
                    Text(track.title.isEmpty ? "Shows the song when it changes" : track.artist)
                        .font(.system(size: isTall ? 11 : 10)).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .help(track.title.isEmpty ? "" : [track.title, track.artist].joined(separator: "\n"))
                Spacer(minLength: 4)
                HStack(spacing: isTall ? 12 : 6) {
                    button("backward.fill", "Previous", .previous)
                    button(track.isPlaying ? "pause.fill" : "play.fill", track.isPlaying ? "Pause" : "Play", .playOrPause)
                    button("forward.fill", "Next", .next)
                }
                .padding(.trailing, isTall ? 4 : 0)
            }
            .padding(.leading, isTall ? 10 : 8).padding(.trailing, 10)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.06)))
        }
    }

    private func icon(_ player: MusicPlayer) -> NSImage {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.rawValue).map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage()
    }

    private func button(_ symbol: String, _ name: String, _ command: NowPlaying.Command) -> some View {
        Button { playing.send(command) } label: {
            Image(systemName: symbol).font(.system(size: height > HomePage.rowHeight ? 14 : 12)).frame(width: 20, height: 20).contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .icon)).help(name).accessibilityLabel(name)
    }
}

/// Previous, play or pause, and next, for the song in an app's own row or card.
struct SongButtons: View {
    let track: NowPlaying.Track
    let onSong: (NowPlaying.Command) -> Void
    var size: CGFloat = 26

    var body: some View {
        HStack(spacing: 2) {
            button("backward.fill", "Previous", .previous)
            button(track.isPlaying ? "pause.fill" : "play.fill", track.isPlaying ? "Pause" : "Play", .playOrPause)
            button("forward.fill", "Next", .next)
        }
        // A click between the buttons mustn't reach a slider below them.
        .contentShape(Rectangle())
    }

    static func width(size: CGFloat = 26) -> CGFloat { 3 * size + 2 * 2 }

    private func button(_ symbol: String, _ name: String, _ command: NowPlaying.Command) -> some View {
        Button { onSong(command) } label: {
            Image(systemName: symbol).font(.system(size: size > 24 ? 12 : 11)).frame(width: size, height: size).contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .icon)).help(name).accessibilityLabel(name)
    }
}
