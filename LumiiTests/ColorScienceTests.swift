import XCTest
@testable import Lumii

/// Colour maths, checked without a single photograph.
final class ColorScienceTests: XCTestCase {

    private let samples = [
        "000000", "ffffff", "808080", "1f2a44", "c08081",
        "9caf88", "c19a6b", "e8dcc0", "c8102e", "2a5db0"
    ]

    // MARK: - Round trips

    func testRGBSurvivesARoundTripThroughLab() throws {
        for hex in samples {
            let original = try XCTUnwrap(RGBColor(hex: hex))
            let recovered = ColorScience.rgb(from: ColorScience.lab(from: original))

            // 1e-6 is not slack: the published sRGB matrices are quoted to
            // seven places and are not exact inverses of one another, so a
            // round trip cannot do better. It is four thousandths of one 8-bit
            // step — far below anything a screen or an eye can resolve.
            XCTAssertEqual(recovered.red, original.red, accuracy: 1e-6, hex)
            XCTAssertEqual(recovered.green, original.green, accuracy: 1e-6, hex)
            XCTAssertEqual(recovered.blue, original.blue, accuracy: 1e-6, hex)
            XCTAssertEqual(recovered.hex, hex)
        }
    }

    func testLabSurvivesARoundTripThroughRGB() {
        for lab in [
            LabColor(lightness: 0, a: 0, b: 0),
            LabColor(lightness: 100, a: 0, b: 0),
            LabColor(lightness: 53.6, a: 0, b: 0),
            LabColor(lightness: 42.1, a: 18.4, b: -9.2),
            LabColor(lightness: 72.5, a: -12.0, b: 24.3)
        ] {
            let recovered = ColorScience.lab(from: ColorScience.rgb(from: lab))
            XCTAssertEqual(recovered.lightness, lab.lightness, accuracy: 1e-4)
            XCTAssertEqual(recovered.a, lab.a, accuracy: 1e-4)
            XCTAssertEqual(recovered.b, lab.b, accuracy: 1e-4)
        }
    }

    func testBlackAndWhiteLandWhereTheyShould() {
        let black = ColorScience.lab(from: RGBColor(red: 0, green: 0, blue: 0))
        let white = ColorScience.lab(from: RGBColor(red: 1, green: 1, blue: 1))

        XCTAssertEqual(black.lightness, 0, accuracy: 1e-9)
        XCTAssertEqual(white.lightness, 100, accuracy: 1e-4)
        XCTAssertEqual(black.chroma, 0, accuracy: 1e-9)
        // Not exactly zero, for the same seven-digit-matrix reason: a hundredth
        // of a chroma unit is a fiftieth of a just-noticeable difference.
        XCTAssertLessThan(white.chroma, 0.05)
        XCTAssertEqual(RGBColor(red: 0, green: 0, blue: 0).relativeLuminance, 0, accuracy: 1e-12)
        XCTAssertEqual(RGBColor(red: 1, green: 1, blue: 1).relativeLuminance, 1, accuracy: 1e-6)
    }

    func testAGreyHasNoHueRatherThanAnArbitraryOne() {
        // An exact neutral reports no hue, because grey has none.
        XCTAssertEqual(LabColor(lightness: 50, a: 0, b: 0).hueDegrees, 0)

        // A measured grey carries a whisper of chroma from the conversion
        // matrices. Its hue angle is then arbitrary — which is exactly why
        // nothing downstream reads a hue without checking chroma first.
        let grey = ColorScience.lab(from: RGBColor(hex: "808080")!)
        XCTAssertLessThan(grey.chroma, 0.01)
        XCTAssertEqual(ColorNaming.intensity(for: grey), .neutral)
    }

    // MARK: - Difference

    func testIdenticalColoursHaveZeroDifference() {
        let navy = ColorScience.lab(from: RGBColor(hex: "1f2a44")!)
        XCTAssertEqual(ColorScience.deltaE(navy, navy), 0, accuracy: 1e-12)
        XCTAssertEqual(ColorScience.deltaE2000(navy, navy), 0, accuracy: 1e-12)
        XCTAssertTrue(ColorScience.areIndistinguishable(navy, navy))
    }

