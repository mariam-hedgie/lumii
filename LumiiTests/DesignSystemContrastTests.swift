import XCTest
import SwiftUI
@testable import Lumii

final class DesignSystemContrastTests: XCTestCase {

    // MARK: The maths itself

    func testContrastRatioOfBlackOnWhiteIsTwentyOne() {
        let ratio = ContrastAudit.contrastRatio(LumiiRGB(hex: "#000000"), LumiiRGB(hex: "#FFFFFF"))
        XCTAssertEqual(ratio, 21.0, accuracy: 0.001)
    }

    func testContrastRatioOfAColourWithItselfIsOne() {
        let ratio = ContrastAudit.contrastRatio(LumiiRGB(hex: "#A44E36"), LumiiRGB(hex: "#A44E36"))
        XCTAssertEqual(ratio, 1.0, accuracy: 0.0001)
    }

    func testContrastRatioIsSymmetric() {
        let a = LumiiRGB(hex: "#221C16")
        let b = LumiiRGB(hex: "#F6F1E9")
        XCTAssertEqual(ContrastAudit.contrastRatio(a, b), ContrastAudit.contrastRatio(b, a), accuracy: 0.0001)
    }

    /// Mid grey #777777 has a documented WCAG ratio of about 4.48:1 on white —
    /// a known reference point that would catch a wrong gamma curve.
    func testMidGreyOnWhiteMatchesTheKnownWCAGValue() {
        let ratio = ContrastAudit.contrastRatio(LumiiRGB(hex: "#777777"), LumiiRGB(hex: "#FFFFFF"))
        XCTAssertEqual(ratio, 4.48, accuracy: 0.02)
    }

    func testRelativeLuminanceEndpoints() {
        XCTAssertEqual(ContrastAudit.relativeLuminance(of: LumiiRGB(hex: "#000000")), 0.0, accuracy: 0.0001)
        XCTAssertEqual(ContrastAudit.relativeLuminance(of: LumiiRGB(hex: "#FFFFFF")), 1.0, accuracy: 0.0001)
    }

    func testHexParsingRoundTrips() {
        XCTAssertEqual(LumiiRGB(hex: "#A44E36").hexString, "#A44E36")
        XCTAssertEqual(LumiiRGB(hex: "A44E36").hexString, "#A44E36")
    }

    func testMalformedHexResolvesToMidGreyRatherThanCrashing() {
        XCTAssertEqual(LumiiRGB(hex: "not a colour").hexString, "#808080")
    }

    func testBlendMovesBetweenEndpoints() {
        let black = LumiiRGB(hex: "#000000")
        let white = LumiiRGB(hex: "#FFFFFF")
        XCTAssertEqual(black.blended(with: white, amount: 0).hexString, "#000000")
        XCTAssertEqual(black.blended(with: white, amount: 1).hexString, "#FFFFFF")
        XCTAssertEqual(black.blended(with: white, amount: 0.5).hexString, "#808080")
    }

    // MARK: The shipped palette

    func testEveryShippedPairingMeetsItsContrastRequirement() {
        let failures = ContrastAudit.failures
        let report = failures
            .map { "\($0.scheme.rawValue): \($0.foregroundName) on \($0.backgroundName) = \($0.formattedRatio), needs \($0.requirement.minimumRatio):1" }
            .joined(separator: "\n")
        XCTAssertTrue(failures.isEmpty, "Contrast failures:\n\(report)")
    }

    func testAuditCoversBothSchemes() {
        let schemes = Set(ContrastAudit.allChecks.map(\.scheme))
        XCTAssertEqual(schemes, Set(LumiiScheme.allCases))
    }

    func testAuditCoversEveryAccent() {
        for accent in LumiiAccent.allCases {
            let covered = ContrastAudit.allChecks.contains { $0.foregroundName.contains(accent.rawValue) }
            XCTAssertTrue(covered, "\(accent.rawValue) is not covered by the contrast audit")
        }
    }

