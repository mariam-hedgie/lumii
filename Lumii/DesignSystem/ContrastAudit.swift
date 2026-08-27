import Foundation

// MARK: - Colour value type

/// A plain sRGB colour value. Deliberately framework-neutral and pure so the
/// contrast maths below can be unit-tested without SwiftUI or UIKit.
public struct LumiiRGB: Sendable, Hashable {
    public let red: Double
    public let green: Double
    public let blue: Double

    /// Components are 0...1 sRGB values.
    public init(red: Double, green: Double, blue: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
    }

    /// Accepts `"#RRGGBB"` or `"RRGGBB"`. Invalid input resolves to mid grey
    /// rather than crashing: a design token must never take the app down.
    public init(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            self.init(red: 0.5, green: 0.5, blue: 0.5)
            return
        }
        self.init(
            red: Double((value & 0xFF0000) >> 16) / 255.0,
            green: Double((value & 0x00FF00) >> 8) / 255.0,
            blue: Double(value & 0x0000FF) / 255.0
        )
    }

    public var hexString: String {
        String(
            format: "#%02X%02X%02X",
            Int((red * 255).rounded()),
            Int((green * 255).rounded()),
            Int((blue * 255).rounded())
        )
    }
}

// MARK: - WCAG contrast

/// Pure WCAG 2.1 contrast maths plus the audit of Lumii's own palette.
///
/// This is the only place contrast is computed, so nothing can quote a ratio
/// that disagrees with the audited truth. `DesignSystemContrastTests` is what
/// reads it now — an in-app gallery used to, and was deleted once
/// `product-decisions.md` ruled out a design-system surface in Settings.
public enum ContrastAudit {

