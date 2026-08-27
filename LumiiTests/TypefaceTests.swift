import XCTest
import SwiftUI
@testable import Lumii

/// Lumii's two faces, and the promise that neither of them is load-bearing.
///
/// Wave 6 replaced `Font.system(design: .rounded)` — Apple's default friendly
/// face, which reads anonymous because every app gets it free — with **Fraunces**
/// for display and **Nunito** for text. Both are OFL, both ship in the bundle,
/// and both are registered at launch with `CTFontManagerRegisterGraphicsFont`
/// because the project generates its own `Info.plist` and therefore has no
/// `UIAppFonts` array to put them in.
///
/// The interesting assertions here are not "the font loads". They are:
///
/// - the app still works when it **doesn't** (`Intelligence is an enhancement,
///   never a dependency` applied to type);
/// - Dynamic Type still scales, which a fixed-size `Font.custom` would silently
///   break;
/// - no view names a face of its own, so the type scale stays one decision in
///   one file rather than seventeen.
@MainActor
final class TypefaceTests: XCTestCase {

    // MARK: - Registration

    func testEveryShippedFaceRegistersAndReportsItsOwnPostScriptName() {
        let registry = LumiiFontRegistry.shared
        var seen: Set<String> = []
        for face in LumiiFontFace.allCases {
            guard let name = registry.postScriptName(for: face) else {
                return XCTFail(
                    "\(face.rawValue) did not register. Its file is "
                    + "\(face.resourceName).ttf in Lumii/DesignSystem/Fonts/; a synchronized "
                    + "folder should copy it into the bundle automatically."
                )
            }
            XCTAssertFalse(name.isEmpty, "\(face.rawValue) registered under an empty name")
            XCTAssertTrue(seen.insert(name).inserted, "\(face.rawValue) collided with another face on \u{201C}\(name)\u{201D}")
        }
        XCTAssertTrue(registry.isFullyRegistered)
    }

    func testARegisteredFaceIsActuallyResolvableAsAFont() throws {
        for face in LumiiFontFace.allCases {
            let name = try XCTUnwrap(LumiiFontRegistry.shared.postScriptName(for: face))
            let resolved = UIFont(name: name, size: 17)
            XCTAssertNotNil(resolved, "\(name) registered but UIFont could not build it")
            // A name that resolves to the *system* font is the failure this
            // catches: `UIFont(name:)` returning nil is obvious, whereas a
            // silent substitution looks like success on a screenshot.
            XCTAssertNotEqual(
                resolved?.familyName, UIFont.systemFont(ofSize: 17).familyName,
                "\(name) resolved to the system face, which means it did not really register"
            )
        }
    }

    // MARK: - The scale maps onto the faces

    func testDisplayAndTitleAreTheSerifAndEverythingElseIsTheSans() {
        XCTAssertEqual(LumiiTypeStyle.display.face, .frauncesDisplay)
        XCTAssertEqual(LumiiTypeStyle.title.face, .frauncesTitle)
        XCTAssertEqual(LumiiTypeStyle.headline.face, .nunitoSemibold)
        XCTAssertEqual(LumiiTypeStyle.body.face, .nunitoRegular)
        XCTAssertEqual(LumiiTypeStyle.callout.face, .nunitoRegular)
        XCTAssertEqual(LumiiTypeStyle.caption.face, .nunitoMedium)
        XCTAssertEqual(LumiiTypeStyle.eyebrow.face, .nunitoSemibold)
    }

    func testEveryStyleResolvesToAShippedFaceWhenTheFontsAreThere() {
        for style in LumiiTypeStyle.allCases {
            XCTAssertEqual(
                style.resolution(in: .shared),
                .face(style.face, LumiiFontRegistry.shared.postScriptName(for: style.face) ?? ""),
                "\(style.rawValue) did not resolve to its shipped face"
            )
        }
    }

