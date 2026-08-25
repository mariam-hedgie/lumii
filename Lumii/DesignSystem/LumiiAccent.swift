import SwiftUI

/// The accent colours a user may choose from.
///
/// Each accent is authored twice — a deeper value for paper, a lighter value
/// for charcoal — because no single hex can clear WCAG AA against both an
/// ivory ground and a near-black one. Both values are audited in
/// `ContrastAudit.allChecks`.
///
/// This is interface personalisation only. It is deliberately unrelated to the
/// user's style data, and carries no meaning in recommendations.
public enum LumiiAccent: String, Sendable, Hashable, CaseIterable, Identifiable, Codable {
    case strawberry
    /// Lumii's default: dusty terracotta.
    case terracotta
    case ochre
    case olive
    case indigo
    case plum
    case sea
    case slate

    public var id: String { rawValue }

    public static let `default`: LumiiAccent = .strawberry

    public var displayName: String {
        switch self {
        case .strawberry: "Strawberry"
        case .terracotta: "Terracotta"
        case .ochre: "Ochre"
        case .olive: "Olive"
        case .indigo: "Ink blue"
        case .plum: "Plum"
        case .sea: "Sea"
        case .slate: "Slate"
        }
    }

    /// A short, non-precious description for the settings row and VoiceOver.
    public var accessibilityDescription: String {
        switch self {
        case .strawberry: "Strawberry pink"
        case .terracotta: "Dusty terracotta, the Lumii default"
        case .ochre: "Warm ochre"
        case .olive: "Muted olive green"
        case .indigo: "Deep ink blue"
        case .plum: "Dusty plum"
        case .sea: "Deep sea green"
        case .slate: "Neutral slate"
        }
    }

    public struct Palette: Sendable, Hashable {
        /// The accent itself: AA against every ground in its scheme.
        public let accent: LumiiColorToken
        /// Text and icons drawn *on* a filled accent surface.
        public let onAccent: LumiiColorToken

        /// A quiet accent wash for chips, selection and fills.
        public var accentWash: LumiiColorToken {
            accent.blended(with: LumiiPalette.ground, lightAmount: 0.93, darkAmount: 0.80)
        }

        /// A visible but unobtrusive accent border.
        public var accentEdge: LumiiColorToken {
            accent.blended(with: LumiiPalette.ground, lightAmount: 0.62, darkAmount: 0.55)
        }
    }

    public var palette: Palette {
        switch self {
        case .strawberry:
            Palette(
                accent: LumiiColorToken(light: "#B83D60", dark: "#F7B7C6"),
                onAccent: LumiiColorToken(light: "#FFF9F8", dark: "#301018")
            )
        case .terracotta:
            Palette(
                accent: LumiiColorToken(light: "#A44E36", dark: "#E79376"),
                onAccent: LumiiColorToken(light: "#FFFDF9", dark: "#171310")
            )
        case .ochre:
            Palette(
                accent: LumiiColorToken(light: "#8A5A12", dark: "#E2B266"),
                onAccent: LumiiColorToken(light: "#FFFDF9", dark: "#171310")
            )
        case .olive:
            Palette(
                accent: LumiiColorToken(light: "#556224", dark: "#B7C97F"),
                onAccent: LumiiColorToken(light: "#FFFDF9", dark: "#171310")
            )
        case .indigo:
            Palette(
                accent: LumiiColorToken(light: "#2F5478", dark: "#93BEE0"),
                onAccent: LumiiColorToken(light: "#FFFDF9", dark: "#171310")
            )
        case .plum:
            Palette(
                accent: LumiiColorToken(light: "#7A3961", dark: "#E1A0C7"),
                onAccent: LumiiColorToken(light: "#FFFDF9", dark: "#171310")
            )
        case .sea:
            Palette(
                accent: LumiiColorToken(light: "#1D605E", dark: "#84CAC4"),
                onAccent: LumiiColorToken(light: "#FFFDF9", dark: "#171310")
            )
        case .slate:
            Palette(
                accent: LumiiColorToken(light: "#4C5860", dark: "#B2BFC6"),
                onAccent: LumiiColorToken(light: "#FFFDF9", dark: "#171310")
            )
        }
    }

    /// Swatch colour for the picker, resolved live for the current appearance.
    public var swatch: Color { palette.accent.color }
}