    func testBodyTextClearsAAOnEveryGroundInBothSchemes() {
        for scheme in LumiiScheme.allCases {
            let ink = LumiiPalette.textPrimary.value(for: scheme)
            for ground in [LumiiPalette.ground, LumiiPalette.surface, LumiiPalette.raised] {
                let ratio = ContrastAudit.contrastRatio(ink, ground.value(for: scheme))
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "Primary ink fails on a \(scheme.rawValue) ground: \(ratio)")
            }
        }
    }

    /// The tertiary ink is the weakest text token Lumii ships, and it is still
    /// used for real information (provenance lines), so it must clear AA — not
    /// the large-text exemption.
    func testTertiaryInkIsStillAAAtBodySize() {
        for scheme in LumiiScheme.allCases {
            let ratio = ContrastAudit.contrastRatio(
                LumiiPalette.textTertiary.value(for: scheme),
                LumiiPalette.ground.value(for: scheme)
            )
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "textTertiary is too quiet in \(scheme.rawValue): \(ratio)")
        }
    }

    /// Uncertainty must be visually distinct from both the accent and the other
    /// states, or "unknown" reads as "warning" or as a normal accented value.
    func testUnknownIsDistinguishableFromTheDefaultAccentAndOtherStates() {
        for scheme in LumiiScheme.allCases {
            let unknown = LumiiPalette.unknown.value(for: scheme)
            let others = [
                LumiiPalette.success.value(for: scheme),
                LumiiPalette.caution.value(for: scheme),
                LumiiAccent.default.palette.ink.value(for: scheme)
            ]
            for other in others {
                let distance = colourDistance(unknown, other)
                XCTAssertGreaterThan(distance, 0.18, "unknown is too close to another state colour in \(scheme.rawValue)")
            }
        }
    }

    /// Offering eight accents and three state colours means some pairs collide
    /// by hue, and no palette can fix that: an apricot accent sits near caution
    /// amber, a eucalyptus accent near success green, and the cool accents near
    /// the "unknown" slate. Measured, so the collision is a known fact rather
    /// than a surprise.
    ///
    /// This is why the test below matters. Lumii resolves it the way WCAG 1.4.1
    /// requires — meaning never rides on colour alone — not by hunting for eight
    /// hues that clear three states in two schemes.
    func testAccentAndStateCollisionsAreKnownAndBounded() {
        var collisions: [String] = []
        for accent in LumiiAccent.allCases {
            for scheme in LumiiScheme.allCases {
                let ink = accent.palette.ink.value(for: scheme)
                let states: [(String, LumiiColorToken)] = [
                    ("success", LumiiPalette.success),
                    ("caution", LumiiPalette.caution),
                    ("unknown", LumiiPalette.unknown)
                ]
                for (name, state) in states where colourDistance(ink, state.value(for: scheme)) <= 0.18 {
                    collisions.append("\(accent.rawValue)/\(name)/\(scheme.rawValue)")
                }
            }
        }
        // The default accent must never be one of them — see the test above.
        XCTAssertFalse(
            collisions.contains { $0.hasPrefix("\(LumiiAccent.default.rawValue)/") },
            "the default accent collides with a state colour: \(collisions)"
        )
        // A ceiling, so a future palette change cannot quietly make this worse.
        XCTAssertLessThanOrEqual(
            collisions.count, 12,
            "more accent/state hue collisions than the palette has accepted: \(collisions)"
        )
    }

    /// Uncertainty is never carried by colour alone, so a user on a cool accent
    /// can still tell "Lumii is not sure" from "Lumii is using your accent".
    func testUncertaintyIsCarriedByWordAndSymbolNotOnlyColour() {
        let names = LumiiConfidence.allCases.map(\.displayName)
        let symbols = LumiiConfidence.allCases.map(\.symbolName)

        XCTAssertEqual(Set(names).count, LumiiConfidence.allCases.count, "each confidence needs its own word")
        XCTAssertEqual(Set(symbols).count, LumiiConfidence.allCases.count, "each confidence needs its own symbol")
        XCTAssertFalse(LumiiConfidence.unknown.displayName.isEmpty)
        XCTAssertFalse(LumiiConfidence.unknown.symbolName.isEmpty)
    }

    func testDarkSchemeIsWarmCharcoalNotInvertedLight() {
        let darkGround = LumiiPalette.ground.dark
        // Warm: red channel above blue.
        XCTAssertGreaterThan(darkGround.red, darkGround.blue)
        // Charcoal, not black.
        XCTAssertGreaterThan(ContrastAudit.relativeLuminance(of: darkGround), 0.0)
        // Not a mechanical inversion of the light ground.
        let inverted = LumiiRGB(
            red: 1 - LumiiPalette.ground.light.red,
            green: 1 - LumiiPalette.ground.light.green,
            blue: 1 - LumiiPalette.ground.light.blue
        )
        XCTAssertGreaterThan(colourDistance(darkGround, inverted), 0.02)
    }

    func testInkIsWarmAndNeverPureBlackOrPureWhite() {
        XCTAssertNotEqual(LumiiPalette.textPrimary.light.hexString, "#000000")
        XCTAssertNotEqual(LumiiPalette.textPrimary.dark.hexString, "#FFFFFF")
        XCTAssertGreaterThan(LumiiPalette.textPrimary.light.red, LumiiPalette.textPrimary.light.blue)
        XCTAssertGreaterThan(LumiiPalette.textPrimary.dark.red, LumiiPalette.textPrimary.dark.blue)
    }

    func testDefaultAccentIsStrawberry() {
        XCTAssertEqual(LumiiAccent.default, .strawberry)
    }

    private func colourDistance(_ a: LumiiRGB, _ b: LumiiRGB) -> Double {
        let dr = a.red - b.red
        let dg = a.green - b.green
        let db = a.blue - b.blue
        return (dr * dr + dg * dg + db * db).squareRoot()
    }
}

