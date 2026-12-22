import BatteryCore
import Combine
import ExtrasCore
import SwiftUI

/// The panel's design for the notch: wide and short, with its buttons beside the notch. It always opens on Home.
struct NotchPanel: View {
    static let width: CGFloat = 640

    @ObservedObject var extras: Extras
    let state: PanelState
    let notch: CGSize
    @State private var page: PanelPage
    @State private var settingsPage: SettingsPage?
    /// Changing the order of the batteries, or what's on Home.
    @State private var isEditing = false
    @AppStorage("homeLayout") private var homeLayout = HomeLayout()
    @AppStorage("welcomed") private var welcomed = false
    /// The page shown before, to slide the next one in from its side.
    @State private var lastNumber = 0
    /// The song, big, instead of the pages: opened by clicking the song beside the closed notch.
    @State private var isPlayer: Bool
    @Namespace private var tabs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(extras: Extras, state: PanelState, notch: CGSize, page: PanelPage = .home, showsPlayer: Bool = false, settings: SettingsPage? = nil,
         isEditing: Bool = false) {
        self.extras = extras
        self.state = state
        self.notch = notch
        _page = State(initialValue: extras.shelf?.isTargeted == true ? .shelf : page)
        _settingsPage = State(initialValue: settings)
        _isEditing = State(initialValue: isEditing)
        _isPlayer = State(initialValue: showsPlayer && extras.sound != nil && extras.shelf?.isTargeted != true)
    }

    private var pages: [PanelPage] { state.pages(extras) }
    /// Taken off Home, or there's no Home, so its button goes beside the gear.
    private func isOffHome(_ part: HomePart) -> Bool { homeLayout.hidden.contains(part) || !pages.contains(.home) }
    private var shownPage: PanelPage? { pages.contains(page) ? page : pages.first }
    private var shownSettings: SettingsPage? {
        settingsPage.map { state.settingsPages(extras).contains($0) ? $0 : .general }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: 2) { if welcomed { leading } }.frame(maxWidth: .infinity, alignment: .leading)
                    .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: shownSettings)
                Color.clear.frame(width: notch.width + 8)
                HStack(spacing: 2) { if welcomed { trailing } }.frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(height: max(notch.height, 30))
            .padding(.horizontal, 12)

            PageStack(current: number) {
                if isPlayer, welcomed, let sound = extras.sound {
                    PlayerView(playing: sound.nowPlaying, volumes: sound.volumes) { isPlayer = false }
                        .padding(.top, 14).padding(.bottom, 22).page(Self.playerNumber).transition(fade)
                } else if !welcomed {
                    WelcomePage(extras: extras, batteriesOn: state.$batteriesOn, openAtLogin: state.$openAtLogin) {
                        welcomed = true
                        if extras.keys?.isAllowed == false { settingsPage = .shortcuts }
                    }
                    .page(20).transition(fade)
                } else if let shownSettings {
                    SettingsContent(extras: extras, state: state, page: shownSettings)
                        .padding(.horizontal, 6).padding(.top, 8).padding(.bottom, 16)
                        .page(10).transition(fade)
                } else {
                    switch shownPage {
                    case .home where isEditing:
                        HomeEditor(extras: extras, state: state)
                            .padding(.horizontal, 6).padding(.top, 8).padding(.bottom, 16).page(HomeEditor.pageNumber).transition(fade)
                    case .home:
                        HomePage(extras: extras, state: state) { page = $0 }
                            .padding(.top, 8).padding(.bottom, 16).page(PanelPage.home.rawValue).transition(fade)
                    case .batteries:
                        BatteriesPage(state: state, isReordering: isEditing)
                            .padding(.top, 10).padding(.bottom, 16).page(PanelPage.batteries.rawValue).transition(fade)
                    case .sound: sound.page(PanelPage.sound.rawValue).transition(fade)
                    case .displays:
                        if let displays = extras.displays {
                            DisplaysPage(displays: displays).frame(maxWidth: .infinity)
                                .padding(.top, 10).padding(.bottom, 16).page(PanelPage.displays.rawValue).transition(fade)
                        }
                    case .shelf: if let shelf = extras.shelf { ShelfPage(store: shelf).padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 16).page(PanelPage.shelf.rawValue).transition(fade) }
                    case nil: NothingOn(hasShortcuts: extras.keys != nil) { settingsPage = .general }.page(9).transition(fade)
                    }
                }
            }
        }
        .frame(width: Self.width)
        .environment(\.isWide, true)
        .background { Button("Quit", action: state.onQuit).keyboardShortcut("q").opacity(0).accessibilityHidden(true) }
        .onChange(of: number) { _, new in lastNumber = new }
        .onDisappear {
            isPlayer = false
            settingsPage = nil
            isEditing = false
            page = .home
        }
        .onReceive(extras.shelf?.$isTargeted.eraseToAnyPublisher() ?? Empty().eraseToAnyPublisher()) { isTargeted in
            guard isTargeted else { return }
            isPlayer = false
            settingsPage = nil
            isEditing = false
            page = .shelf
        }
    }

    private static let playerNumber = 30
    private var number: Int { isPlayer && welcomed ? Self.playerNumber : !welcomed ? 20 : shownSettings != nil ? 10 : isEditing && shownPage == .home ? HomeEditor.pageNumber : shownPage?.rawValue ?? 9 }
    /// The new page slides in from the side of its tab while the old one fades. The old one can't slide: a page that's
    /// leaving keeps the transition it had before, which doesn't know where the next one is.
    private var fade: AnyTransition {
        guard !reduceMotion else { return .opacity.animation(.panelPage) }
        return AnyTransition.asymmetric(insertion: .slide(x: number >= lastNumber ? 28 : -28).combined(with: .opacity), removal: .opacity)
            .animation(.panelPage)
    }

    @ViewBuilder private var leading: some View {
        if isPlayer, let track = extras.sound?.nowPlaying.track {
            OpenPlayerButton(player: track.player)
        } else if let shownSettings {
            NotchButton(symbol: "chevron.left", label: "Back") { settingsPage = nil }.keyboardShortcut(.cancelAction)
            ForEach(state.settingsPages(extras), id: \.self) { choice in
                NotchButton(symbol: choice.symbol, label: choice.title, isOn: choice == shownSettings, pill: tabs) { settingsPage = choice }
            }
        } else if isEditing {
            Text(shownPage == .home ? "Customize Home" : "Drag to change the order").font(.system(size: 12, weight: .medium)).padding(.leading, 6)
        } else if pages.count > 1 {
            // A wide notch may leave no room for the name.
            ViewThatFits(in: .horizontal) { tabs(showName: true); tabs(showName: false) }
        } else {
            Text("MacExtras").font(.system(size: 13, weight: .semibold)).padding(.leading, 6)
        }
    }

    private func tabs(showName: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(pages, id: \.self) { choice in
                NotchButton(symbol: choice.symbol, label: choice.title, isOn: choice == shownPage, showsName: showName, pill: tabs) { page = choice }
            }
        }
        // Only the tabs: the pill glides to the new one. The pages have their own transitions.
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: shownPage)
    }

    @ViewBuilder private var trailing: some View {
        if isPlayer, extras.sound != nil {
            NotchButton(symbol: "square.grid.2x2", label: "Show everything") { isPlayer = false }
        } else if let shownSettings {
            Text(shownSettings.title).font(.system(size: 13, weight: .semibold)).padding(.trailing, 6)
        } else if isEditing {
            Button("Done") { isEditing = false }
                .font(.system(size: 12, weight: .semibold)).buttonStyle(.borderless).keyboardShortcut(.defaultAction).padding(.trailing, 6)
        } else {
            if shownPage == .batteries {
                if state.items.count > 1 { NotchButton(symbol: "arrow.left.arrow.right", label: "Change order") { isEditing = true } }
                NotchButton(symbol: "arrow.clockwise", label: "Refresh now", action: state.onRefresh)
            }
            if shownPage == .home { NotchButton(symbol: "slider.horizontal.3", label: "Customize Home") { isEditing = true } }
            // Only when Home doesn't have them: it's one click away, and the closed notch shows how they are.
            if extras.isCleaningOn, isOffHome(.cleaning) { CleaningMenu(cleaning: extras.cleaning) }
            if extras.isTimerOn, isOffHome(.timer) { TimerMenu(timer: extras.timer) }
            if extras.isAwakeOn, isOffHome(.awake) { KeepAwakeMenu(awake: extras.awake) }
            NotchButton(symbol: "gearshape", label: "Settings") { isEditing = false; settingsPage = .general }
                .keyboardShortcut(",")
                .overlay(alignment: .topTrailing) { if let keys = extras.keys { PermissionDot(keys: keys).offset(x: -6, y: 3) } }
        }
    }

    @ViewBuilder private var sound: some View {
        if let sound = extras.sound {
            SoundPage(microphones: sound.microphones, speakers: sound.speakers, volumes: sound.volumes, mute: extras.microphone, nowPlaying: sound.nowPlaying)
                .onAppear { sound.volumes.refresh() }
                .padding(.horizontal, 4).padding(.top, 10).padding(.bottom, 16)
        }
    }
}

