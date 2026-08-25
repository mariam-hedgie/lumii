import CoreGraphics
import UniformTypeIdentifiers
import XCTest
@testable import Lumii

/// The garment vision pipeline: intake, masking, colour, and the proposals that
/// come out the other end.
final class GarmentVisionTests: XCTestCase {

    // MARK: - Helpers

    /// A segmenter with a fixed opinion, so the pipeline can be tested without
    /// asking a machine-learning model what it thinks of a coloured square.
    private struct StubSegmenter: GarmentSegmenting {
        let mask: SubjectMask
        let outcome: SubjectOutcome

        func segment(_ image: CGImage, analysisWidth: Int, analysisHeight: Int) async -> SegmentationResult {
            SegmentationResult(
                mask: mask.resized(toWidth: analysisWidth, height: analysisHeight),
                outcome: outcome
            )
        }
    }

    private func rectangleMask(width: Int, height: Int, inset: Int) -> SubjectMask {
        var coverage = [UInt8](repeating: 0, count: width * height)
        for y in inset..<(height - inset) {
            for x in inset..<(width - inset) {
                coverage[y * width + x] = 255
            }
        }
        return SubjectMask(width: width, height: height, coverage: coverage)
    }

    private func rgbaBytes(of image: CGImage) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        bytes.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                      data: base,
                      width: image.width,
                      height: image.height,
                      bitsPerComponent: 8,
                      bytesPerRow: image.width * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
                  )
            else { return }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return bytes
    }

    // MARK: - Intake validation

    func testAnOrdinaryPNGIsAccepted() throws {
        let buffer = SyntheticImage.solid("1f2a44", width: 128, height: 128)
        let data = try XCTUnwrap(SyntheticImage.data(from: XCTUnwrap(buffer.cgImage), type: .png))

        let decoded = try GarmentImageIntake.decode(data)
        XCTAssertEqual(decoded.width, 128)
        XCTAssertEqual(decoded.height, 128)
    }

    func testAnOrdinaryJPEGIsAccepted() throws {
        let buffer = SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 16, width: 128, height: 128)
        let data = try XCTUnwrap(SyntheticImage.data(from: XCTUnwrap(buffer.cgImage), type: .jpeg))

        XCTAssertNoThrow(try GarmentImageIntake.decode(data))
    }

    func testEmptyDataFailsHonestly() {
        XCTAssertThrowsError(try GarmentImageIntake.decode(Data())) { error in
            XCTAssertEqual(error as? GarmentImageError, .noData)
        }
    }

    func testSomethingThatIsNotAnImageIsRefused() {
        let data = Data("this is a note, not a photograph".utf8)
        XCTAssertThrowsError(try GarmentImageIntake.decode(data)) { error in
            XCTAssertEqual(error as? GarmentImageError, .unreadableFile)
        }
    }

    func testAFormatOutsideTheAllowlistIsRefusedByName() throws {
        let buffer = SyntheticImage.solid("c08081", width: 128, height: 128)
        let data = try XCTUnwrap(SyntheticImage.data(from: XCTUnwrap(buffer.cgImage), type: .gif))

        XCTAssertThrowsError(try GarmentImageIntake.decode(data)) { error in
            guard case .unsupportedType(let type)? = error as? GarmentImageError else {
                return XCTFail("Expected an unsupported-type failure, got \(error)")
            }
            XCTAssertEqual(type, UTType.gif.identifier)
        }
    }

    func testAFileLargerThanTheLimitIsRefusedBeforeItIsDecoded() throws {
        let buffer = SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 2, width: 256, height: 256)
        let data = try XCTUnwrap(SyntheticImage.data(from: XCTUnwrap(buffer.cgImage), type: .png))
        var limits = GarmentImageLimits.standard
        limits.maximumBytes = 64

        XCTAssertThrowsError(try GarmentImageIntake.decode(data, limits: limits)) { error in
            guard case .tooManyBytes? = error as? GarmentImageError else {
                return XCTFail("Expected a size failure, got \(error)")
            }
        }
    }

    func testAnImageWithTooManyPixelsIsRefused() throws {
        let buffer = SyntheticImage.solid("1f2a44", width: 128, height: 128)
        let data = try XCTUnwrap(SyntheticImage.data(from: XCTUnwrap(buffer.cgImage), type: .png))
        var limits = GarmentImageLimits.standard
        limits.maximumPixels = 1000

        XCTAssertThrowsError(try GarmentImageIntake.decode(data, limits: limits)) { error in
            guard case .tooManyPixels? = error as? GarmentImageError else {
                return XCTFail("Expected a pixel-count failure, got \(error)")
            }
        }
    }

    func testATinyImageIsRefusedWithAMessageAPersonCanActOn() throws {
        let buffer = SyntheticImage.solid("1f2a44", width: 16, height: 16)
        let data = try XCTUnwrap(SyntheticImage.data(from: XCTUnwrap(buffer.cgImage), type: .png))

        XCTAssertThrowsError(try GarmentImageIntake.decode(data)) { error in
            let failure = error as? GarmentImageError
            guard case .tooSmall? = failure else {
                return XCTFail("Expected a size failure, got \(error)")
            }
            XCTAssertTrue(failure!.userFacingMessage.contains("16x16"))
        }
    }

    // MARK: - Masked colour extraction

    func testColourIsReadFromTheGarmentAndNotFromTheWallBehindIt() throws {
        // A navy garment on a bright red ground: the background is the majority
        // of the frame, so an unmasked read would call this garment red.
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "c8102e", inset: 40, width: 128, height: 128)
        let mask = rectangleMask(width: 128, height: 128, inset: 40)

        let wholeFrame = try XCTUnwrap(
            GarmentColorExtraction.palette(raster: buffer.raster, mask: .wholeFrame(width: 128, height: 128))
        )
        XCTAssertEqual(wholeFrame.dominant.family, .red, "Unmasked, the wall wins")

        let masked = try XCTUnwrap(GarmentColorExtraction.palette(raster: buffer.raster, mask: mask))
        XCTAssertEqual(masked.dominant.name, "navy")
        XCTAssertEqual(masked.dominant.weight, 1, accuracy: 1e-9)
        XCTAssertTrue(masked.supporting.isEmpty, "There is only one colour inside the mask")
        XCTAssertEqual(masked.sampledPixelCount, 48 * 48)
    }

    func testNavyWithWhiteDetailIsReportedAsNavyWithWhite() throws {
        let buffer = SyntheticImage.patch(base: "1f2a44", patch: "ffffff", patchFraction: 0.2, width: 128, height: 128)
        let palette = try XCTUnwrap(
            GarmentColorExtraction.palette(raster: buffer.raster, mask: .wholeFrame(width: 128, height: 128))
        )

        XCTAssertEqual(palette.dominant.name, "navy")
        XCTAssertEqual(palette.dominant.weight, 0.8, accuracy: 0.01)
        XCTAssertEqual(palette.supporting.count, 1)
        XCTAssertEqual(palette.supporting[0].name, "white")

        XCTAssertLessThan(
            ColorScience.deltaE(palette.dominant.lab, ColorScience.lab(from: RGBColor(hex: "1f2a44")!)), 2,
            "The dominant colour must be navy itself, not navy dragged towards the buttons"
        )
    }

    func testTooLittleGarmentInFrameIsNoAnswerRatherThanAWrongOne() {
        let buffer = SyntheticImage.solid("1f2a44", width: 128, height: 128)
        let tinyMask = rectangleMask(width: 128, height: 128, inset: 62)

        XCTAssertNil(GarmentColorExtraction.palette(raster: buffer.raster, mask: tinyMask))
    }

    func testAStripedGarmentInterleavesItsColoursAndASolidOneDoesNot() throws {
        let striped = SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 4, width: 128, height: 128)
        let solid = SyntheticImage.noisySolid("1f2a44", amplitude: 3, width: 128, height: 128)

        let stripedPalette = try XCTUnwrap(
            GarmentColorExtraction.palette(raster: striped.raster, mask: .wholeFrame(width: 128, height: 128))
        )
        let solidPalette = try XCTUnwrap(
            GarmentColorExtraction.palette(raster: solid.raster, mask: .wholeFrame(width: 128, height: 128))
        )

        XCTAssertGreaterThan(stripedPalette.clusterBoundaryDensity, solidPalette.clusterBoundaryDensity * 5)
        XCTAssertGreaterThan(stripedPalette.clusterBoundaryDensity, 0.02)
        XCTAssertLessThan(solidPalette.clusterBoundaryDensity, 0.02)
    }

    // MARK: - Masks

    func testAWholeFrameMaskCoversEverything() {
        let mask = SubjectMask.wholeFrame(width: 32, height: 16)
        XCTAssertEqual(mask.coveredFraction, 1, accuracy: 1e-9)
        XCTAssertEqual(mask.boundingBox, CGRect(x: 0, y: 0, width: 32, height: 16))
    }

    func testErosionRemovesTheBoundaryWherePartialCoverageAlwaysLives() {
        let mask = rectangleMask(width: 64, height: 64, inset: 16)
        let interior = mask.eroded(by: 2)

        XCTAssertEqual(mask.boundingBox, CGRect(x: 16, y: 16, width: 32, height: 32))
        XCTAssertEqual(interior.boundingBox, CGRect(x: 18, y: 18, width: 28, height: 28))
    }

    func testResizingAMaskKeepsItsShape() {
        let mask = rectangleMask(width: 64, height: 64, inset: 16)
        let resized = mask.resized(toWidth: 32, height: 32)

        XCTAssertEqual(resized.width, 32)
        XCTAssertEqual(resized.coveredFraction, mask.coveredFraction, accuracy: 0.02)
    }

    // MARK: - Cutout

    func testTheCutoutKeepsTheGarmentAndDropsEverythingElse() throws {
        let quadrants = SyntheticImage.Buffer(width: 128, height: 128) { x, y in
            switch (x < 64, y < 64) {
            case (true, true): SyntheticImage.bytes("c8102e")   // top-left, red
            case (false, true): SyntheticImage.bytes("3f9142")  // top-right, green
            case (true, false): SyntheticImage.bytes("2a5db0")  // bottom-left, blue
            case (false, false): SyntheticImage.bytes("f5d800") // bottom-right, yellow
            }
        }
        let image = try XCTUnwrap(quadrants.cgImage)

        var topLeft = [UInt8](repeating: 0, count: 128 * 128)
        for y in 0..<64 {
            for x in 0..<64 { topLeft[y * 128 + x] = 255 }
        }
        let cutout = try XCTUnwrap(
            GarmentCutout.render(
                image: image,
                mask: SubjectMask(width: 128, height: 128, coverage: topLeft),
                padding: 0
            )
        )

        XCTAssertEqual(cutout.width, 64)
        XCTAssertEqual(cutout.height, 64)

        let bytes = rgbaBytes(of: cutout)
        let centre = (32 * 64 + 32) * 4
        XCTAssertEqual(bytes[centre + 3], 255, "The garment itself must be opaque")
        XCTAssertGreaterThan(bytes[centre], 150, "and must still be the red quadrant, not a neighbour")
        XCTAssertLessThan(bytes[centre + 1], 60)
    }

    func testTheCutoutFollowsTheMaskRatherThanAFixedCorner() throws {
        let quadrants = SyntheticImage.Buffer(width: 128, height: 128) { x, y in
            (x < 64 && y < 64) ? SyntheticImage.bytes("c8102e") : SyntheticImage.bytes("f5d800")
        }
        let image = try XCTUnwrap(quadrants.cgImage)

        // Bottom-right this time. If the mask were flipped or offset, this
        // would come back red.
        var bottomRight = [UInt8](repeating: 0, count: 128 * 128)
        for y in 64..<128 {
            for x in 64..<128 { bottomRight[y * 128 + x] = 255 }
        }
        let cutout = try XCTUnwrap(
            GarmentCutout.render(
                image: image,
                mask: SubjectMask(width: 128, height: 128, coverage: bottomRight),
                padding: 0
            )
        )

        let bytes = rgbaBytes(of: cutout)
        let centre = (32 * 64 + 32) * 4
        XCTAssertGreaterThan(bytes[centre], 200)
        XCTAssertGreaterThan(bytes[centre + 1], 180, "yellow, not red")
        XCTAssertLessThan(bytes[centre + 2], 80)
    }

    func testAnEmptyMaskHasNoCutoutToShow() throws {
        let image = try XCTUnwrap(SyntheticImage.solid("1f2a44", width: 64, height: 64).cgImage)
        let empty = SubjectMask(width: 64, height: 64, coverage: [UInt8](repeating: 0, count: 64 * 64))

        XCTAssertNil(GarmentCutout.render(image: image, mask: empty))
    }

    // MARK: - The whole pipeline

    private func analyzer(mask: SubjectMask, outcome: SubjectOutcome = .singleSubject) -> GarmentVisionAnalyzer {
        GarmentVisionAnalyzer(segmenter: StubSegmenter(mask: mask, outcome: outcome))
    }

    func testAGoodPhotoOfANavyGarmentProposesNavy() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let image = try XCTUnwrap(buffer.cgImage)
        let result = await analyzer(mask: rectangleMask(width: 128, height: 128, inset: 24)).analyze(image)
        let analysis = result.analysis

        let palette = try XCTUnwrap(analysis.palette)
        XCTAssertEqual(palette.dominant.name, "navy")
        XCTAssertEqual(analysis.lightness, ColorNaming.value(for: palette.dominant.lab))
        XCTAssertEqual(analysis.surface.surface, .solid)
        XCTAssertGreaterThanOrEqual(analysis.dominantColorConfidence, .medium)
        XCTAssertTrue(analysis.summary.contains("navy"))
    }

    func testAPoorPhotoOfTheSameGarmentIsProposedLessConfidently() async throws {
        let good = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let poor = good.blurred(radius: 4).darkened(by: 0.35)

        let mask = rectangleMask(width: 128, height: 128, inset: 24)
        let goodResult = await analyzer(mask: mask).analyze(try XCTUnwrap(good.cgImage))
        let poorResult = await analyzer(mask: mask).analyze(try XCTUnwrap(poor.cgImage))

        XCTAssertLessThan(poorResult.analysis.quality.score, goodResult.analysis.quality.score)
        XCTAssertLessThan(
            poorResult.analysis.dominantColorConfidence,
            goodResult.analysis.dominantColorConfidence,
            "A worse photo must produce a less confident proposal, not the same one"
        )
        XCTAssertFalse(poorResult.analysis.notes.isEmpty)
    }

    func testFallingBackToTheWholeFrameLowersConfidenceToo() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let image = try XCTUnwrap(buffer.cgImage)

        let cutOut = await analyzer(mask: rectangleMask(width: 128, height: 128, inset: 24)).analyze(image)
        let wholeFrame = await GarmentVisionAnalyzer(segmenter: WholeFrameSegmenter()).analyze(image)

        XCTAssertTrue(wholeFrame.analysis.segmentation.usedWholeFrame)
        XCTAssertLessThan(
            wholeFrame.analysis.segmentation.confidenceMultiplier,
            cutOut.analysis.segmentation.confidenceMultiplier
        )
        XCTAssertLessThanOrEqual(
            wholeFrame.analysis.dominantColorConfidence,
            cutOut.analysis.dominantColorConfidence
        )
        XCTAssertTrue(wholeFrame.analysis.notes.contains { $0.contains("whole photo") || $0.contains("whole frame") })
        XCTAssertNil(wholeFrame.cutout(from: image), "There is no cut-out to show when nothing was cut out")
    }

    func testSeveralSubjectsIsSaidOutLoudRatherThanQuietlyPickingOne() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let image = try XCTUnwrap(buffer.cgImage)
        let result = await analyzer(
            mask: rectangleMask(width: 128, height: 128, inset: 24),
            outcome: .multipleSubjects(count: 3)
        ).analyze(image)

        XCTAssertTrue(result.analysis.notes.contains { $0.contains("3 separate things") })
        XCTAssertLessThan(SubjectOutcome.multipleSubjects(count: 3).confidenceMultiplier, 1)
    }

    func testAnUnusableCaptureProposesNothingAndSaysWhy() async throws {
        let unusable = SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 16, width: 128, height: 128)
            .blurred(radius: 8)
            .darkened(by: 0.1)
        let result = await analyzer(mask: .wholeFrame(width: 128, height: 128))
            .analyze(try XCTUnwrap(unusable.cgImage))

        XCTAssertFalse(result.analysis.quality.isUsable)
        XCTAssertNil(result.analysis.palette)
        XCTAssertTrue(result.analysis.proposedAttributes.colors.isEmpty)
        XCTAssertEqual(result.analysis.surface.surface, .undetermined)
        XCTAssertFalse(result.analysis.notes.isEmpty)
    }

    func testAStripedGarmentIsProposedAsPatterned() async throws {
        let buffer = SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 6, width: 128, height: 128)
        let result = await analyzer(mask: .wholeFrame(width: 128, height: 128))
            .analyze(try XCTUnwrap(buffer.cgImage))

        XCTAssertEqual(result.analysis.surface.surface, .patterned)
        XCTAssertGreaterThan(result.analysis.surface.confidence, .unknown)
        XCTAssertTrue(result.analysis.surface.explanation.contains("cannot tell what kind"))
    }

    // MARK: - Provenance

    func testEveryProposalArrivesUnconfirmedAndMarkedAsAGuessFromThePhoto() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let result = await analyzer(mask: rectangleMask(width: 128, height: 128, inset: 24))
            .analyze(try XCTUnwrap(buffer.cgImage))
        let attributes = result.analysis.proposedAttributes

        XCTAssertFalse(attributes.colors.isEmpty)
        for color in attributes.colors {
            XCTAssertEqual(color.provenance, .imageInferred)
            XCTAssertFalse(color.isUserConfirmed)
            XCTAssertNil(color.confirmedValue)
            XCTAssertNil(color.confirmedAt)
            XCTAssertNotEqual(color.confidence, .certain, "No photograph reaches certain")
            XCTAssertEqual(color.sourceExplanation, "Lumii's guess from the photo")
        }
    }

    func testNothingInvisibleInAPhotographIsProposedAtAll() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let result = await analyzer(mask: rectangleMask(width: 128, height: 128, inset: 24))
            .analyze(try XCTUnwrap(buffer.cgImage))
        let attributes = result.analysis.proposedAttributes

        // A linen shirt and a viscose shirt of the same colour are the same
        // pixels. Unknown is the correct answer, and asking is the correct
        // behaviour.
        XCTAssertNil(attributes.fabric)
        XCTAssertNil(attributes.stretch)
        XCTAssertNil(attributes.warmth)
        XCTAssertNil(attributes.weight)
        XCTAssertNil(attributes.formality)
        XCTAssertNil(attributes.care)
    }

    func testTheOpacityHintIsNeverMoreThanAHint() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let result = await analyzer(mask: rectangleMask(width: 128, height: 128, inset: 24))
            .analyze(try XCTUnwrap(buffer.cgImage))

        let signal = try XCTUnwrap(result.analysis.opacitySignal)
        XCTAssertEqual(signal.opacity, .opaque)
        XCTAssertLessThanOrEqual(signal.confidence, .low)

        let attribute = try XCTUnwrap(result.analysis.proposedAttributes.opacity)
        XCTAssertEqual(attribute.provenance, .imageInferred)
        XCTAssertFalse(attribute.isUserConfirmed)
        XCTAssertTrue(attribute.needsCaveat)
    }

    func testAProposalNeverOverwritesWhatTheUserAlreadyAnswered() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let result = await analyzer(mask: rectangleMask(width: 128, height: 128, inset: 24))
            .analyze(try XCTUnwrap(buffer.cgImage))

        var existing = GarmentAttributes()
        existing.colors = [.confirmed(GarmentColor(name: "midnight", hex: "202a40", isDominant: true))]
        existing.opacity = .confirmed(.sheer)

        let merged = result.analysis.merged(into: existing)

        XCTAssertEqual(merged.colors.map(\.value.name), ["midnight"], "The user's own word survives")
        XCTAssertTrue(merged.colors[0].isUserConfirmed)

        let opacity = try XCTUnwrap(merged.opacity)
        XCTAssertEqual(opacity.value, .sheer, "The answer the user gave is untouched")
        XCTAssertTrue(opacity.isUserConfirmed)
        XCTAssertEqual(opacity.pendingProposal?.value, .opaque, "and the photo's disagreement is parked for review")
        XCTAssertEqual(opacity.pendingProposal?.provenance, .imageInferred)
        XCTAssertTrue(merged.hasProposalsHeldForReview)
    }

    func testProposalsFlowIntoADraftWithoutBecomingFacts() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 24, width: 128, height: 128)
        let result = await analyzer(mask: rectangleMask(width: 128, height: 128, inset: 24))
            .analyze(try XCTUnwrap(buffer.cgImage))

        var draft = ClosetItemDraft(
            name: "navy jumper",
            category: .top,
            availability: .clean,
            warmth: 3,
            originalNote: "the one I always reach for"
        )
        draft.proposedAttributes = result.analysis.proposedAttributes

        let item = try draft.validatedItem()
        XCTAssertEqual(item.dominantColor?.name, "navy")
        XCTAssertTrue(item.attributes.attributesAwaitingConfirmation.contains("colour"))
        XCTAssertTrue(item.attributes.attributesAwaitingConfirmation.contains("opacity"))
        XCTAssertEqual(item.originalNote, "the one I always reach for")
        XCTAssertFalse(item.attributes.colors.contains { $0.isUserConfirmed })
    }

    // MARK: - Confidence scaling

    func testConfidenceFallsAsEvidenceWeakens() {
        let good = CaptureQualityAssessor.assess(
            SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 8, width: 128, height: 128).luminance
        )
        let poor = CaptureQualityAssessor.assess(
            SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 8, width: 128, height: 128)
                .blurred(radius: 4)
                .luminance
        )

        let strong = ProposalConfidence.scaled(base: 0.95, quality: good, segmentation: .singleSubject)
        let weakerPhoto = ProposalConfidence.scaled(base: 0.95, quality: poor, segmentation: .singleSubject)
        let weakerMask = ProposalConfidence.scaled(
            base: 0.95,
            quality: good,
            segmentation: .wholeFrameFallback(reason: .noSubjectFound)
        )

        XCTAssertEqual(strong, .high)
        XCTAssertLessThan(weakerPhoto, strong)
        XCTAssertLessThan(weakerMask, strong)
    }

    func testNoAmountOfEvidenceReachesCertain() {
        let perfect = CaptureQualityAssessment(
            laplacianVariance: 10_000,
            rmsContrast: 60,
            edgeAcuity: 9,
            meanLuminance: 0.5,
            clippedShadowFraction: 0,
            clippedHighlightFraction: 0,
            sharpness: .sharp,
            exposure: .balanced,
            score: 1,
            guidance: []
        )

        XCTAssertEqual(ProposalConfidence.scaled(base: 1, quality: perfect, segmentation: .singleSubject), .high)
        XCTAssertEqual(ProposalConfidence.level(for: 1), .high)
        XCTAssertNotEqual(ProposalConfidence.level(for: 10), .certain)
    }

    // MARK: - Vision, actually run

    /// Exercises the real on-device request. A synthetic square is not a
    /// garment, so this asserts on *behaviour under either outcome* rather than
    /// on the model agreeing with us: whatever it decides, the pipeline must
    /// come back with a usable mask and an honest account of it.
    func testTheRealSegmenterDegradesHonestlyOnSomethingThatIsNotAGarment() async throws {
        let buffer = SyntheticImage.subject("1f2a44", onBackground: "f2efe9", inset: 32, width: 256, height: 256)
        let image = try XCTUnwrap(buffer.cgImage)

        let result = await VisionSubjectSegmenter().segment(image, analysisWidth: 96, analysisHeight: 96)

        XCTAssertEqual(result.mask.width, 96)
        XCTAssertEqual(result.mask.height, 96)
        XCTAssertGreaterThan(result.confidenceMultiplier, 0)
        XCTAssertLessThanOrEqual(result.confidenceMultiplier, 1)
        XCTAssertFalse(result.explanation.isEmpty)

        if result.outcome.usedWholeFrame {
            XCTAssertEqual(result.mask.coveredFraction, 1, accuracy: 1e-9)
            XCTAssertLessThan(result.confidenceMultiplier, 1, "A fallback must cost confidence")
        } else {
            XCTAssertGreaterThan(result.mask.coveredFraction, 0.02)
        }
    }
}
