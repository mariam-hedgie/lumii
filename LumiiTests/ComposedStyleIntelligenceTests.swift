import XCTest
@testable import Lumii

/// The model is an enhancement, never a dependency — and the user is told which
/// one answered.
final class ComposedStyleIntelligenceTests: XCTestCase {

    private let now = Date(timeIntervalSinceReferenceDate: 780_000_000)
    private var moment: RequestMoment {
        RequestMoment(now: now, calendar: Calendar(identifier: .gregorian))
    }
    private static let request = "I'm bloated, we're bowling and then getting dessert."

    private func look() -> LookContext {
        LookContext(
            outfitID: UUID(),
            worn: [.init(itemID: UUID(), slot: .mainGarment, role: .trousers, displayName: "black trousers")]
        )
    }

    // MARK: - Stand-ins for a model that is not there

    /// A preferred path that always fails, in a way we choose.
    private struct FailingIntelligence: StyleIntelligence {
        let error: any Error

        func understand(_ text: String, in moment: RequestMoment) async throws -> StyleUnderstanding {
            throw error
        }

        func interpretFollowUp(
            _ text: String,
            to look: LookContext,
            in moment: RequestMoment
        ) async throws -> FollowUpUnderstanding {
            throw error
        }
    }

    /// A preferred path that answers, standing in for a warm on-device model.
    private struct AnsweringIntelligence: StyleIntelligence {
        func understand(_ text: String, in moment: RequestMoment) async throws -> StyleUnderstanding {
            StyleUnderstanding(
                originalText: text,
                constraints: [
                    ExtractedConstraint(
                        value: .intent(.playful),
                        confidence: .medium,
                        evidence: .structural("the model read this")
                    )
                ],
                source: .onDeviceModel,
                interpretedAt: moment.now
            )
        }

        func interpretFollowUp(
            _ text: String,
            to look: LookContext,
            in moment: RequestMoment
        ) async throws -> FollowUpUnderstanding {
            FollowUpUnderstanding(
                originalText: text,
                outfitID: look.outfitID,
                intent: .adjust(axis: .boldness, direction: .more),
                source: .onDeviceModel,
                interpretedAt: moment.now
            )
        }
    }

    private func composed(preferring error: any Error) -> ComposedStyleIntelligence {
        ComposedStyleIntelligence(
            preferred: FailingIntelligence(error: error),
            fallback: DeterministicStyleIntelligence()
        )
    }

    // MARK: - When the model answers

    func testAModelAnswerIsUsedAndLabelledAsOne() async throws {
        let intelligence = ComposedStyleIntelligence(
            preferred: AnsweringIntelligence(),
            fallback: DeterministicStyleIntelligence()
        )
        let understanding = try await intelligence.understand(Self.request, in: moment)
        XCTAssertEqual(understanding.source, .onDeviceModel)
        XCTAssertFalse(understanding.source.usedFallback)
        XCTAssertEqual(understanding.activeConstraints.map(\.value), [.intent(.playful)])
        XCTAssertEqual(understanding.source.explanation, "Read on your device by Apple Intelligence.")
    }

    // MARK: - When it does not

    func testAnUnavailableModelFallsBackAndSaysWhy() async throws {
        let intelligence = composed(preferring: StyleIntelligenceError.modelUnavailable(.deviceNotEligible))
        let understanding = try await intelligence.understand(Self.request, in: moment)

        XCTAssertEqual(understanding.source, .deterministicAfterModelUnavailable(.deviceNotEligible))
        XCTAssertTrue(understanding.source.usedFallback)
        XCTAssertFalse(understanding.source.isModelBacked)
        XCTAssertTrue(understanding.source.explanation.contains("this device can't run Apple Intelligence"))
    }

