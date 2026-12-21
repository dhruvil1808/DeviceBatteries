import AppKit

/// Where the app lives. Each place has its own design.
enum AppPlace: String, CaseIterable {
    case notch, menuBar

    static var hasNotch: Bool { NSScreen.screens.contains { $0.safeAreaInsets.top > 0 } }

    var title: String {
        switch self {
        case .notch: Self.hasNotch ? "Notch" : "Top of Screen"
        case .menuBar: "Menu Bar"
        }
    }

    /// Decided once, so that closing the lid doesn't move the app.
    static func chooseFirst() {
        guard UserDefaults.standard.showIn == nil else { return }
        UserDefaults.standard.set((hasNotch ? AppPlace.notch : .menuBar).rawValue, forKey: "showIn")
    }
}

extension UserDefaults {
    /// Named like its key, so changes can be observed.
    @objc dynamic var showIn: String? { string(forKey: "showIn") }
}