    func testAJustNoticeableDifferenceSitsNearTwo() {
        let base = LabColor(lightness: 50, a: 20, b: 30)
        let barelyDifferent = LabColor(lightness: 50, a: 21.5, b: 31.3)

        let difference = ColorScience.deltaE(base, barelyDifferent)
        XCTAssertGreaterThan(difference, 1)
        XCTAssertLessThan(difference, 3)
        XCTAssertTrue(
            ColorScience.areIndistinguishable(base, barelyDifferent),
            "A difference this small is at the edge of what a person can see side by side"
        )
    }

    func testClearlyDifferentColoursAreWellPastTen() {
        let navy = ColorScience.lab(from: RGBColor(hex: "1f2a44")!)
        let camel = ColorScience.lab(from: RGBColor(hex: "c19a6b")!)
        let sage = ColorScience.lab(from: RGBColor(hex: "9caf88")!)

        XCTAssertGreaterThan(ColorScience.deltaE(navy, camel), 10)
        XCTAssertGreaterThan(ColorScience.deltaE(navy, sage), 10)
        XCTAssertGreaterThan(ColorScience.deltaE(camel, sage), 10)
        XCTAssertFalse(ColorScience.areIndistinguishable(navy, camel))
    }

    func testDeltaEGrowsWithDistance() {
        let base = LabColor(lightness: 50, a: 0, b: 0)
        let near = LabColor(lightness: 52, a: 0, b: 0)
        let far = LabColor(lightness: 70, a: 0, b: 0)

        XCTAssertLessThan(ColorScience.deltaE(base, near), ColorScience.deltaE(base, far))
        XCTAssertEqual(ColorScience.deltaE(base, far), 20, accuracy: 1e-9)
    }

    func testCIEDE2000AgreesOnIdentityAndOrder() {
        let dustyRose = ColorScience.lab(from: RGBColor(hex: "c08081")!)
        let blush = ColorScience.lab(from: RGBColor(hex: "e8b4b8")!)
        let navy = ColorScience.lab(from: RGBColor(hex: "1f2a44")!)

        XCTAssertLessThan(
            ColorScience.deltaE2000(dustyRose, blush),
            ColorScience.deltaE2000(dustyRose, navy)
        )
    }

    // MARK: - Why Lumii never averages

    func testAveragingNavyAndWhiteProducesAColourThatIsNeither() throws {
        let navy = try XCTUnwrap(RGBColor(hex: "1f2a44"))
        let white = try XCTUnwrap(RGBColor(hex: "ffffff"))
        let average = RGBColor(
            red: (navy.red + white.red) / 2,
            green: (navy.green + white.green) / 2,
            blue: (navy.blue + white.blue) / 2
        )

        let averageLab = ColorScience.lab(from: average)
        XCTAssertGreaterThan(ColorScience.deltaE(averageLab, ColorScience.lab(from: navy)), 30)
        XCTAssertGreaterThan(ColorScience.deltaE(averageLab, ColorScience.lab(from: white)), 30)
        XCTAssertNotEqual(ColorNaming.name(for: averageLab).family, .blue)
    }

    // MARK: - Hex

    func testHexParsingAcceptsWhatPeopleActuallyType() {
        XCTAssertEqual(RGBColor(hex: "#C08081"), RGBColor(hex: "c08081"))
        XCTAssertEqual(RGBColor(hex: "  c08081 "), RGBColor(hex: "c08081"))
        XCTAssertNil(RGBColor(hex: "c0808"))
        XCTAssertNil(RGBColor(hex: "not a colour"))
        XCTAssertNil(RGBColor(hex: ""))
    }

    func testOutOfGamutColoursAreReportedRatherThanSilentlyClamped() {
        let impossible = ColorScience.rgb(from: LabColor(lightness: 90, a: 80, b: -60))
        XCTAssertFalse(impossible.isInGamut)
        XCTAssertTrue(impossible.clampedToGamut.isInGamut)
    }
}
