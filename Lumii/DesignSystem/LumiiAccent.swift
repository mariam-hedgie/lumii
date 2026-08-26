import SwiftUI

/// The accent colours a user may choose from.
///
/// ## Why an accent has two colours, not one
///
/// An accent does two different jobs, and they have different contrast rules:
///
/// - As a **fill** — the primary button, the send circle, a selected chip — it is
///   a surface with text drawn *on top of it*. WCAG 1.4.11 asks a filled control
///   for 3:1 against the page it sits on; the text on it is what needs 4.5:1.
/// - As **ink** — an accented word, a small glyph — it is text, and text needs
///   4.5:1 against whatever it is printed on.
///
/// Lumii used to ship one token for both, held to the stricter rule. That made
/// every accent a deep, heavy colour: a strawberry that had to clear 4.5:1 on
/// ivory paper could only be a dark crimson. Splitting the token lets the fill
/// be an actual soft strawberry while accented *text* stays exactly as readable
/// as before — the requirement did not move, it landed on the token that
/// carries text.
///
/// Both values are audited in `ContrastAudit.allChecks`, in both schemes, and
/// `onFill` is espresso ink rather than white: dark ink on a soft fill is the
/// coffee-and-strawberry direction, and it is what lets the fill stay light.
///
/// This is interface personalisation only. It is deliberately unrelated to the
/// user's style data, and carries no meaning in recommendations.
public enum LumiiAccent: String, Sendable, Hashable, CaseIterable, Identifiable, Codable {
    case strawberry
    case terracotta
    case apricot
    case sage
    case periwinkle
    case lilac
    case eucalyptus
    case stone

    public var id: String { rawValue }

    public static let `default`: LumiiAccent = .strawberry

    /// Accent names that shipped before the palette was warmed up.
    ///
    /// A saved accent is stored by `rawValue`, and an unparsed one silently
    /// falls back to the default — so renaming a case without this would quietly
    /// reset a choice someone made. Their colour has shifted; their pick has not.
    private static let renamedFrom: [String: LumiiAccent] = [
        "ochre": .apricot,
        "olive": .sage,
        "indigo": .periwinkle,
        "plum": .lilac,
        "sea": .eucalyptus,
        "slate": .stone
    ]

    /// Reads a stored accent, honouring the pre-rename names.
    public static func stored(_ rawValue: String) -> LumiiAccent? {
        LumiiAccent(rawValue: rawValue) ?? renamedFrom[rawValue]
    }

    public var displayName: String {
        switch self {
        case .strawberry: "strawberry"
        case .terracotta: "terracotta"
        case .apricot: "apricot"
        case .sage: "sage"
        case .periwinkle: "periwinkle"
        case .lilac: "lilac"
        case .eucalyptus: "eucalyptus"
        case .stone: "stone"
        }
    }

    /// A short, non-precious description for the settings row and VoiceOver.
    public var accessibilityDescription: String {
        switch self {
        case .strawberry: "soft strawberry pink, the lumii default"
        case .terracotta: "warm terracotta"
        case .apricot: "golden apricot"
        case .sage: "soft sage green"
        case .periwinkle: "gentle periwinkle blue"
        case .lilac: "dusty lilac"
        case .eucalyptus: "cool eucalyptus green"
        case .stone: "warm neutral stone"
        }
    }

    public struct Palette: Sendable, Hashable {
        /// The accent as a **surface**: buttons, the send circle, selected chips.
        /// Held to 3:1 against every ground so its edge is always perceivable.
        public let fill: LumiiColorToken
        /// The accent as **text or a glyph**. Held to 4.5:1 against every ground
        /// and against the accent wash. Never used as a background.
        public let ink: LumiiColorToken
        /// Text and icons drawn *on* `fill`. Espresso, not white.
        public let onFill: LumiiColorToken

        /// A quiet accent wash for chips, selection and soft fills.
        /// Blended from the fill so it stays in the same paper family.
        public var wash: LumiiColorToken {
            fill.blended(with: LumiiPalette.ground, lightAmount: 0.93, darkAmount: 0.80)
        }

        /// A visible but unobtrusive accent border.
        public var edge: LumiiColorToken {
            fill.blended(with: LumiiPalette.ground, lightAmount: 0.52, darkAmount: 0.45)
        }
    }

    public var palette: Palette {
        switch self {
        case .strawberry:
            Palette(
                fill: LumiiColorToken(light: "#E2677F", dark: "#E5A4B1"),
                ink: LumiiColorToken(light: "#C13355", dark: "#E68DA0"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        case .terracotta:
            Palette(
                fill: LumiiColorToken(light: "#D17751", dark: "#DAAB98"),
                ink: LumiiColorToken(light: "#A94F2B", dark: "#D59277"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        case .apricot:
            Palette(
                fill: LumiiColorToken(light: "#C0822D", dark: "#D4B07E"),
                ink: LumiiColorToken(light: "#96651F", dark: "#CD9A55"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        case .sage:
            Palette(
                fill: LumiiColorToken(light: "#82965F", dark: "#AFBA9B"),
                ink: LumiiColorToken(light: "#63744A", dark: "#98A87C"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        case .periwinkle:
            Palette(
                fill: LumiiColorToken(light: "#748EC7", dark: "#A7B6D5"),
                ink: LumiiColorToken(light: "#4E6B99", dark: "#94A7CE"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        case .lilac:
            Palette(
                fill: LumiiColorToken(light: "#B47BB5", dark: "#CAACCB"),
                ink: LumiiColorToken(light: "#875A88", dark: "#BF98C0"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        case .eucalyptus:
            Palette(
                fill: LumiiColorToken(light: "#579B90", dark: "#96BDB7"),
                ink: LumiiColorToken(light: "#3B736B", dark: "#7FB0A8"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        case .stone:
            Palette(
                fill: LumiiColorToken(light: "#978D85", dark: "#BAB5B0"),
                ink: LumiiColorToken(light: "#736A62", dark: "#ABA49E"),
                onFill: LumiiColorToken(light: "#34201F", dark: "#2A1418")
            )
        }
    }

    /// Swatch colour for the picker, resolved live for the current appearance.
    public var swatch: Color { palette.fill.color }
}
