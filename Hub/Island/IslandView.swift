import ExtrasCore
import SwiftUI

@MainActor
final class IslandModel: ObservableObject {
    @Published var isOpen = false
    /// The notch, or a small tab on screens without one.
    @Published var closedSize = CGSize(width: 180, height: 32)
    /// Down to the bottom of the menu bar, so a click just under the notch counts too.
    @Published var clickHeight: CGFloat = 32
    /// Shown beside the closed notch for a few seconds.
    @Published var notice: Notice?
    /// Shown for as long as cut files wait to be pasted.
    @Published var cutFileCount = 0
    /// Shown for as long as the microphones are muted.
    @Published var isMicrophoneMuted = false
    /// Shown while a song plays, when there's nothing else to show.
    @Published var song: MusicPlayer?
    /// Shown while any app uses a camera.
    @Published var isCameraOn = false
    /// A countdown, and when it's over, until it's stopped.
    @Published var timerEnd: Date?
    @Published var isTimerDone = false
    @Published var awake = KeepAwake.State.off
    /// A new screenshot, for a few seconds.
    @Published var screenshot: Screenshot?
    /// For pictures: symbols stand still, so they're caught whole.
    var isStill = false
    /// The page the panel opens on, when the notch was clicked for something.
    var opensPage: PanelPage?
    /// Returns whether to open the panel.
    var onScreenshot: (Screenshot) -> Bool = { _ in false }
    var onStopTimer: () -> Void = {}

    struct Screenshot: Equatable {
        let url: URL
        let picture: NSImage
        /// Clicking puts it on the Shelf; without the Shelf, it opens.
        let goesToShelf: Bool
    }
    /// Of the open panel.
    var panelHeight: CGFloat = 0
    /// The notch was clicked while it showed the song, so the panel opens on the player.
    var opensPlayer = false
    var toggle: () -> Void = {}
}

/// Black like the notch: grows a little under the mouse, and into the panel when clicked.
struct IslandView: View {
    static let openWidth = NotchPanel.width
    /// On each side of the closed notch, for live info.
    static let earWidth: CGFloat = 54

    @ObservedObject var model: IslandModel
    let panel: AnyView
    @State private var isHovering = false
    @State private var panelHeight: CGFloat = 0
    @AppStorage("liveInfo") private var showsLiveInfo = true
    @AppStorage(LiveItem.song.key) private var showsSong = true
    @AppStorage(LiveItem.timer.key) private var showsTimer = true
    @AppStorage(LiveItem.camera.key) private var showsCamera = true
    @AppStorage(LiveItem.microphone.key) private var showsMicrophone = true
    @AppStorage(LiveItem.awake.key) private var showsAwake = true
    @AppStorage(LiveItem.cut.key) private var showsCut = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// What's beside the closed notch: the most pressing first.
    private enum Ear: Equatable {
        case notice(Notice), screenshot(IslandModel.Screenshot), timerDone, muted, camera, timer(Date), cut(Int), song(MusicPlayer), awake(Date?)
    }

    private var ear: Ear? {
        guard showsLiveInfo, !model.isOpen else { return nil }
        if let notice = model.notice { return .notice(notice) }
        if let screenshot = model.screenshot { return .screenshot(screenshot) }
        if model.isTimerDone, showsTimer { return .timerDone }
        if model.isMicrophoneMuted, showsMicrophone { return .muted }
        if model.isCameraOn, showsCamera { return .camera }
        if let end = model.timerEnd, showsTimer { return .timer(end) }
        if model.cutFileCount > 0, showsCut { return .cut(model.cutFileCount) }
        if let player = model.song, showsSong { return .song(player) }
        guard showsAwake else { return nil }
        switch model.awake {
        case .off: return nil
        case .on: return .awake(nil)
        case .until(let end): return .awake(end)
        }
    }

    private var hasEars: Bool { ear != nil }

    private var size: CGSize {
        if model.isOpen { return CGSize(width: Self.openWidth, height: max(panelHeight, model.clickHeight)) }
        let grow: CGFloat = isHovering ? 1 : 0
        return CGSize(width: model.closedSize.width + (hasEars ? 2 * Self.earWidth : 0) + 12 * grow, height: model.closedSize.height + 8 * grow)
    }

    private var shape: IslandShape {
        model.isOpen ? IslandShape(flare: 10, radius: 24) : isHovering ? IslandShape(flare: 6, radius: 13)
            : hasEars ? IslandShape(flare: 5, radius: 11) : IslandShape(flare: 0, radius: 9)
    }

