import XCTest
import FoundationModels
@testable import Lumii

/// The model-backed path, tested without needing the model.
///
/// Every assertion here holds on a device with Apple Intelligence switched off,
/// on a Mac where the model has not finished downloading, and in CI. That is
/// deliberate: a suite that only passes when a model happens to be warm cannot
/// tell you whether the fallback works, which is the part that has to.
final class ModelBackedIntelligenceTests: XCTestCase {

    private let now = Date(timeIntervalSinceReferenceDate: 780_000_000)
    private var moment: RequestMoment {
        RequestMoment(now: now, calendar: Calendar(identifier: .gregorian))
    }

    // MARK: - The availability gate

    func testAnAvailableModelInASupportedLanguagePassesTheGate() {
        XCTAssertNil(ModelAvailabilityGate.unavailability(for: .available, supportsLocale: true))
    }

    func testAnAvailableModelInAnUnsupportedLanguageDoesNotPassTheGate() {
        XCTAssertEqual(
            ModelAvailabilityGate.unavailability(for: .available, supportsLocale: false),
            .unsupportedLanguage
        )
    }

    func testEveryUnavailableReasonIsReportedAsItself() {
        XCTAssertEqual(
            ModelAvailabilityGate.unavailability(for: .unavailable(.deviceNotEligible), supportsLocale: true),
            .deviceNotEligible
        )
        XCTAssertEqual(
            ModelAvailabilityGate.unavailability(for: .unavailable(.appleIntelligenceNotEnabled), supportsLocale: true),
            .appleIntelligenceNotEnabled
        )
        XCTAssertEqual(
            ModelAvailabilityGate.unavailability(for: .unavailable(.modelNotReady), supportsLocale: true),
            .modelNotReady
        )
    }

    func testEveryUnavailableReasonCanBeExplainedToTheUser() {
        for reason in ModelUnavailability.allCases {
            XCTAssertFalse(reason.explanation.isEmpty)
            XCTAssertFalse(
                IntelligenceSource.deterministicAfterModelUnavailable(reason).explanation.isEmpty
            )
        }
    }

    /// The gate is checked *before* a session is opened, so an unavailable
    /// model is a fast typed error rather than a slow framework failure.
    func testTheGateIsCheckedBeforeTheModelIsTouched() async {
        let intelligence = FoundationModelStyleIntelligence(timeout: 30) { .modelNotReady }
        do {
            _ = try await intelligence.understand("bowling then dessert", in: moment)
            XCTFail("an unavailable model must not produce a reading")
        } catch {
            XCTAssertEqual(error as? StyleIntelligenceError, .modelUnavailable(.modelNotReady))
        }
    }

    func testAnEmptyRequestIsRejectedBeforeTheGate() async {
        let intelligence = FoundationModelStyleIntelligence(timeout: 30) { .deviceNotEligible }
        do {
            _ = try await intelligence.understand("   ", in: moment)
            XCTFail("an empty request is not a reading")
        } catch {
            XCTAssertEqual(error as? StyleIntelligenceError, .emptyRequest)
        }
    }

    func testAnUnavailableModelAlsoBlocksFollowUps() async {
        let intelligence = FoundationModelStyleIntelligence(timeout: 30) { .appleIntelligenceNotEnabled }
        let look = LookContext(outfitID: UUID(), worn: [])
        do {
            _ = try await intelligence.interpretFollowUp("make it warmer", to: look, in: moment)
            XCTFail("an unavailable model must not produce a reading")
        } catch {
            XCTAssertEqual(error as? StyleIntelligenceError, .modelUnavailable(.appleIntelligenceNotEnabled))
        }
    }

    // MARK: - The timeout

    func testAnAnswerThatArrivesInTimeIsReturned() async throws {
        let value = try await StyleIntelligenceTimeout.run(seconds: 5) { 42 }
        XCTAssertEqual(value, 42)
    }

    func testAnAnswerThatTakesTooLongBecomesATimeout() async {
        do {
            _ = try await StyleIntelligenceTimeout.run(seconds: 0.05) {
                try await Task.sleep(for: .seconds(10))
                return 42
            }
            XCTFail("a slow answer must not be waited on forever")
        } catch {
            XCTAssertEqual(error as? StyleIntelligenceError, .timedOut(seconds: 0.05))
        }
    }

    func testAFailureInsideTheOperationIsNotDisguisedAsATimeout() async {
        struct Boom: Error {}
        do {
            _ = try await StyleIntelligenceTimeout.run(seconds: 5) { throw Boom() }
            XCTFail("the operation threw")
        } catch {
            XCTAssertTrue(error is Boom)
        }
    }

    // MARK: - Mapping what the model decoded

    private var fullReading: ModelRequestReading {
        ModelRequestReading(
            activities: ["bowling", "dessert"],
            occasion: "",
            movement: [.reaching, .sittingAfterEating],
            bodyState: [.bloated],
            comfort: [.looseWaistband],
            coverage: .stomachCovered,
            warmth: .notMentioned,
            effort: .notMentioned,
            intent: [.aLittleHot, .photoReady],
            ambiguousWords: ["hot"]
        )
    }

