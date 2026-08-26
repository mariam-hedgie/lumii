import CoreGraphics
import XCTest
@testable import Lumii

/// The capture and review card's promises, tested where they are actually
/// enforced rather than through the interface that renders them.
///
/// Every photo here is arithmetic, not a photograph: `SyntheticImage` builds
/// buffers from a function of x and y, so this repository never accumulates a
/// folder of anyone's garments. The segmenter is `WholeFrameSegmenter`, which
/// is also the path a simulator actually takes — Vision's foreground mask
/// cannot create an inference context there.
@MainActor
final class ClosetCaptureModelTests: XCTestCase {

    // MARK: Helpers

    /// The whole-frame analyser: no learned segmentation, exactly what the
    /// simulator gives us.
    private var analyser: GarmentVisionAnalyzer {
        GarmentVisionAnalyzer(segmenter: WholeFrameSegmenter())
    }

    private func model(mission: CaptureMission = .openEnded) -> GarmentCaptureModel {
        GarmentCaptureModel(mission: mission, analyser: analyser)
    }

    /// A readable garment photo: one strong colour with a smaller second one,
    /// sharp edges, sane exposure.
    private func readablePhoto() throws -> CGImage {
        let buffer = SyntheticImage.patch(
            base: "1f2a44",
            patch: "f2efe9",
            patchFraction: 0.2,
            width: 192,
            height: 192
        )
        return try XCTUnwrap(buffer.cgImage)
    }

    /// The same garment, photographed badly enough that Lumii should decline
    /// to say anything about it.
    private func unusablePhoto() throws -> CGImage {
        let buffer = SyntheticImage.stripes("1f2a44", "f2efe9", stripeWidth: 16, width: 192, height: 192)
            .blurred(radius: 10)
            .darkened(by: 0.1)
        return try XCTUnwrap(buffer.cgImage)
    }

    // MARK: - Proposals are never confirmations

    func testEveryColourReadFromAPhotoArrivesAsAnUnconfirmedGuess() async throws {
        let model = model()
        await model.read(try readablePhoto())

        XCTAssertEqual(model.photoState, .read)
        XCTAssertFalse(model.proposedColors.isEmpty, "A readable photo should produce at least one colour")

        for colour in model.proposedColors {
            XCTAssertFalse(colour.isUserConfirmed)
            XCTAssertEqual(colour.provenance, .imageInferred)
            XCTAssertNil(colour.confirmedValue)
            XCTAssertNil(colour.confirmedAt)
            XCTAssertNotEqual(colour.confidence, .certain, "No photograph reaches certain")
        }
    }

    func testCameraImageAboveThePixelLimitIsRefusedBeforeAnalysis() async throws {
        let limits = GarmentImageLimits(
            maximumBytes: 1,
            maximumPixels: 10,
            minimumEdge: 1
        )
        let model = GarmentCaptureModel(mission: .openEnded, analyser: analyser, limits: limits)

        await model.read(try readablePhoto())

        XCTAssertEqual(model.photoState, .refused(GarmentImageError.tooManyPixels(pixels: 36_864, limit: 10).userFacingMessage))
        XCTAssertNil(model.photo)
        XCTAssertNil(model.analysis)
    }

    func testAProposalOnlyBecomesTheUsersOwnAnswerWhenTheyAcceptIt() async throws {
        let model = model()
        await model.read(try readablePhoto())
        let before = try XCTUnwrap(model.proposedColors.first)
        XCTAssertFalse(before.isUserConfirmed)

        model.acceptColor(at: 0)

        let after = try XCTUnwrap(model.proposedColors.first)
        XCTAssertTrue(after.isUserConfirmed)
        XCTAssertEqual(after.provenance, .userConfirmed)
        XCTAssertEqual(after.confidence, .certain)
        XCTAssertEqual(after.value, before.value, "Accepting confirms the value shown, it does not change it")
    }

    func testAPieceAddedWithoutTouchingAnythingCarriesOnlyGuesses() async throws {
        let model = model()
        model.name = "Navy jumper"
        await model.read(try readablePhoto())

        let item = try XCTUnwrap(model.addPiece())

        XCTAssertFalse(item.attributes.colors.isEmpty)
        for colour in item.attributes.colors {
            XCTAssertFalse(colour.isUserConfirmed, "An untouched proposal must never be stored as a fact")
            XCTAssertEqual(colour.provenance, .imageInferred)
        }
        XCTAssertEqual(item.attributes.attributesAwaitingConfirmation, ["colour"])
    }