    var body: some View {
        shape.fill(.black)
            .overlay(alignment: .top) {
                ZStack(alignment: .top) {
                    if model.isOpen {
                        panel
                            .fixedSize(horizontal: false, vertical: true)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                                model.panelHeight = height
                                withAnimation(reduceMotion ? nil : .panelPage) { panelHeight = height }
                            }
                            .transition(reduceMotion ? .opacity : .fromNotch)
                    }
                }
                .frame(width: Self.openWidth)
            }
            .overlay(alignment: .top) { ears }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            .overlay(alignment: .top) { clickArea }
            // The window changes under the mouse, so macOS may not say that it left. The island would close in two steps.
            .onChange(of: model.isOpen) { isHovering = false }
            .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.18), value: model.isOpen)
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.3), value: isHovering)
            .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2), value: hasEars)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .environment(\.colorScheme, .dark)
    }

    /// Live info: a symbol to the left of the notch and a level to the right.
    @ViewBuilder private var ears: some View {
        if let ear {
            HStack(spacing: 0) {
                left(ear)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: Self.earWidth)
                Spacer(minLength: 0)
                right(ear)
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .frame(width: Self.earWidth)
            }
            .frame(width: model.closedSize.width + 2 * Self.earWidth, height: model.closedSize.height)
            .transition(reduceMotion ? .opacity : .blurred)
            .accessibilityHidden(true)   // the notifications say the same
        }
    }

    @ViewBuilder private func left(_ ear: Ear) -> some View {
        switch ear {
        case .notice(let notice):
            Image(systemName: notice.symbol).foregroundStyle(notice.symbol.hasSuffix(".bolt") ? notice.color : .white)
        case .screenshot(let screenshot):
            Image(nsImage: screenshot.picture).resizable().scaledToFill().frame(width: 38, height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 4)).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.3)))
        case .timerDone:
            Image(systemName: "bell.fill").foregroundStyle(.orange)
                .symbolEffect(.wiggle, options: .repeating, isActive: !reduceMotion && !model.isStill)
        case .muted: Image(systemName: "mic.slash.fill").foregroundStyle(.red)
        case .camera: Image(systemName: "video.fill").foregroundStyle(.green)
        case .timer: Image(systemName: "timer").symbolRenderingMode(.palette).foregroundStyle(Color.orange, Color.orange)
        case .cut: Image(systemName: "scissors").foregroundStyle(.white)
        case .song(let player): Image(nsImage: player.icon).resizable().frame(width: 18, height: 18)
        case .awake: Image(systemName: "cup.and.saucer.fill").foregroundStyle(.orange)
        }
    }

    @ViewBuilder private func right(_ ear: Ear) -> some View {
        switch ear {
        case .notice(let notice):
            if let text = notice.text { Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(notice.color) }
            else if let level = notice.level { Text("\(level)%").foregroundStyle(notice.color) }
            else { Image(systemName: notice.mark).foregroundStyle(notice.color) }
        case .screenshot(let screenshot):
            Image(systemName: screenshot.goesToShelf ? "tray.and.arrow.down.fill" : "arrow.up.forward.square").foregroundStyle(.white)
        case .timerDone:
            Text("0:00").foregroundStyle(.orange)
                .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion && !model.isStill)
        case .muted: Text("Muted").font(.system(size: 11, weight: .semibold)).foregroundStyle(.red)
        case .camera: Text("On").font(.system(size: 11, weight: .semibold)).foregroundStyle(.green)
        case .timer(let end):
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = end.timeIntervalSince(context.date)
                Text(timerText(left)).font(.system(size: left >= 3600 ? 10.5 : 13, weight: .semibold).monospacedDigit()).foregroundStyle(.orange)
            }
        case .cut(let count): Text("\(count)").foregroundStyle(.white)
        case .song(let player):
            // Moves while the song plays; the ears go away when it stops.
            Image(systemName: "waveform").foregroundStyle(player.color)
                .symbolEffect(.variableColor.iterative.dimInactiveLayers, options: .repeating, isActive: !reduceMotion && !model.isStill)
        case .awake(let end):
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text(awakeText(remaining: end.map { $0.timeIntervalSince(context.date) })).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.orange)
            }
        }
    }

    /// The notch itself: opens the panel, and closes it again.
    private var clickArea: some View {
        Color.black.opacity(0.01)   // fully clear parts let clicks through
            // Beside the notch are the panel's buttons.
            .frame(width: model.isOpen ? model.closedSize.width : size.width, height: model.isOpen ? model.closedSize.height : max(size.height, model.clickHeight))
            .contentShape(Rectangle())
            .onHover { isHovering = $0 && !model.isOpen }
            .onTapGesture { open() }
            .accessibilityElement()
            .accessibilityLabel("MacExtras")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open() }
    }

    /// Some things beside the notch do something of their own when clicked.
    private func open() {
        if !model.isOpen {
            model.opensPage = nil
            model.opensPlayer = false
            switch ear {
            case .screenshot(let screenshot):
                guard model.onScreenshot(screenshot) else { return }
                model.opensPage = .shelf
            case .timerDone: return model.onStopTimer()
            case .song: model.opensPlayer = true
            default: break
            }
        }
        model.toggle()
    }
}

/// Flat along the top edge of the screen, with corners that flare out into it and round ones at the bottom.
struct IslandShape: Shape {
    var flare: CGFloat
    var radius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(flare, radius) }
        set { flare = newValue.first; radius = newValue.second }
    }

    /// The flares are outside of `rect`, so the panel keeps its full width.
    func path(in rect: CGRect) -> Path {
        let flare = max(flare, 0), radius = max(min(radius, rect.height / 2, rect.width / 2), 0)
        return Path { path in
            path.move(to: CGPoint(x: rect.minX - flare, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY + flare), control: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
            path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX + radius, y: rect.maxY), radius: radius)
            path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY - radius), radius: radius)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + flare))
            path.addQuadCurve(to: CGPoint(x: rect.maxX + flare, y: rect.minY), control: CGPoint(x: rect.maxX, y: rect.minY))
            path.closeSubpath()
        }
    }
}
