import XCTest
@testable import Lumii

/// Capture quality, measured on planes of numbers rather than photographs.
final class CaptureQualityTests: XCTestCase {

    // MARK: - Helpers

    private func plane(width: Int = 128, height: Int = 128, value: (Int, Int) -> Double) -> LuminancePlane {
        var values = [Double](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                values[y * width + x] = value(x, y)
            }
        }
        return LuminancePlane(width: width, height: height, values: values)
    }

    private func flat(_ value: Double) -> LuminancePlane {
        plane { _, _ in value }
    }

    /// Alternating single pixels: the sharpest thing an image can contain.
    private func checkerboard(dark: Double = 70, light: Double = 180) -> LuminancePlane {
        plane { x, y in (x + y) % 2 == 0 ? light : dark }
    }

    private func stripes(width stripeWidth: Int, dark: Double = 70, light: Double = 180) -> LuminancePlane {
        plane { x, _ in (x / stripeWidth) % 2 == 0 ? light : dark }
    }

    // MARK: - Laplacian

    func testAFlatPlaneHasNoSecondDerivativeAtAll() {
        XCTAssertEqual(CaptureQualityAssessor.laplacianVariance(flat(128)), 0, accuracy: 1e-9)
    }

    func testASmoothGradientIsNearlyFlatToTheLaplacian() {
        let gradient = plane { x, _ in 20 + Double(x) }
        // The second derivative of a straight line is zero everywhere.
        XCTAssertLessThan(CaptureQualityAssessor.laplacianVariance(gradient), 1e-9)
    }

    func testBlurringCollapsesTheLaplacianVariance() {
        let sharp = SyntheticImage.stripes("2a5db0", "f2efe9", stripeWidth: 12, width: 128, height: 128)
        let blurred = sharp.blurred(radius: 4)

        let sharpVariance = CaptureQualityAssessor.laplacianVariance(sharp.luminance)
        let blurredVariance = CaptureQualityAssessor.laplacianVariance(blurred.luminance)

        XCTAssertGreaterThan(sharpVariance, blurredVariance)
        XCTAssertGreaterThan(
            sharpVariance / max(blurredVariance, 1e-9), 5,
            "Blur is the removal of high spatial frequency; the second derivative is where that shows"
        )
    }

    func testEdgeAcuityFallsWithBlurEvenWhenContrastDoesNot() {
        let sharp = SyntheticImage.stripes("2a5db0", "f2efe9", stripeWidth: 16, width: 128, height: 128)
        let blurred = sharp.blurred(radius: 4)

        let sharpReading = CaptureQualityAssessor.assess(sharp.luminance)
        let blurredReading = CaptureQualityAssessor.assess(blurred.luminance)

        // Wide stripes keep almost all their contrast through a blur, which is
        // exactly why sharpness has to be judged on how abrupt the edges are
        // rather than on how much variation there is.
        XCTAssertGreaterThan(blurredReading.rmsContrast, sharpReading.rmsContrast * 0.5)
        XCTAssertLessThan(blurredReading.edgeAcuity, sharpReading.edgeAcuity * 0.5)
    }

    // MARK: - Sharpness classification

    func testASharpFrameIsCalledSharp() {
        XCTAssertEqual(CaptureQualityAssessor.assess(checkerboard()).sharpness, .sharp)
        XCTAssertEqual(CaptureQualityAssessor.assess(stripes(width: 16)).sharpness, .sharp)
    }

    func testABlurredFrameIsNotCalledSharp() {
        let blurred = SyntheticImage.stripes("2a5db0", "f2efe9", stripeWidth: 16, width: 128, height: 128)
            .blurred(radius: 5)
        let reading = CaptureQualityAssessor.assess(blurred.luminance)

        XCTAssertNotEqual(reading.sharpness, .sharp)
        XCTAssertLessThan(reading.sharpness.confidenceMultiplier, CaptureSharpness.sharp.confidenceMultiplier)
        XCTAssertTrue(reading.guidance.contains { $0.contains("blurry") || $0.contains("soft") })
    }

    func testBlurringOnlyEverLowersTheScore() {
        let sharp = SyntheticImage.stripes("2a5db0", "f2efe9", stripeWidth: 16, width: 128, height: 128)
        let scores = [0, 2, 4, 6].map { radius -> Double in
            let buffer = radius == 0 ? sharp : sharp.blurred(radius: radius)
            return CaptureQualityAssessor.assess(buffer.luminance).score
        }

        XCTAssertEqual(scores, scores.sorted(by: >), "More blur must never score better")
    }

    func testAFlatFrameSaysItCannotTellRatherThanGuessing() {
        let reading = CaptureQualityAssessor.assess(flat(128))

        XCTAssertEqual(reading.sharpness, .undetermined)
        XCTAssertTrue(reading.guidance.contains { $0.contains("not much detail") })
    }

    // MARK: - Exposure

    func testHistogramCountsEveryPixelExactlyOnce() {
        let bins = CaptureQualityAssessor.histogram(checkerboard())
        XCTAssertEqual(bins.reduce(0, +), 128 * 128)
        XCTAssertEqual(bins[70], 128 * 128 / 2)
        XCTAssertEqual(bins[180], 128 * 128 / 2)
    }

    func testBlownHighlightsAreReportedAsUnrecoverable() {
        // A fifth of the frame at pure white.
        let reading = CaptureQualityAssessor.assess(plane { x, _ in x < 26 ? 255 : 140 })

        XCTAssertGreaterThan(reading.clippedHighlightFraction, 0.15)
        XCTAssertEqual(reading.exposure, .overexposed)
        XCTAssertTrue(reading.guidance.contains { $0.contains("blown out") })
        XCTAssertLessThanOrEqual(reading.confidenceCeiling, .low)
    }

    func testCrushedShadowsAreReportedTheSameWay() {
        let reading = CaptureQualityAssessor.assess(plane { x, _ in x < 26 ? 0 : 90 })

        XCTAssertGreaterThan(reading.clippedShadowFraction, 0.15)
        XCTAssertEqual(reading.exposure, .underexposed)
        XCTAssertTrue(reading.guidance.contains { $0.contains("window") })
    }

    func testADimFrameIsNudgedTowardsAWindowWithoutBeingScolded() {
        let reading = CaptureQualityAssessor.assess(plane { x, y in (x + y) % 2 == 0 ? 88 : 74 })

        XCTAssertEqual(reading.exposure, .dim)
        let guidance = reading.guidance.joined(separator: " ")
        XCTAssertTrue(guidance.contains("window"))
        XCTAssertFalse(guidance.lowercased().contains("you should"))
        XCTAssertFalse(guidance.lowercased().contains("bad"))
        XCTAssertFalse(guidance.lowercased().contains("wrong"))
    }

    func testAWellExposedSharpFrameHasNothingToSay() {
        let reading = CaptureQualityAssessor.assess(checkerboard(dark: 70, light: 180))

        XCTAssertEqual(reading.exposure, .balanced)
        XCTAssertEqual(reading.sharpness, .sharp)
        XCTAssertEqual(reading.score, 1, accuracy: 1e-9)
        XCTAssertTrue(reading.guidance.isEmpty)
        XCTAssertEqual(reading.summary, "This photo looks good.")
    }

    // MARK: - Confidence ceiling

    func testQualityCapsConfidenceAndNeverReachesCertain() {
        let good = CaptureQualityAssessor.assess(checkerboard())
        let dark = CaptureQualityAssessor.assess(plane { x, _ in x < 40 ? 0 : 30 })

        XCTAssertEqual(good.confidenceCeiling, .high)
        XCTAssertLessThan(dark.confidenceCeiling, good.confidenceCeiling)
        for reading in [good, dark] {
            XCTAssertNotEqual(reading.confidenceCeiling, .certain, "Only the user reaches certain")
        }
    }

    func testAnUnusableFrameIsMarkedUnusable() {
        let unusable = SyntheticImage.stripes("2a5db0", "f2efe9", stripeWidth: 16, width: 128, height: 128)
            .blurred(radius: 8)
            .darkened(by: 0.12)

        let reading = CaptureQualityAssessor.assess(unusable.luminance)
        XCTAssertFalse(reading.isUsable)
        XCTAssertEqual(reading.confidenceCeiling, .unknown)
    }
}