    func testTheSpecificationNamesTheFaceInLumiiSLowercase() {
        for style in LumiiTypeStyle.allCases {
            let specification = style.specification
            XCTAssertEqual(
                specification, specification.lowercased(),
                "the spec for \(style.rawValue) is \u{201C}\(specification)\u{201D}; lumii writes in lowercase"
            )
            XCTAssertTrue(
                specification.contains("fraunces") || specification.contains("nunito"),
                "the spec for \(style.rawValue) does not say which face it uses: \(specification)"
            )
        }
    }

    // MARK: - The fallback

    func testEveryStyleStillHasAFontWhenNothingRegistered() {
        let nothing = LumiiFontRegistry.unavailable
        XCTAssertFalse(nothing.isFullyRegistered)
        for face in LumiiFontFace.allCases {
            XCTAssertNil(nothing.postScriptName(for: face))
        }
        for style in LumiiTypeStyle.allCases {
            XCTAssertEqual(
                style.resolution(in: nothing), .roundedSystemFallback,
                "\(style.rawValue) had no fallback when its face was missing"
            )
        }
    }

    func testTheFallbackKeepsTheWeightTheStyleAskedFor() {
        // The fallback is `.system(design: .rounded)`, the face Lumii is
        // leaving behind — chosen because it is the closest thing every device
        // definitely has, not because it is good. It must still carry the
        // hierarchy: a display line cannot come back at body weight.
        XCTAssertEqual(LumiiTypeStyle.display.fallbackWeight, .semibold)
        XCTAssertEqual(LumiiTypeStyle.body.fallbackWeight, .regular)
        XCTAssertEqual(LumiiTypeStyle.caption.fallbackWeight, .medium)
    }

    func testAViewRendersUnderTheFallbackWithoutCollapsing() {
        // Not "it does not crash" — a view that renders at zero height is a
        // crash the user has to diagnose themselves.
        for style in LumiiTypeStyle.allCases {
            let size = measure(
                Text("getting dressed").lumiiFont(style, registry: .unavailable),
                at: .large
            )
            XCTAssertGreaterThan(size.height, 8, "\(style.rawValue) rendered flat under the fallback")
            XCTAssertGreaterThan(size.width, 8, "\(style.rawValue) rendered empty under the fallback")
        }
    }

    // MARK: - Dynamic Type

    func testEveryStyleGrowsWithDynamicType() {
        // The trap this exists for: `Font.custom(_:size:)` without
        // `relativeTo:` is a *fixed* size. It looks right in every screenshot
        // taken at the default setting and never grows for anybody who needs
        // it to.
        for style in LumiiTypeStyle.allCases {
            let small = measure(Text("wardrobe").lumiiFont(style), at: .large)
            let large = measure(Text("wardrobe").lumiiFont(style), at: .accessibilityExtraExtraExtraLarge)
            XCTAssertGreaterThan(
                large.height, small.height * 1.2,
                "\(style.rawValue) is \(small.height)pt at .large and \(large.height)pt at AX5 — "
                + "it is not riding the Dynamic Type ramp"
            )
        }
    }

    func testEachStyleRidesItsOwnRampRatherThanEverythingRidingBody() {
        // Why this exists, and why the obvious test was not enough.
        //
        // `testEveryStyleGrowsWithDynamicType` catches `Font.custom(_:fixedSize:)`
        // — verified by making that substitution and watching all seven styles
        // fail. It does **not** catch dropping `relativeTo:`, because
        // `Font.custom(_:size:)` is not fixed: it scales, but every style then
        // rides the *body* ramp. Everything still grows, so the obvious test
        // stays green while the type scale has quietly lost its shape.
        //
        // Apple's ramps do not grow at one rate. Large editorial type grows
        // proportionally less than small text, which is what stops a 40pt
        // display line from becoming 125pt while a 13pt caption is still
        // readable. If every ratio here is the same number, `relativeTo:` is
        // gone.
        var ratios: [LumiiTypeStyle: CGFloat] = [:]
        for style in LumiiTypeStyle.allCases {
            let small = measure(Text("wardrobe").lumiiFont(style), at: .large).height
            let large = measure(Text("wardrobe").lumiiFont(style), at: .accessibilityExtraExtraExtraLarge).height
            ratios[style] = large / small
        }
        let display = try! XCTUnwrap(ratios[.display])
        let caption = try! XCTUnwrap(ratios[.caption])
        XCTAssertLessThan(
            display, caption - 0.25,
            "display grows \(display)x and caption grows \(caption)x. They should differ: "
            + "display rides .largeTitle and caption rides .caption. Ratios this close mean "
            + "every style is on the body ramp, which is what dropping relativeTo: does."
        )
        XCTAssertEqual(
            Set(ratios.values.map { ($0 * 100).rounded() }).count > 1, true,
            "every style grew by exactly the same ratio, so none of them is on its own ramp"
        )
    }