/// The player's icon and name: brings the player to the front.
private struct OpenPlayerButton: View {
    let player: MusicPlayer
    @State private var isHovering = false

    var body: some View {
        Button {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.rawValue) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
        } label: {
            HStack(spacing: 6) {
                Image(nsImage: player.icon).resizable().frame(width: 18, height: 18)
                Text(player.name).font(.system(size: 11.5, weight: .semibold))
            }
            .padding(.leading, 4).padding(.trailing, 8)
            .frame(minHeight: 22)
            .background(Capsule().fill(.primary.opacity(isHovering ? 0.1 : 0)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help("Open \(player.name)")
    }
}

/// A small button beside the notch; filled when it's the page being shown.
private struct NotchButton: View {
    let symbol: String
    let label: String
    var isOn = false
    /// The name of the page being shown, beside its icon.
    var showsName = false
    /// Where the highlight of the page being shown moves between tabs.
    var pill: Namespace.ID?
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                if showsName, isOn { Text(label).font(.system(size: 11.5, weight: .semibold)).fixedSize() }
            }
            .foregroundStyle(.white.opacity(isOn ? 1 : 0.6))
            .padding(.horizontal, showsName && isOn ? 8 : 0)
            .frame(minWidth: 28, minHeight: 22)   // all of them fit beside a wide notch
            .background {
                if isOn, let pill {
                    Capsule().fill(.primary.opacity(0.18)).matchedGeometryEffect(id: "pill", in: pill)
                } else {
                    Capsule().fill(.primary.opacity(isOn ? 0.18 : isHovering ? 0.1 : 0))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