    func testCorrectingAColourNameStoresItAsTheUsersOwnWord() async throws {
        let model = model()
        await model.read(try readablePhoto())
        let readHex = try XCTUnwrap(model.proposedColors.first).value.hex

        model.confirmColorName("ink navy", at: 0)

        let corrected = try XCTUnwrap(model.proposedColors.first)
        XCTAssertEqual(corrected.value.name, "ink navy")
        XCTAssertTrue(corrected.isUserConfirmed)
        XCTAssertEqual(corrected.provenance, .userConfirmed)
        XCTAssertEqual(corrected.value.hex, readHex, "The measured value stays behind the user's name for it")
    }

    func testRejectingAColourRemovesItRatherThanKeepingAQuietGuess() async throws {
        let model = model()
        await model.read(try readablePhoto())
        let count = model.proposedColors.count
        try XCTSkipIf(count == 0)

        model.rejectColor(at: 0)

        XCTAssertEqual(model.proposedColors.count, count - 1)
    }

    // MARK: - The user's own words

    func testTheUsersVerbatimNoteSurvivesEveryEditToADerivedField() async throws {
        let wording = "the linty black one — only wearable if I lint-roll it first"
        let model = model()
        model.name = "Black knit"
        model.note = wording

        await model.read(try readablePhoto())
        model.acceptColor(at: 0)
        model.confirmColorName("charcoal", at: 0)
        model.stateWarmth(3)

        XCTAssertEqual(model.note, wording, "Nothing in the review flow may rewrite what the user typed")

        let item = try XCTUnwrap(model.addPiece())
        XCTAssertEqual(item.originalNote, wording)
        XCTAssertEqual(item.note.originalText, wording)
        XCTAssertNil(item.note.derivedRestatement, "Lumii did not put words in the user's mouth")
        XCTAssertNotEqual(item.name, wording)
    }

    func testASuggestedNameIsOfferedButNeverTypedInForTheUser() async throws {
        let model = model()
        await model.read(try readablePhoto())

        XCTAssertEqual(model.name, "", "A suggestion must not fill the field on its own")
        let suggestion = try XCTUnwrap(model.suggestedName)
        XCTAssertTrue(suggestion.hasSuffix("top"))

        model.useSuggestedName()
        XCTAssertEqual(model.name, suggestion)
    }

    // MARK: - A poor photo caps what Lumii will claim

    func testAPoorPhotoCapsEveryProposalsConfidence() async throws {
        let sharp = model()
        await sharp.read(try readablePhoto())

        let poor = model()
        await poor.read(try unusablePhoto())

        XCTAssertTrue(sharp.isPhotoUsable)
        XCTAssertFalse(poor.isPhotoUsable, "A blurred, crushed photo is not worth reading")
        XCTAssertEqual(poor.proposalCeiling, .unknown)
        XCTAssertLessThan(poor.proposalCeiling, sharp.proposalCeiling)
        XCTAssertTrue(poor.proposedColors.isEmpty, "Lumii declines rather than guessing loudly")
        XCTAssertFalse(poor.captureGuidance.isEmpty, "A refusal has to say what would help")
        XCTAssertNil(poor.suggestedName)
    }

    func testNoProposalEverExceedsThePhotosCeiling() async throws {
        for photo in [try readablePhoto(), try unusablePhoto()] {
            let model = model()
            await model.read(photo)

            XCTAssertNotEqual(model.proposalCeiling, .certain, "Only the user reaches certain")
            for colour in model.proposedColors {
                XCTAssertLessThanOrEqual(colour.confidence, model.proposalCeiling)
            }
            if let opacity = model.proposedOpacity {
                XCTAssertLessThanOrEqual(opacity.confidence, model.proposalCeiling)
            }
        }
    }

    func testTheQualitySentenceSaysHowMuchThePhotoIsWorth() async throws {
        let poor = model()
        await poor.read(try unusablePhoto())

        let sentence = try XCTUnwrap(poor.qualitySentence)
        XCTAssertTrue(sentence.contains("lumii will not guess from it"), sentence)
    }

    // MARK: - Things a photograph cannot settle

    func testWarmthIsNeverInferredAndIsNotStoredUnlessTheUserSaidSo() async throws {
        let model = model()
        model.name = "Cotton tee"
        await model.read(try readablePhoto())

        XCTAssertNil(model.statedWarmth)
        let item = try XCTUnwrap(model.addPiece())
        XCTAssertNil(item.attributes.warmth, "A warmth nobody stated must not be stored as a confirmation")
        XCTAssertEqual(item.warmth, 0)
    }