// MARK: - Preference persistence

@MainActor
final class LumiiThemeControllerTests: XCTestCase {

    private func makeDefaults() -> UserDefaults {
        let suite = "lumii.tests.\(UUID().uuidString)"
        return UserDefaults(suiteName: suite)!
    }

    func testDefaultsAreSystemAppearanceAndStrawberry() {
        let controller = LumiiThemeController(defaults: makeDefaults())
        XCTAssertEqual(controller.appearance, .system)
        XCTAssertEqual(controller.accent, .strawberry)
    }

    func testChoicesPersistAcrossInstances() {
        let defaults = makeDefaults()
        let first = LumiiThemeController(defaults: defaults)
        first.appearance = .dark
        first.accent = .eucalyptus

        let second = LumiiThemeController(defaults: defaults)
        XCTAssertEqual(second.appearance, .dark)
        XCTAssertEqual(second.accent, .eucalyptus)
    }

    /// The palette was warmed up and six accents were renamed. A saved choice is
    /// stored by `rawValue`, so without a migration someone who picked "plum"
    /// would silently find themselves back on the default.
    func testAnAccentSavedUnderItsOldNameSurvivesTheRename() {
        let renamed: [String: LumiiAccent] = [
            "ochre": .apricot, "olive": .sage, "indigo": .periwinkle,
            "plum": .lilac, "sea": .eucalyptus, "slate": .stone
        ]
        for (oldName, expected) in renamed {
            let defaults = makeDefaults()
            defaults.set(oldName, forKey: LumiiThemeController.StorageKey.accent)
            XCTAssertEqual(
                LumiiThemeController(defaults: defaults).accent, expected,
                "a closet saved with the \"\(oldName)\" accent should reopen as \(expected.rawValue)"
            )
        }
    }