    func testASlowModelFallsBackAndSaysHowLongItWaited() async throws {
        let intelligence = composed(preferring: StyleIntelligenceError.timedOut(seconds: 8))
        let understanding = try await intelligence.understand(Self.request, in: moment)

        XCTAssertEqual(understanding.source, .deterministicAfterModelTimeout(seconds: 8))
        XCTAssertTrue(understanding.source.explanation.contains("8s"))
    }

    func testAFailingModelFallsBackAndSaysSo() async throws {
        struct Boom: Error {}
        let intelligence = composed(preferring: Boom())
        let understanding = try await intelligence.understand(Self.request, in: moment)

        XCTAssertTrue(understanding.source.usedFallback)
        if case .deterministicAfterModelError = understanding.source {} else {
            XCTFail("expected a recorded model error, got \(understanding.source)")
        }
    }

    func testACancelledModelCallIsRecordedAsSuch() async throws {
        let intelligence = composed(preferring: CancellationError())
        let understanding = try await intelligence.understand(Self.request, in: moment)
        XCTAssertEqual(understanding.source, .deterministicAfterModelError("cancelled"))
    }

    /// The fallback reading has to be a real reading, not an empty shell that
    /// merely avoids crashing.
    func testTheFallbackReadingIsTheFullDeterministicOne() async throws {
        let intelligence = composed(preferring: StyleIntelligenceError.modelUnavailable(.modelNotReady))
        let understanding = try await intelligence.understand(Self.request, in: moment)

        XCTAssertEqual(understanding.originalText, Self.request)
        XCTAssertEqual(understanding.activities.map(\.name), ["bowling", "dessert"])
        XCTAssertTrue(understanding.constraints(ofKind: .bodyState).map(\.value).contains(.bodyState(.bloated)))

        let direct = try DeterministicStyleIntelligence().reading(of: Self.request, in: moment)
        XCTAssertEqual(
            understanding.activeConstraints.map(\.value),
            direct.activeConstraints.map(\.value)
        )
    }

    // MARK: - Follow-ups fall back too

    func testAFollowUpFallsBackAndRecordsWhy() async throws {
        let intelligence = composed(preferring: StyleIntelligenceError.modelUnavailable(.appleIntelligenceNotEnabled))
        let understanding = try await intelligence.interpretFollowUp("make it warmer", to: look(), in: moment)

        XCTAssertEqual(understanding.intent, .adjust(axis: .warmth, direction: .more))
        XCTAssertEqual(understanding.source, .deterministicAfterModelUnavailable(.appleIntelligenceNotEnabled))
        XCTAssertTrue(understanding.source.usedFallback)
    }

    func testAModelFollowUpAnswerIsUsedAsIs() async throws {
        let intelligence = ComposedStyleIntelligence(
            preferred: AnsweringIntelligence(),
            fallback: DeterministicStyleIntelligence()
        )
        let understanding = try await intelligence.interpretFollowUp("less basic", to: look(), in: moment)
        XCTAssertEqual(understanding.source, .onDeviceModel)
        XCTAssertEqual(understanding.intent, .adjust(axis: .boldness, direction: .more))
    }

    // MARK: - Not everything is a model failure

    func testAnEmptyRequestIsNotDisguisedAsAModelFailure() async {
        let intelligence = composed(preferring: StyleIntelligenceError.emptyRequest)
        do {
            _ = try await intelligence.understand("   ", in: moment)
            XCTFail("an empty request is not a reading")
        } catch {
            XCTAssertEqual(error as? StyleIntelligenceError, .emptyRequest)
        }
    }

    // MARK: - The default assembly

    func testTheDefaultAssemblyAlwaysProducesAReading() async throws {
        // Whatever this machine's Apple Intelligence state is, this must work.
        let understanding = try await ComposedStyleIntelligence.onDevice(timeout: 5)
            .understand(Self.request, in: moment)
        // Only properties that hold on *both* paths are asserted, so this test
        // says the same thing whether or not Apple Intelligence is on here.
        XCTAssertEqual(understanding.originalText, Self.request)
        XCTAssertFalse(understanding.source.explanation.isEmpty)
    }
}