    func testWarmthTheUserSetsIsStoredAsTheirOwnStatement() throws {
        let model = model()
        model.name = "Wool coat"
        model.stateWarmth(5)

        let item = try XCTUnwrap(model.addPiece())
        let warmth = try XCTUnwrap(item.attributes.warmth)
        XCTAssertTrue(warmth.isUserConfirmed)
        XCTAssertEqual(warmth.provenance, .userConfirmed)
        XCTAssertEqual(warmth.value, .veryWarm)
    }

    func testFabricStretchAndFitAreNeverProposedFromAPhoto() async throws {
        let model = model()
        model.name = "Navy jumper"
        await model.read(try readablePhoto())

        let item = try XCTUnwrap(model.addPiece())
        XCTAssertNil(item.attributes.fabric)
        XCTAssertNil(item.attributes.stretch)
        XCTAssertNil(item.attributes.weight)
        XCTAssertNil(item.attributes.formality)
        XCTAssertTrue(item.fitNotes.isEmpty)
        XCTAssertTrue(model.notVisibleInAPhoto.contains("fabric"))
    }

    // MARK: - Validation

    func testAnUnnamedPieceIsRefusedWithAMessageThatSaysWhatToDo() throws {
        let model = model()
        model.note = "the soft grey one"

        XCTAssertNil(model.addPiece())
        XCTAssertTrue(model.isShowingValidation)
        let message = try XCTUnwrap(model.validationMessage)
        XCTAssertTrue(message.contains("name"), message)
    }

    func testANameOfNothingButWhitespaceIsStillNoName() throws {
        let model = model()
        model.name = "   \n "

        XCTAssertNil(model.addPiece())
        XCTAssertTrue(model.isShowingValidation)
    }

    func testANamedPieceIsAcceptedAndKeepsItsShelfAndLaundryState() throws {
        let model = model(mission: CaptureMission(neededCategory: .shoes, requestWording: "dinner after class"))
        model.name = "  Tan loafers  "
        model.availability = .laundry

        let item = try XCTUnwrap(model.addPiece())
        XCTAssertEqual(item.name, "Tan loafers", "A name is an identifier, so it is trimmed")
        XCTAssertEqual(item.category, .shoes, "The mission seeds the shelf")
        XCTAssertEqual(item.availability, .laundry)
        XCTAssertFalse(item.isWearableToday)
        XCTAssertEqual(item.unavailabilityExplanation, "it is in the laundry")
        XCTAssertNil(model.validationMessage)
        XCTAssertFalse(model.isShowingValidation)
    }

    // MARK: - The photo itself

    func testAFileLumiiWillNotOpenBecomesAnHonestRefusalNotACrash() async {
        let model = model()
        await model.readPhoto(data: Data())

        guard case .refused(let message) = model.photoState else {
            return XCTFail("Empty data should be refused, got \(model.photoState)")
        }
        XCTAssertEqual(message, GarmentImageError.noData.userFacingMessage)
        XCTAssertNil(model.photo)
        XCTAssertNil(model.analysis)
    }

    func testDiscardingThePhotoKeepsTheUsersAnswersAndDropsTheGuesses() async throws {
        let model = model()
        await model.read(try readablePhoto())
        try XCTSkipIf(model.proposedColors.count < 2)
        model.acceptColor(at: 0)

        model.discardPhoto()

        XCTAssertEqual(model.photoState, .awaiting)
        XCTAssertNil(model.analysis)
        XCTAssertEqual(model.proposedColors.count, 1)
        XCTAssertTrue(try XCTUnwrap(model.proposedColors.first).isUserConfirmed)
    }

    func testASecondPhotoNeverOverwritesAColourTheUserConfirmed() async throws {
        let model = model()
        await model.read(try readablePhoto())
        model.confirmColorName("my navy", at: 0)

        await model.read(try readablePhoto())

        let colours = model.proposedColors
        XCTAssertTrue(colours.contains { $0.value.name == "my navy" && $0.isUserConfirmed })
    }

    // MARK: - The mission

    func testAMissionQuotesTheUsersRequestBackToThemWordForWord() {
        let mission = CaptureMission(neededCategory: .shoes, requestWording: "dinner after class, cute but I need to walk")
        XCTAssertEqual(mission.headline, "add a shoes and lumii can finish this.".replacingOccurrences(of: "a shoes", with: "a shoes"))
        let reason = try? XCTUnwrap(mission.reason)
        XCTAssertTrue(reason?.contains("dinner after class, cute but I need to walk") == true)
    }

    func testAnOpenEndedMissionInventsNoReason() {
        XCTAssertNil(CaptureMission.openEnded.reason)
        XCTAssertEqual(CaptureMission.openEnded.headline, "one piece at a time.")
    }
}
