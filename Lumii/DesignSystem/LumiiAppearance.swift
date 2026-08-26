import SwiftUI

/// The user's appearance *preference*. Distinct from `LumiiScheme`, which is
/// the concrete resolved appearance a colour token uses.
public enum LumiiAppearance: String, Sendable, Hashable, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: "system"
        case .light: "light"
        case .dark: "dark"
        }
    }

    public var symbolName: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    /// `nil` means "follow the device", which is what SwiftUI's
    /// `preferredColorScheme` expects.
    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Holds the two interface-personalisation preferences and persists them.
///
/// `UserDefaults` is the right home here: appearance and accent are interface
/// settings, not style or personal data. Nothing in this file touches the
/// closet, the profile, or anything the privacy model protects.
@MainActor
@Observable
public final class LumiiThemeController {

    public enum StorageKey {
        public static let appearance = "lumii.interface.appearance"
        public static let accent = "lumii.interface.accent"
    }

    private let defaults: UserDefaults

    public var appearance: LumiiAppearance {
        didSet {
            guard appearance != oldValue else { return }
            defaults.set(appearance.rawValue, forKey: StorageKey.appearance)
        }
    }

    public var accent: LumiiAccent {
        didSet {
            guard accent != oldValue else { return }
            defaults.set(accent.rawValue, forKey: StorageKey.accent)
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedAppearance = defaults.string(forKey: StorageKey.appearance)
        let storedAccent = defaults.string(forKey: StorageKey.accent)
        self.appearance = storedAppearance.flatMap(LumiiAppearance.init(rawValue:)) ?? .system
        // `LumiiAccent.stored` also accepts the pre-rename names, so warming up
        // the palette does not silently discard someone's saved choice.
        self.accent = storedAccent.flatMap(LumiiAccent.stored) ?? .default
    }

    /// An in-memory controller for previews, the gallery and tests — never
    /// writes to the user's real defaults.
    public static func ephemeral(
        appearance: LumiiAppearance = .system,
        accent: LumiiAccent = .default
    ) -> LumiiThemeController {
        let suite = UserDefaults(suiteName: "lumii.designsystem.ephemeral.\(UUID().uuidString)") ?? .standard
        let controller = LumiiThemeController(defaults: suite)
        controller.appearance = appearance
        controller.accent = accent
        return controller
    }

    public var theme: LumiiTheme { LumiiTheme(accent: accent) }
}
