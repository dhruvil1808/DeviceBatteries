import SwiftUI
import BatteryCore
import ExtrasCore

/// The panel's design for the menu bar. It always opens on Home.
struct HubPanel: View {
    @ObservedObject var extras: Extras
    let state: PanelState
    private static let width: CGFloat = 320
    @State private var page = PanelPage.home
    /// The settings page to open, or nil while the settings are closed.
    @State private var settingsPage: SettingsPage?
    /// Changing the order of the batteries, or what's on Home.
    @State private var isEditing = false
    @AppStorage("homeLayout") private var homeLayout = HomeLayout()
    @AppStorage("welcomed") private var welcomed = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(extras: Extras, state: PanelState, page: PanelPage = .home) {
        self.extras = extras
        self.state = state
        _page = State(initialValue: page)
    }

    var body: some View {
        PageStack(current: !welcomed ? 2 : settingsPage != nil ? 1 : 0) {
            if !welcomed {
                WelcomePage(extras: extras, batteriesOn: state.$batteriesOn, openAtLogin: state.$openAtLogin) {
                    welcomed = true
                    // Shortcuts do nothing until they're allowed.
                    if extras.keys?.isAllowed == false { settingsPage = .shortcuts }
                }
                .page(2)
                .transition(fade)
            } else if let settingsPage {
                PanelSettings(extras: extras, state: state, page: settingsPage, onBack: { self.settingsPage = nil })
                    .page(1)
                    .transition(slide(from: Self.width))
            } else {
                VStack(alignment: .leading, spacing: 0) { main }
                    .page(0)
                    .transition(slide(from: -90))
            }
        }
        .frame(width: Self.width)
        .clipped()
        .onDisappear {
            settingsPage = nil
            isEditing = false
            page = .home
        }
    }

    /// Settings slide in over the main page, which moves aside a little, like in System Settings.
    private func slide(from x: CGFloat) -> AnyTransition {
        let transition: AnyTransition = reduceMotion ? .opacity : .slide(x: x).combined(with: .opacity)
        return transition.animation(.panelPage)
    }

    @ViewBuilder private var main: some View {
        header
        if pages.count > 1, !isEditing {
            PageSwitcher(pages: pages, page: Binding(get: { shownPage ?? page }, set: { page = $0 })).padding(.horizontal, 10).padding(.bottom, 10)
        }
        PageStack(current: isEditing && shownPage == .home ? HomeEditor.pageNumber : shownPage?.rawValue ?? -1) {
            // One branch per page, so each fades in and out.
            switch shownPage {
            case .home where isEditing: HomeEditor(extras: extras, state: state).page(HomeEditor.pageNumber).transition(fade)
            case .home: HomePage(extras: extras, state: state) { page = $0 }.page(PanelPage.home.rawValue).transition(fade)
            case .batteries: BatteriesPage(state: state, isReordering: isEditing).page(PanelPage.batteries.rawValue).transition(fade)
            case .sound: soundPage.page(PanelPage.sound.rawValue).transition(fade)
            case .displays: if let displays = extras.displays { DisplaysPage(displays: displays).page(PanelPage.displays.rawValue).transition(fade) }
            case .shelf, nil: NothingOn(hasShortcuts: extras.keys != nil) { settingsPage = .general }.page(-1).transition(fade)
            }
        }
        Divider().padding(.top, 10)
        menuButton("Quit MacExtras", action: state.onQuit).keyboardShortcut("q")
    }

    private var fade: AnyTransition { .opacity.animation(.panelPage) }

    private var pages: [PanelPage] { state.pages(extras) }
    /// Taken off Home, or there's no Home, so its button goes beside the gear.
    private func isOffHome(_ part: HomePart) -> Bool { homeLayout.hidden.contains(part) || !pages.contains(.home) }

    /// Falls back to the first page when the chosen one is turned off; nil when all are.
    private var shownPage: PanelPage? { pages.contains(page) ? page : pages.first }

    @ViewBuilder private var soundPage: some View {
        if let sound = extras.sound {
            SoundPage(microphones: sound.microphones, speakers: sound.speakers, volumes: sound.volumes, mute: extras.microphone, nowPlaying: sound.nowPlaying)
                .onAppear { sound.volumes.refresh() }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(!isEditing ? "MacExtras" : shownPage == .home ? "Customize Home" : "Change Order").font(.system(size: 15, weight: .semibold))
            Spacer()
            if isEditing {
                Button("Done") { isEditing = false }
                    .font(.system(size: 12, weight: .medium))
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.defaultAction)
            } else {
                if shownPage == .batteries, state.items.count > 1 {
                    headerButton("arrow.up.arrow.down", "Change order") { isEditing = true }
                }
                if shownPage == .batteries { headerButton("arrow.clockwise", "Refresh now", action: state.onRefresh) }
                if shownPage == .home { headerButton("slider.horizontal.3", "Customize Home") { isEditing = true } }
                // Only when Home doesn't have them: it's one click away, and the closed notch shows how they are.
            if extras.isCleaningOn, isOffHome(.cleaning) { CleaningMenu(cleaning: extras.cleaning) }
            if extras.isTimerOn, isOffHome(.timer) { TimerMenu(timer: extras.timer) }
            if extras.isAwakeOn, isOffHome(.awake) { KeepAwakeMenu(awake: extras.awake) }
                headerButton("gearshape", "Settings") { settingsPage = .general }
                    .keyboardShortcut(",")
                    .overlay(alignment: .topTrailing) {
                        if let keys = extras.keys { PermissionDot(keys: keys) }
                    }
            }
        }
        .frame(height: 20)
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private func menuButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .row))
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
    }

    private func headerButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .frame(width: 16, height: 16).contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle(shape: .icon))
        .help(label)
        .accessibilityLabel(label)
    }
}
