import ExtrasCore
import SwiftUI

/// The song, big: opened by clicking the song beside the closed notch.
struct PlayerView: View {
    static let height: CGFloat = 150

    @ObservedObject var playing: NowPlaying
    let volumes: AppVolumes?
    /// The player went away.
    let onGone: () -> Void

    var body: some View {
        if let track = playing.track {
            HStack(spacing: 18) {
                Artwork(image: playing.artwork, player: track.player)
                    .frame(width: Self.height, height: Self.height)
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.title.isEmpty ? track.player.name : track.title).font(.system(size: 18, weight: .semibold))
                        Text(subtitle(track)).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    .help(track.title.isEmpty ? "" : [track.title, track.artist, track.album].filter { !$0.isEmpty }.joined(separator: "\n"))
                    Spacer(minLength: 8)
                    SongProgress(playing: playing, isPlaying: track.isPlaying, tint: track.player.color)
                    Spacer(minLength: 8)
                    ZStack {
                        Controls(playing: playing, track: track)
                        if let volumes { PlayerVolume(volumes: volumes, player: track.player).frame(maxWidth: .infinity, alignment: .trailing) }
                    }
                }
                .frame(height: Self.height)
            }
            .padding(.horizontal, 22)
            .background(alignment: .leading) { Glow(image: playing.artwork, color: track.player.color) }
            .onAppear { playing.showsDetails = true }
            .onDisappear { playing.showsDetails = false }
        } else {
            Color.clear.frame(height: Self.height).onAppear(perform: onGone)
        }
    }

    private func subtitle(_ track: NowPlaying.Track) -> String {
        if track.title.isEmpty { return "Shows the song when it changes" }
        return [track.artist, track.album].filter { !$0.isEmpty }.joined(separator: " — ")
    }
}

/// The album's cover, or the player's colour without one.
private struct Artwork: View {
    let image: NSImage?
    let player: MusicPlayer

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        ZStack {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill).transition(.opacity)
            } else {
                LinearGradient(colors: [player.color.opacity(0.75), player.color.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: "music.note").font(.system(size: 44, weight: .medium)).foregroundStyle(.white.opacity(0.85))
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.08)))
        .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
        .animation(.easeInOut(duration: 0.3), value: image)
        .accessibilityHidden(true)
    }
}

/// A soft light in the cover's colour, behind the player.
private struct Glow: View {
    let image: NSImage?
    let color: Color

    var body: some View {
        let tint = image.flatMap(Self.averageColor) ?? color
        // Fades out before its edges, so it has none.
        EllipticalGradient(colors: [tint.opacity(0.55), tint.opacity(0.15), .clear], center: UnitPoint(x: 0.15, y: 0.5),
                           startRadiusFraction: 0, endRadiusFraction: 0.5)
            .frame(width: NotchPanel.width * 0.9, height: PlayerView.height + 30)
            .animation(.easeInOut(duration: 0.6), value: tint)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The cover shrunk to one pixel, made a little brighter so dark covers still glow.
    private static func averageColor(_ image: NSImage) -> Color? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1, pixelsHigh: 1, bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .medium
        image.draw(in: CGRect(x: 0, y: 0, width: 1, height: 1))
        NSGraphicsContext.restoreGraphicsState()
        guard let pixel = rep.colorAt(x: 0, y: 0) else { return nil }
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        pixel.usingColorSpace(.deviceRGB)?.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return Color(hue: hue, saturation: min(saturation * 1.2, 1), brightness: max(brightness, 0.6))
    }
}

/// How far the song is; drag or click it to go elsewhere in the song.
private struct SongProgress: View {
    @ObservedObject var playing: NowPlaying
    let isPlaying: Bool
    let tint: Color
    @State private var dragged: Double?
    @State private var isHovering = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let progress = playing.progress
            let duration = progress?.duration ?? 0
            let position = dragged ?? progress?.position(at: context.date, isPlaying: isPlaying) ?? 0
            let fraction = duration > 0 ? position / duration : 0
            VStack(spacing: 5) {
                GeometryReader { geometry in
                    let height: CGFloat = isHovering || dragged != nil ? 8 : 5
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.15))
                        Capsule().fill(.white.opacity(0.9)).frame(width: max(height, geometry.size.width * fraction))
                    }
                    .frame(height: height)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            guard duration > 0 else { return }
                            dragged = min(max(drag.location.x / geometry.size.width, 0), 1) * duration
                        }
                        .onEnded { _ in
                            if let dragged { playing.seek(to: dragged) }
                            dragged = nil
                        })
                }
                .frame(height: 12)
                .onHover { isHovering = $0 && duration > 0 }
                .animation(.snappy(duration: 0.2), value: isHovering || dragged != nil)
                HStack {
                    Text(duration > 0 ? time(position) : "–:––")
                    Spacer()
                    Text(duration > 0 ? "-" + time(duration - position) : "–:––")
                }
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
            }
            .accessibilityElement()
            .accessibilityLabel("Song position")
            .accessibilityValue(duration > 0 ? "\(time(position)) of \(time(duration))" : "Unknown")
            .accessibilityAdjustableAction { direction in
                guard duration > 0 else { return }
                playing.seek(to: min(max(position + (direction == .increment ? 10 : -10), 0), duration))
            }
        }
    }

    private func time(_ seconds: Double) -> String {
        let seconds = Int(seconds.rounded(.down))
        return seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
            : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

private struct Controls: View {
    let playing: NowPlaying
    let track: NowPlaying.Track

    var body: some View {
        HStack(spacing: 14) {
            button("backward.fill", "Previous", .previous, size: 17)
            button(track.isPlaying ? "pause.fill" : "play.fill", track.isPlaying ? "Pause" : "Play", .playOrPause, size: 26)
            button("forward.fill", "Next", .next, size: 17)
        }
    }

    private func button(_ symbol: String, _ name: String, _ command: NowPlaying.Command, size: CGFloat) -> some View {
        Button { playing.send(command) } label: {
            Image(systemName: symbol).font(.system(size: size)).contentTransition(.symbolEffect(.replace))
                .frame(width: size + 20, height: size + 16).contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .icon)).help(name).accessibilityLabel(name)
    }
}

/// The player app's own volume, as on the Sound page.
private struct PlayerVolume: View {
    @ObservedObject var volumes: AppVolumes
    let player: MusicPlayer

    var body: some View {
        let volume = volumes.volume(player.rawValue)
        LevelSlider(label: "\(player.name) volume", level: sliderPosition(forVolume: volume), unavailable: nil,
                    iconWidth: 26, height: 24, fill: 0.3, emptiesAtZero: true, boostFrom: sliderPosition(forVolume: 1),
                    onChange: { volumes.set(appVolume(forSliderPosition: $0), for: player.rawValue) }) {
            Image(systemName: volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill").font(.system(size: 10)).frame(width: 26)
        }
        .frame(width: 120)
    }
}