    private static let bar = "I'm bloated, want to look hot but not be thinking about my stomach, we're bowling and then getting dessert, and I'll probably take photos."

    func testAModelReadingKeepsTheUsersSentenceIntact() {
        let understanding = ModelReadingMapper.understanding(from: fullReading, of: Self.bar, in: moment)
        XCTAssertEqual(understanding.originalText, Self.bar)
        XCTAssertEqual(understanding.source, .onDeviceModel)
        XCTAssertTrue(understanding.source.isModelBacked)
        XCTAssertFalse(understanding.source.usedFallback)
    }

    func testAModelReadingBecomesEditableChips() throws {
        let understanding = ModelReadingMapper.understanding(from: fullReading, of: Self.bar, in: moment)
        let values = understanding.activeConstraints.map(\.value)
        XCTAssertTrue(values.contains(.bodyState(.bloated)))
        XCTAssertTrue(values.contains(.coverage(.coverStomach)))
        XCTAssertTrue(values.contains(.comfort(.looseWaistband)))
        XCTAssertTrue(values.contains(.intent(.aLittleHot)))
        XCTAssertTrue(values.contains(.movement(.sittingAfterEating)))

        for constraint in understanding.activeConstraints {
            XCTAssertFalse(constraint.isUserConfirmed, "a model reading is never a user's answer")
            XCTAssertFalse(constraint.explanation.isEmpty)
        }
    }

    func testNotMentionedNeverBecomesAConstraint() {
        let understanding = ModelReadingMapper.understanding(from: fullReading, of: Self.bar, in: moment)
        XCTAssertTrue(understanding.constraints(ofKind: .warmth).isEmpty)
        XCTAssertTrue(understanding.constraints(ofKind: .effortScope).isEmpty)
        XCTAssertTrue(understanding.constraints(ofKind: .occasion).isEmpty)
    }

    func testAWordTheModelFlaggedBecomesAQuestionWithRealOptions() throws {
        let understanding = ModelReadingMapper.understanding(from: fullReading, of: Self.bar, in: moment)
        let ambiguity = try XCTUnwrap(understanding.ambiguities.first)
        XCTAssertEqual(ambiguity.phrase, "hot")
        XCTAssertTrue(ambiguity.candidates.contains(.warmth(.hot)))
        XCTAssertTrue(ambiguity.candidates.contains(.intent(.aLittleHot)))
    }

    func testActivitiesTheModelNamesKeepTheirOrderAndPickUpTheirDemands() throws {
        let understanding = ModelReadingMapper.understanding(from: fullReading, of: Self.bar, in: moment)
        XCTAssertEqual(understanding.activities.map(\.name), ["bowling", "dessert"])
        XCTAssertEqual(understanding.activities.map(\.order), [0, 1])
        XCTAssertTrue(understanding.impliedMovementDemands.contains(.bending))
        XCTAssertEqual(understanding.joinedActivityName, "bowling, then dessert")
    }

    func testNothingIsQuotedThatTheUserDidNotWrite() {
        var reading = fullReading
        reading.activities = ["paragliding"]
        let understanding = ModelReadingMapper.understanding(from: reading, of: Self.bar, in: moment)
        for constraint in understanding.activeConstraints where constraint.evidence.isQuoted {
            XCTAssertTrue(
                Self.bar.localizedCaseInsensitiveContains(constraint.evidence.quotedPhrase),
                "quoted \u{201C}\(constraint.evidence.quotedPhrase)\u{201D} is not in what the user wrote"
            )
        }
        // The model invented a word; it is recorded as a reading, not a quote.
        let activity = understanding.activities.first
        XCTAssertEqual(activity?.name, "paragliding")
        XCTAssertEqual(activity?.confidence, .medium)
        XCTAssertFalse(activity?.evidence.isQuoted ?? true)
    }

    func testAModelReadingScopesBodyStateToTheSessionToo() {
        let understanding = ModelReadingMapper.understanding(from: fullReading, of: Self.bar, in: moment)
        let calendar = Calendar(identifier: .gregorian)
        let overrides = understanding.sessionOverrides(now: now, calendar: calendar)
        XCTAssertTrue(overrides.contains { $0.subject == .bodyState })
        XCTAssertTrue(overrides.allSatisfy { $0.expiresAt > now })
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        XCTAssertTrue(overrides.allSatisfy { $0.hasExpired(at: tomorrow) })
    }

    // MARK: - Mapping a follow-up the model decoded

    private func look() -> LookContext {
        LookContext(
            outfitID: UUID(),
            worn: [
                .init(itemID: UUID(), slot: .mainGarment, role: .trousers, displayName: "black trousers"),
                .init(itemID: UUID(), slot: .footSystem, role: .shoes, displayName: "white sneakers")
            ]
        )
    }

