import AppKit
import Observation

/// The app's state: the flavor and accent and the design system viewer's
/// page (kept in UserDefaults), the theme built from them, and whether the
/// design system dialog is open. RootView puts the theme in the
/// environment at the window's root, so a change of either re-themes the
/// whole window at once.
@Observable
final class AppState {
    /// UserDefaults keys, in the app's own domain (its bundle id).
    enum Keys {
        static let flavor = "flavor"
        static let accent = "accent"
        static let designSystemPage = "designSystemPage"
    }

    /// The design system viewer's page, so it reopens where it was.
    var designSystemPage: GalleryPage {
        didSet { defaults.set(designSystemPage.rawValue, forKey: Keys.designSystemPage) }
    }

    var flavor: Flavor {
        didSet {
            defaults.set(flavor.rawValue, forKey: Keys.flavor)
            themeChanged()
        }
    }

    var accent: Accent {
        didSet {
            defaults.set(accent.rawValue, forKey: Keys.accent)
            themeChanged()
        }
    }

    var designSystemOpen = false

    private(set) var theme: Theme

    /// The window, once it is shown (WindowReader): its appearance and
    /// ground follow the flavor.
    @ObservationIgnored weak var window: NSWindow? {
        didSet { applyWindowTheme() }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let f = Flavor(rawValue: defaults.string(forKey: Keys.flavor) ?? "") ?? .frappe
        let a = Accent(rawValue: defaults.string(forKey: Keys.accent) ?? "") ?? .mauve
        flavor = f
        accent = a
        designSystemPage = GalleryPage(rawValue: defaults.string(forKey: Keys.designSystemPage) ?? "") ?? .first
        theme = Theme(flavor: f, accent: a)
    }

    private func themeChanged() {
        if theme.flavorChoice != flavor || theme.accentChoice != accent {
            theme = Theme(flavor: flavor, accent: accent)
        }
        applyWindowTheme()
    }

    /// The window's native controls' appearance (aqua for Latte, dark aqua
    /// otherwise: segmented pickers, menus, scrollers, text fields) and its
    /// ground.
    func applyWindowTheme() {
        guard let window else { return }
        window.appearance = NSAppearance(named: theme.flavorChoice.appearanceName)
        window.backgroundColor = theme.palette.crust.nsColor
    }
}