    func testUnrecognisedStoredValuesFallBackToDefaults() {
        let defaults = makeDefaults()
        defaults.set("chartreuse", forKey: LumiiThemeController.StorageKey.accent)
        defaults.set("sepia", forKey: LumiiThemeController.StorageKey.appearance)

        let controller = LumiiThemeController(defaults: defaults)
        XCTAssertEqual(controller.accent, .strawberry)
        XCTAssertEqual(controller.appearance, .system)
    }

    func testAppearanceMapsToTheExpectedColorScheme() {
        XCTAssertNil(LumiiAppearance.system.preferredColorScheme)
        XCTAssertEqual(LumiiAppearance.light.preferredColorScheme, .light)
        XCTAssertEqual(LumiiAppearance.dark.preferredColorScheme, .dark)
    }
}

// MARK: - Motion

final class LumiiMotionTests: XCTestCase {

    func testNoMotionTokenDelaysADecisionBeyondHalfASecond() {
        for token in LumiiMotion.allCases {
            XCTAssertLessThanOrEqual(token.duration, 0.5, "\(token.rawValue) is too slow for a rushed morning")
        }
    }

    /// This used to compare two `String(describing:)` values and assert only
    /// that they differed — true whenever the easing curve changes, and silent
    /// about both halves of its own name. It now checks both. The full Reduce
    /// Motion contract, including transitions, is in `ReduceMotionTests`.
    func testReducedMotionIsAlwaysShorterOrEqualAndNeverASpring() {
        for token in LumiiMotion.allCases {
            XCTAssertLessThanOrEqual(
                token.reducedDuration, token.duration,
                "\(token.rawValue) is not shorter or equal under Reduce Motion"
            )
            XCTAssertFalse(
                String(describing: token.reducedAnimation).lowercased().contains("spring"),
                "\(token.rawValue) keeps a spring under Reduce Motion"
            )
            XCTAssertNotEqual(
                String(describing: token.reducedAnimation),
                String(describing: token.animation),
                "\(token.rawValue) does not change under Reduce Motion"
            )
        }
    }
}

// MARK: - Type scale

final class LumiiTypeScaleTests: XCTestCase {

    func testScaleIsMonotonicFromDisplayDownToEyebrow() {
        let order: [LumiiTypeStyle] = [.display, .title, .headline, .body, .callout, .caption, .eyebrow]
        for (larger, smaller) in zip(order, order.dropFirst()) {
            XCTAssertGreaterThan(larger.baseSize, smaller.baseSize, "\(larger.rawValue) should be larger than \(smaller.rawValue)")
        }
    }

    func testEveryStyleRidesADynamicTypeRamp() {
        // A style with no text style would not scale for accessibility.
        for style in LumiiTypeStyle.allCases {
            XCTAssertTrue(Font.TextStyle.allCases.contains(style.textStyle), "\(style.rawValue) has no Dynamic Type ramp")
        }
    }

    /// Was `testEveryStyleUsesTheConfirmedRoundedFace`, which asserted the
    /// "one rounded family at every size" rule. Wave 6 superseded that rule
    /// with two chosen faces, so the test asserts the new one — and asserts
    /// more than the old one did, because it names which style gets which face
    /// rather than only that they agree.
    func testTheSerifIsConfinedToDisplayTypeAndTheSansCarriesEverythingRead() {
        let serif: Set<LumiiTypeStyle> = [.display, .title]
        for style in LumiiTypeStyle.allCases {
            let isSerif = style.face == .frauncesDisplay || style.face == .frauncesTitle
            XCTAssertEqual(
                isSerif, serif.contains(style),
                "\(style.rawValue) is set in \(style.face.displayName); the serif belongs on "
                + "display and title only, and the sans on everything a person reads"
            )
        }
    }

    func testDisplayTypeIsTrackedTightAndEyebrowIsTrackedOpen() {
        XCTAssertLessThan(LumiiTypeStyle.display.tracking, 0)
        XCTAssertGreaterThan(LumiiTypeStyle.eyebrow.tracking, 0)
    }
}
