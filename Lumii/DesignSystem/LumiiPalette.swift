import SwiftUI

// MARK: - Scheme

/// The two concrete appearances a colour token resolves into.
/// (`LumiiAppearance` is the *preference*, which includes "system".)
public enum LumiiScheme: String, Sendable, Hashable, CaseIterable {
    case light
    case dark

    public var colorScheme: ColorScheme {
        switch self {
        case .light: .light
        case .dark: .dark
        }
    }

    public init(_ colorScheme: ColorScheme) {
        self = colorScheme == .dark ? .dark : .light
    }

    public var label: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

// MARK: - Token

/// A semantic colour with an explicit value in each scheme.
///
/// Dark is authored by hand, not derived by inverting light: Lumii's dark mode
/// is a warm charcoal room, not a photographic negative of the paper.
public struct LumiiColorToken: Sendable, Hashable {
    public let light: LumiiRGB
    public let dark: LumiiRGB

    public init(light: LumiiRGB, dark: LumiiRGB) {
        self.light = light
        self.dark = dark
    }

    public init(light: String, dark: String) {
        self.init(light: LumiiRGB(hex: light), dark: LumiiRGB(hex: dark))
    }

    public func value(for scheme: LumiiScheme) -> LumiiRGB {
        switch scheme {
        case .light: light
        case .dark: dark
        }
    }

    /// A `Color` that follows the resolved appearance automatically.
    public var color: Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark.uiColor : light.uiColor
        })
    }

    public func color(for scheme: LumiiScheme) -> Color {
        value(for: scheme).color
    }

    /// A copy of the token with both values blended toward `other`.
    public func blended(with other: LumiiColorToken, lightAmount: Double, darkAmount: Double) -> LumiiColorToken {
        LumiiColorToken(
            light: light.blended(with: other.light, amount: lightAmount),
            dark: dark.blended(with: other.dark, amount: darkAmount)
        )
    }

    public func opacity(_ value: Double) -> Color {
        color.opacity(value)
    }
}

public extension LumiiRGB {
    var color: Color { Color(uiColor: uiColor) }

    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: 1)
    }

    /// Linear sRGB-space blend. `amount` 0 keeps `self`, 1 returns `other`.
    func blended(with other: LumiiRGB, amount: Double) -> LumiiRGB {
        let t = min(max(amount, 0), 1)
        return LumiiRGB(
            red: red + (other.red - red) * t,
            green: green + (other.green - green) * t,
            blue: blue + (other.blue - blue) * t
        )
    }
}

// MARK: - The palette

/// Raw semantic colour values. Feature code should not read this directly —
/// it reads `LumiiTheme` (which folds in the user's accent choice).
///
/// Contrast for every shipped pairing is asserted in
/// `LumiiTests/DesignSystemContrastTests.swift` via `ContrastAudit`.
public enum LumiiPalette {

    // Grounds — warm paper in light, warm charcoal in dark.
    // Light stacks *upward* into brighter paper; dark stacks upward into
    // slightly warmer, slightly lighter charcoal, the way lamplight falls.

    /// The page itself. Bone / warm paper.
    public static let ground = LumiiColorToken(light: "#FFF9F7", dark: "#1D1114")
    /// A sheet or panel sitting on the page.
    public static let surface = LumiiColorToken(light: "#FFFFFF", dark: "#26161A")
    /// A card lifted off the page — where garments live.
    public static let raised = LumiiColorToken(light: "#FFFDFC", dark: "#302026")
    /// A recessed well (input fields, empty slots).
    public static let sunken = LumiiColorToken(light: "#F8E9EB", dark: "#160B0E")

    // Ink

    /// Deep warm ink. Never pure black.
    public static let textPrimary = LumiiColorToken(light: "#34201F", dark: "#FFF0F0")
    public static let textSecondary = LumiiColorToken(light: "#644B4A", dark: "#E1C7CA")
    /// Still AA at body size — Lumii has no "decorative" text.
    public static let textTertiary = LumiiColorToken(light: "#7A5F5E", dark: "#BFA3A6")

    // Lines and shadow

    public static let separator = LumiiColorToken(light: "#E2D9CC", dark: "#37302A")
    /// Hairline around raised paper — the cut edge of the sheet.
    public static let paperEdge = LumiiColorToken(light: "#E7DFD2", dark: "#3A322B")
    /// Shadow ink. Warm brown-black in light, true black in dark.
    public static let shadow = LumiiColorToken(light: "#4A3A28", dark: "#000000")

    // States

    /// Confirmed / owned / clean.
    public static let success = LumiiColorToken(light: "#2E6B4C", dark: "#7DC79E")
    /// Worth knowing before you leave the house. Never used for errors.
    public static let caution = LumiiColorToken(light: "#8A5712", dark: "#E0AE62")
    /// **Unknown / uncertain.** A cool, quiet slate that is legibly *not*
    /// terracotta, *not* success and *not* caution, and carries no alarm.
    /// Lumii says "I don't know" often; it must read as calm honesty.
    public static let unknown = LumiiColorToken(light: "#475874", dark: "#A6B6C6")

    /// Soft washes for chips and inline markers, blended from the state colour
    /// into the ground so they stay in the same paper family.
    public static func wash(of token: LumiiColorToken) -> LumiiColorToken {
        token.blended(with: ground, lightAmount: 0.91, darkAmount: 0.78)
    }
}