    /// WCAG 2.1 relative luminance of an sRGB colour.
    /// https://www.w3.org/TR/WCAG21/#dfn-relative-luminance
    public static func relativeLuminance(of colour: LumiiRGB) -> Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.03928
                ? channel / 12.92
                : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(colour.red)
            + 0.7152 * linear(colour.green)
            + 0.0722 * linear(colour.blue)
    }

    /// WCAG 2.1 contrast ratio. Always >= 1, order of arguments does not matter.
    public static func contrastRatio(_ a: LumiiRGB, _ b: LumiiRGB) -> Double {
        let la = relativeLuminance(of: a)
        let lb = relativeLuminance(of: b)
        let lighter = max(la, lb)
        let darker = min(la, lb)
        return (lighter + 0.05) / (darker + 0.05)
    }

    // MARK: Requirement levels

    public enum Requirement: Sendable, Hashable, CaseIterable {
        /// AA for body-size text.
        case normalText
        /// AA for text at 18pt+ regular / 14pt+ bold.
        case largeText
        /// AA for icons, borders and other non-text meaning-carrying elements.
        case nonText
        /// Decorative only — recorded for transparency, never asserted.
        case decorative

        public var minimumRatio: Double {
            switch self {
            case .normalText: 4.5
            case .largeText: 3.0
            case .nonText: 3.0
            case .decorative: 1.0
            }
        }

        public var label: String {
            switch self {
            case .normalText: "AA text"
            case .largeText: "AA large"
            case .nonText: "AA non-text"
            case .decorative: "decorative"
            }
        }
    }

    // MARK: One audited pairing

    public struct Check: Sendable, Hashable, Identifiable {
        public let id: String
        public let foregroundName: String
        public let backgroundName: String
        public let foreground: LumiiRGB
        public let background: LumiiRGB
        public let requirement: Requirement
        public let scheme: LumiiScheme

        public init(
            foregroundName: String,
            backgroundName: String,
            foreground: LumiiRGB,
            background: LumiiRGB,
            requirement: Requirement,
            scheme: LumiiScheme
        ) {
            self.id = "\(scheme.rawValue).\(foregroundName)-on-\(backgroundName)"
            self.foregroundName = foregroundName
            self.backgroundName = backgroundName
            self.foreground = foreground
            self.background = background
            self.requirement = requirement
            self.scheme = scheme
        }

        public var ratio: Double { ContrastAudit.contrastRatio(foreground, background) }
        public var passes: Bool { ratio >= requirement.minimumRatio }
        /// e.g. `"5.02:1"`.
        public var formattedRatio: String { String(format: "%.2f:1", ratio) }
    }

    // MARK: The audit

    /// Every text/ground pairing Lumii actually ships, in both schemes.
    /// `DesignSystemContrastTests` asserts that all of these pass.
    public static var allChecks: [Check] {
        textChecks + stateChecks + accentChecks + chipChecks
    }

    private static func grounds(for scheme: LumiiScheme) -> [(String, LumiiRGB)] {
        [
            ("ground", LumiiPalette.ground.value(for: scheme)),
            ("surface", LumiiPalette.surface.value(for: scheme)),
            ("raised", LumiiPalette.raised.value(for: scheme))
        ]
    }

    private static var textChecks: [Check] {
        LumiiScheme.allCases.flatMap { scheme in
            let foregrounds: [(String, LumiiRGB, Requirement)] = [
                ("textPrimary", LumiiPalette.textPrimary.value(for: scheme), .normalText),
                ("textSecondary", LumiiPalette.textSecondary.value(for: scheme), .normalText),
                ("textTertiary", LumiiPalette.textTertiary.value(for: scheme), .normalText)
            ]
            return grounds(for: scheme).flatMap { groundName, ground in
                foregrounds.map { name, colour, requirement in
                    Check(
                        foregroundName: name,
                        backgroundName: groundName,
                        foreground: colour,
                        background: ground,
                        requirement: requirement,
                        scheme: scheme
                    )
                }
            }
        }
    }

    private static var stateChecks: [Check] {
        LumiiScheme.allCases.flatMap { scheme -> [Check] in
            let ground = LumiiPalette.ground.value(for: scheme)
            let raised = LumiiPalette.raised.value(for: scheme)
            let states: [(String, LumiiRGB)] = [
                ("success", LumiiPalette.success.value(for: scheme)),
                ("caution", LumiiPalette.caution.value(for: scheme)),
                ("unknown", LumiiPalette.unknown.value(for: scheme))
            ]
            return states.flatMap { name, colour in
                [
                    Check(
                        foregroundName: name,
                        backgroundName: "ground",
                        foreground: colour,
                        background: ground,
                        requirement: .normalText,
                        scheme: scheme
                    ),
                    Check(
                        foregroundName: name,
                        backgroundName: "raised",
                        foreground: colour,
                        background: raised,
                        requirement: .normalText,
                        scheme: scheme
                    )
                ]
            }
        }
    }

    /// Every curated accent, in both schemes, on all three grounds.
    ///
    /// Each accent contributes three kinds of check, because it does three jobs:
    ///
    /// - `accentInk` as **text** on each ground — `.normalText`, 4.5:1. This is
    ///   the requirement that used to sit on the single accent token, and it has
    ///   not moved; it now sits on the token that actually carries text.
    /// - `accentFill` as a **surface** on each ground — `.nonText`, 3:1, per
    ///   WCAG 1.4.11. A filled control has to be perceivable against the page;
    ///   it does not have to be readable, because nothing is read *off* it.
    /// - `onFill` as text **on** that fill — `.normalText`, 4.5:1.
    ///
    /// So an accent is audited more thoroughly than before, not less.
    private static var accentChecks: [Check] {
        LumiiAccent.allCases.flatMap { accent in
            LumiiScheme.allCases.flatMap { scheme -> [Check] in
                let fill = accent.palette.fill.value(for: scheme)
                let ink = accent.palette.ink.value(for: scheme)
                let onFill = accent.palette.onFill.value(for: scheme)

                let inkOnGrounds = grounds(for: scheme).map { groundName, ground in
                    Check(
                        foregroundName: "accentInk.\(accent.rawValue)",
                        backgroundName: groundName,
                        foreground: ink,
                        background: ground,
                        requirement: .normalText,
                        scheme: scheme
                    )
                }
                let fillOnGrounds = grounds(for: scheme).map { groundName, ground in
                    Check(
                        foregroundName: "accentFill.\(accent.rawValue)",
                        backgroundName: groundName,
                        foreground: fill,
                        background: ground,
                        requirement: .nonText,
                        scheme: scheme
                    )
                }
                let onFillCheck = Check(
                    foregroundName: "onFill.\(accent.rawValue)",
                    backgroundName: "accentFill.\(accent.rawValue)",
                    foreground: onFill,
                    background: fill,
                    requirement: .normalText,
                    scheme: scheme
                )
                return inkOnGrounds + fillOnGrounds + [onFillCheck]
            }
        }
    }

    /// Chips and washes: a state colour printed on its own soft wash, and ink
    /// on the accent wash (the pressed secondary button, selected chips).
    private static var chipChecks: [Check] {
        LumiiScheme.allCases.flatMap { scheme -> [Check] in
            let stateTokens: [(String, LumiiColorToken)] = [
                ("success", LumiiPalette.success),
                ("caution", LumiiPalette.caution),
                ("unknown", LumiiPalette.unknown)
            ]
            let stateOnWash = stateTokens.map { name, token in
                Check(
                    foregroundName: name,
                    backgroundName: "\(name)Wash",
                    foreground: token.value(for: scheme),
                    background: LumiiPalette.wash(of: token).value(for: scheme),
                    requirement: .normalText,
                    scheme: scheme
                )
            }
            let accentWashChecks = LumiiAccent.allCases.flatMap { accent -> [Check] in
                let wash = accent.palette.wash.value(for: scheme)
                return [
                    Check(
                        foregroundName: "accentInk.\(accent.rawValue)",
                        backgroundName: "accentWash.\(accent.rawValue)",
                        foreground: accent.palette.ink.value(for: scheme),
                        background: wash,
                        requirement: .normalText,
                        scheme: scheme
                    ),
                    Check(
                        foregroundName: "textPrimary",
                        backgroundName: "accentWash.\(accent.rawValue)",
                        foreground: LumiiPalette.textPrimary.value(for: scheme),
                        background: wash,
                        requirement: .normalText,
                        scheme: scheme
                    )
                ]
            }
            return stateOnWash + accentWashChecks
        }
    }

    /// Checks that do not meet their stated requirement. Should always be empty.
    public static var failures: [Check] { allChecks.filter { !$0.passes } }
}