    func testTheFallbackGrowsWithDynamicTypeToo() {
        for style in LumiiTypeStyle.allCases {
            let small = measure(Text("wardrobe").lumiiFont(style, registry: .unavailable), at: .large)
            let large = measure(
                Text("wardrobe").lumiiFont(style, registry: .unavailable),
                at: .accessibilityExtraExtraExtraLarge
            )
            XCTAssertGreaterThan(
                large.height, small.height * 1.2,
                "\(style.rawValue) does not scale when it falls back"
            )
        }
    }

    func testTheScaleStillRunsLargestToSmallest() {
        let ordered: [LumiiTypeStyle] = [.display, .title, .headline, .body, .callout, .caption]
        let heights = ordered.map { measure(Text("wardrobe").lumiiFont($0), at: .large).height }
        for (index, height) in heights.enumerated().dropFirst() {
            XCTAssertLessThanOrEqual(
                height, heights[index - 1],
                "\(ordered[index].rawValue) (\(height)pt) is not smaller than "
                + "\(ordered[index - 1].rawValue) (\(heights[index - 1])pt)"
            )
        }
        XCTAssertGreaterThan(heights[0], heights[heights.count - 1] * 2, "the scale has collapsed")
    }

    // MARK: - One place resolves a face

    func testNoViewNamesAFontOfItsOwn() throws {
        // `LumiiTypography.swift` is the only file allowed to decide what a
        // face is. Seventeen views used to call `.font(.caption)` directly,
        // which is how a design system quietly becomes a suggestion — and with
        // two custom faces it is worse than untidy: a bare `.font(.caption)`
        // renders in San Francisco next to Nunito.
        let root = try repositoryRoot()
        // The two files that are *allowed* to name a face, because between
        // them they are the type layer: the scale, and the registry that turns
        // a shipped file into something UIKit chrome can be handed.
        let allowed = ["LumiiTypography.swift", "LumiiFontRegistry.swift"]
        var offenders: [String] = []

        let sources = try XCTUnwrap(
            FileManager.default.enumerator(
                at: root.appendingPathComponent("Lumii"), includingPropertiesForKeys: nil
            )
        )
        .compactMap { $0 as? URL }
        .filter { $0.pathExtension == "swift" }

        XCTAssertGreaterThan(sources.count, 40, "the walk found almost no sources; it is not looking where it thinks")

        for file in sources where !allowed.contains(file.lastPathComponent) {
            let source = try String(contentsOf: file, encoding: .utf8)
            for (number, line) in source.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let text = line.trimmingCharacters(in: .whitespaces)
                guard !text.hasPrefix("//") else { continue }
                if text.contains(".font(") || text.contains("Font.custom") || text.contains("Font.system") {
                    offenders.append("\(file.lastPathComponent):\(number + 1)  \(text)")
                }
            }
        }