    func testAModelAdjustmentBecomesAnAxisAndADirection() {
        let reading = ModelFollowUpReading(
            kind: .adjustTheWholeLook,
            axis: .warmth,
            direction: .more,
            slot: .notApplicable,
            keep: [.mainGarment],
            question: .notApplicable
        )
        let understanding = ModelReadingMapper.followUp(from: reading, of: "warmer, keep the trousers", to: look(), in: moment)
        XCTAssertEqual(understanding.intent, .adjust(axis: .warmth, direction: .more))
        XCTAssertEqual(understanding.pinnedSlots, [.mainGarment])
        XCTAssertFalse(understanding.addedConstraints.isEmpty)
        XCTAssertEqual(understanding.source, .onDeviceModel)
    }

    /// An adjustment with no axis is not an adjustment. Inventing one would put
    /// a change on screen the user never asked for.
    func testAnAdjustmentWithNoAxisIsUnclearRatherThanInvented() {
        let reading = ModelFollowUpReading(
            kind: .adjustTheWholeLook,
            axis: .notApplicable,
            direction: .notApplicable,
            slot: .notApplicable,
            keep: [],
            question: .notApplicable
        )
        let understanding = ModelReadingMapper.followUp(from: reading, of: "hmm", to: look(), in: moment)
        XCTAssertEqual(understanding.intent, .unclear)
        XCTAssertTrue(understanding.needsClarification)
        XCTAssertTrue(understanding.addedConstraints.isEmpty)
    }

    func testAModelReplacementNamesExactlyOneSlot() {
        let reading = ModelFollowUpReading(
            kind: .replaceOnePiece,
            axis: .notApplicable,
            direction: .notApplicable,
            slot: .shoesAndSocks,
            keep: [],
            question: .notApplicable
        )
        let understanding = ModelReadingMapper.followUp(from: reading, of: "different shoes", to: look(), in: moment)
        XCTAssertEqual(understanding.intent, .replace(slot: .footSystem))
        XCTAssertEqual(understanding.targetedSlot, .footSystem)
    }

    func testAModelQuestionIsReadOnly() {
        let reading = ModelFollowUpReading(
            kind: .askAQuestion,
            axis: .notApplicable,
            direction: .notApplicable,
            slot: .notApplicable,
            keep: [],
            question: .whatMightNotWork
        )
        let understanding = ModelReadingMapper.followUp(from: reading, of: "what fails if I sit?", to: look(), in: moment)
        XCTAssertEqual(understanding.intent, .interrogate(question: .failureModes))
        XCTAssertTrue(understanding.isReadOnly)
    }

    func testAQuestionWithNothingBehindItIsUnclear() {
        let reading = ModelFollowUpReading(
            kind: .askAQuestion,
            axis: .notApplicable,
            direction: .notApplicable,
            slot: .notApplicable,
            keep: [],
            question: .notApplicable
        )
        let understanding = ModelReadingMapper.followUp(from: reading, of: "?", to: look(), in: moment)
        XCTAssertEqual(understanding.intent, .unclear)
    }

    // MARK: - Every model word maps to a product word

    func testTheModelsVocabularyMapsOntoTheDomainsWithoutGaps() {
        // A case added to one enum and forgotten in the other would be a silent
        // mistranslation, so every bridge is walked.
        XCTAssertEqual(ModelMovement.standingForALongTime.demand, .standingLong)
        XCTAssertEqual(ModelBodyState.wantingToFeelHeldIn.signal, .wantingCompression)
        XCTAssertEqual(ModelBodyState.avoidingAnythingTight.signal, .avoidingCompression)
        XCTAssertEqual(ModelComfort.nothingItchy.priority, .noItch)
        XCTAssertEqual(ModelComfort.noAdhesives.priority, .noAdhesive)
        XCTAssertEqual(ModelIntent.blendIn.styleIntent, .invisible)
        XCTAssertEqual(ModelIntent.freeToMove.styleIntent, .physicallyUnrestricted)
        XCTAssertEqual(ModelWarmth.changesThroughTheDay.need, .variableNeedsLayers)
        XCTAssertEqual(ModelEffort.theFullLook.scope, .fullLook)
        XCTAssertEqual(ModelSlot.shoesAndSocks.slot, .footSystem)
        XCTAssertEqual(ModelAxis.freedomToMove.axis, .movement)
        XCTAssertEqual(ModelQuestion.whatItNeedsUnderneath.kind, .dependencies)

        XCTAssertNil(ModelWarmth.notMentioned.need)
        XCTAssertNil(ModelCoverage.notMentioned.preference)
        XCTAssertNil(ModelEffort.notMentioned.scope)
        XCTAssertNil(ModelSlot.notApplicable.slot)
        XCTAssertNil(ModelAxis.notApplicable.axis)
        XCTAssertNil(ModelDirection.notApplicable.direction)
        XCTAssertNil(ModelQuestion.notApplicable.kind)
    }

    // MARK: - Prompts

    func testThePromptCarriesTheUsersSentenceUnedited() {
        let prompt = FoundationModelStyleIntelligence.requestPrompt(for: Self.bar, in: moment)
        XCTAssertTrue(prompt.contains(Self.bar))
    }

    func testTheInstructionsStayShortEnoughForTheOnDeviceContextWindow() {
        XCTAssertLessThan(FoundationModelStyleIntelligence.requestInstructions.count, 700)
        XCTAssertLessThan(FoundationModelStyleIntelligence.followUpInstructions.count, 400)
    }
}
