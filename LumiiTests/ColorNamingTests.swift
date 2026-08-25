import XCTest
@testable import Lumii

/// Naming is where colour maths becomes something a person can read, so the
/// distinctions the product promises have to survive here specifically.
final class ColorNamingTests: XCTestCase {

    private func reading(_ hex: String) -> ColorNameReading {
        ColorNaming.name(for: RGBColor(hex: hex)!)
    }

    // MARK: - The distinction the product docs ask for by name

    func testDustyRoseIsNotJustCalledPink() {
        let dustyRose = reading("c08081")
        let pink = reading("ffc0cb")

        XCTAssertEqual(dustyRose.name, "dusty rose")
        XCTAssertEqual(pink.name, "pink")
        XCTAssertEqual(dustyRose.family, .pink, "It is still findable under 'show me everything pink'")
        XCTAssertEqual(pink.family, .pink)
        XCTAssertEqual(dustyRose.intensity, .muted, "Dusty is a chroma claim, and this is the axis that carries it")
        XCTAssertNotEqual(pink.intensity, .muted)
        XCTAssertTrue(dustyRose.isCloseMatch)
    }

    func testTheMutedAndCleanVersionsOfOneHueAreToldApart() {
        let ladder: [ColorIntensity] = [.neutral, .muted, .moderate, .vivid]
        let base = ColorScience.lab(from: RGBColor(hex: "c8102e")!)
        let dusty = LCHColor(lightness: base.lightness, chroma: base.chroma * 0.25, hueDegrees: base.lch.hueDegrees).lab

        let baseRank = try? XCTUnwrap(ladder.firstIndex(of: ColorNaming.intensity(for: base)))
        let dustyRank = try? XCTUnwrap(ladder.firstIndex(of: ColorNaming.intensity(for: dusty)))

        XCTAssertEqual(ColorNaming.intensity(for: dusty), .muted)
        XCTAssertGreaterThan(baseRank ?? 0, dustyRank ?? 0, "Taking three quarters of the chroma out must read as softer")
        XCTAssertNotEqual(ColorNaming.name(for: base).name, ColorNaming.name(for: dusty).name)
    }

    func testAPrimaryRedReadsAsVivid() {
        XCTAssertEqual(ColorNaming.intensity(for: ColorScience.lab(from: RGBColor(hex: "ff0000")!)), .vivid)
    }

    // MARK: - Wardrobe words

    func testWardrobeColoursGetWardrobeNames() {
        XCTAssertEqual(reading("1f2a44").name, "navy")
        XCTAssertEqual(reading("9caf88").name, "sage")
        XCTAssertEqual(reading("c19a6b").name, "camel")
        XCTAssertEqual(reading("d9cfbb").name, "oatmeal")
        XCTAssertEqual(reading("000000").name, "black")
        XCTAssertEqual(reading("ffffff").name, "white")
    }

    func testNavyReadsAsADarkBlueNotABlackOne() {
        let navy = reading("1f2a44")
        XCTAssertEqual(navy.family, .blue)
        XCTAssertTrue([ColorValue.veryDark, .dark].contains(navy.value))
        XCTAssertEqual(navy.qualifiedFamilyPhrase.isEmpty, false)
    }

    func testNeutralsAreCalledNeutralRatherThanGivenAHue() {
        for hex in ["000000", "808080", "ffffff", "d8d8d8"] {
            XCTAssertEqual(ColorNaming.intensity(for: ColorScience.lab(from: RGBColor(hex: hex)!)), .neutral, hex)
        }
        XCTAssertEqual(reading("808080").qualifiedFamilyPhrase, "a medium neutral")
    }

    func testLightnessBucketsRunInOrder() {
        let ordered = ["000000", "36393b", "808080", "c0c0c0", "ffffff"]
            .map { ColorNaming.value(for: ColorScience.lab(from: RGBColor(hex: $0)!)) }

        XCTAssertEqual(ordered, [.veryDark, .dark, .medium, .light, .veryLight])
    }

    // MARK: - Honesty

    func testEveryReferenceNamesItself() {
        for reference in ColorNaming.references {
            let named = ColorNaming.name(for: reference.lab)
            XCTAssertEqual(named.distanceToReference, 0, accuracy: 1e-6, reference.name)
            XCTAssertEqual(named.referenceHex, reference.hex, reference.name)
        }
    }

    func testAColourFarFromEveryReferenceSaysSo() {
        // Electric cyan is not a word anyone uses about a jumper, so the
        // vocabulary has no close match — and the reading admits the distance
        // rather than asserting the nearest name as though it fit.
        let electric = reading("00ffff")
        XCTAssertFalse(electric.isCloseMatch)
        XCTAssertGreaterThan(electric.distanceToReference, 12)
        XCTAssertFalse(electric.name.isEmpty)
    }

    func testTheDomainColourCarriesTheMeasuredHexNotTheReferenceOne() {
        let measured = ColorScience.lab(from: RGBColor(hex: "c58486")!)
        let color = ColorNaming.garmentColor(for: measured, isDominant: true)

        XCTAssertEqual(color.name, "dusty rose")
        XCTAssertEqual(color.hex, "c58486", "The swatch shown must be the colour measured, not the one it was named after")
        XCTAssertTrue(color.isDominant)
    }
}