        XCTAssertEqual(
            offenders.sorted(), [],
            "these name a font instead of asking LumiiTypography for one:\n"
            + offenders.sorted().joined(separator: "\n")
        )
    }

    // MARK: - UIKit chrome

    func testTheNavigationBarSpeaksInLumiiSFacesRatherThanSanFrancisco() throws {
        // Found by looking, not by testing: the closet screenshot showed
        // "closet" set in San Francisco bold directly above a headline set in
        // Fraunces. The nav bar is UIKit, so the SwiftUI type scale never
        // reached it, and no assertion in the suite could see it.
        LumiiChrome.applyNavigationBarAppearance()
        let appearance = try XCTUnwrap(UINavigationBar.appearance().standardAppearance)

        let inline = try XCTUnwrap(appearance.titleTextAttributes[.font] as? UIFont)
        let large = try XCTUnwrap(appearance.largeTitleTextAttributes[.font] as? UIFont)
        let button = try XCTUnwrap(
            appearance.buttonAppearance.normal.titleTextAttributes[.font] as? UIFont
        )

        for (name, font) in [("inline title", inline), ("large title", large), ("bar button", button)] {
            XCTAssertNotEqual(
                font.familyName, UIFont.systemFont(ofSize: 17).familyName,
                "the \(name) is still San Francisco"
            )
        }
        XCTAssertTrue(large.familyName.lowercased().contains("fraunces"), "the large title is \(large.familyName)")
        XCTAssertTrue(inline.familyName.lowercased().contains("nunito"), "the inline title is \(inline.familyName)")
    }

    func testTheNavigationBarStillGetsAFontWhenNoFaceRegistered() {
        // Same fallback promise as the SwiftUI path. A nil font attribute here
        // would not crash; it would silently un-style the bar, which is the
        // kind of failure nobody notices until a screenshot.
        let font = LumiiFontFace.nunitoSemibold.uiFont(size: 17, relativeTo: .headline, in: .unavailable)
        XCTAssertGreaterThan(font.pointSize, 0)
        // The rounded system face, matching the SwiftUI fallback — not plain
        // San Francisco, which would be a third face rather than a fallback.
        XCTAssertEqual(font.familyName, ".AppleSystemUIFontRounded")
    }

    func testTheNavigationBarFontScalesWithDynamicType() {
        let face = LumiiFontFace.nunitoSemibold
        let standard = face.uiFont(size: 17, relativeTo: .headline)
        let scaled = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: UIFont(name: LumiiFontRegistry.shared.postScriptName(for: face) ?? "", size: 17) ?? standard,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        )
        XCTAssertGreaterThan(
            scaled.pointSize, standard.pointSize,
            "the nav bar font is \(standard.pointSize)pt at every size, so it is not on the ramp"
        )
    }

    // MARK: - Harness

    /// The size one line of text actually takes, with the window's own chrome
    /// taken back off.
    ///
    /// A root view controller in a key window inherits the simulated device's
    /// safe-area insets, which on iPhone 17 Pro add a constant ~59pt to every
    /// answer. Left in, that constant swamps the thing being measured: a 13pt
    /// caption comes back at 72pt and a 40pt display line at 103pt, so a scale
    /// that really does run 3:1 looks like it runs 1.4:1.
    private func measure(_ view: some View, at category: UIContentSizeCategory) -> CGSize {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.traitOverrides.preferredContentSizeCategory = category
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        let fitted = host.sizeThatFits(in: CGSize(width: 402, height: CGFloat.greatestFiniteMagnitude))
        let insets = host.view.safeAreaInsets
        return CGSize(
            width: fitted.width - insets.left - insets.right,
            height: fitted.height - insets.top - insets.bottom
        )
    }

    /// The checkout this test was compiled from.
    ///
    /// A source-scanning test needs the source. `#filePath` is the compiler's
    /// record of where this file was, which is the only handle a test bundle
    /// running in a simulator has on the repository. If it is gone, the test
    /// fails loudly rather than skipping: a lint that quietly opts out on the
    /// machine that matters is not a lint.
    private func repositoryRoot() throws -> URL {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // LumiiTests/
            .deletingLastPathComponent()   // repository root
        let typography = root.appendingPathComponent("Lumii/DesignSystem/LumiiTypography.swift")
        guard FileManager.default.fileExists(atPath: typography.path) else {
            struct MissingSources: Error, CustomStringConvertible {
                let path: String
                var description: String {
                    "no Lumii sources at \(path). #filePath is the compiler's record of where this "
                    + "file was when the bundle was built, so this only happens if the checkout moved "
                    + "or was deleted after building."
                }
            }
            throw MissingSources(path: root.path)
        }
        return root
    }
}
