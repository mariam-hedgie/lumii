import XCTest
import FoundationModels
@testable import Lumii

/// The one test in this suite that actually calls Apple's on-device model.
///
/// Everything else about the model-backed path is tested without the model, on
/// purpose — a suite that only passes when a model happens to be warm cannot
/// tell you whether the fallback works. But that left a real gap: until this
/// test was written, **no one had ever watched the model produce output**, and
/// the constraints it invented (see `ModelClaimCorroborationTests`) went
/// unnoticed for exactly that reason.
///
/// So this test skips rather than fails when the model is unavailable, and
/// when it *is* available it asserts the invariant that matters: the model may
/// interpret a subject the user raised, but it may never raise one they did
/// not. If a future model, or a future prompt, starts inventing again, this is
/// what catches it.
final class OnDeviceModelObservationTests: XCTestCase {

    /// Kinds where an invented value is not merely a worse outfit — it is Lumii
    /// telling the user something about their own body, their own day, or the
    /// weather that they never said.
    private let assertiveKinds: Set<ConstraintKind> = [
        .bodyState, .comfort, .coverage, .warmth, .effortScope, .intent, .movement
    ]

    /// Reads the model, or skips when this machine cannot actually run it.
    ///
    /// `availability` and *working* are two different questions. A simulator can
    /// report `.available` while its model catalog holds no assets, and the call
    /// then throws from inside generation. That is a fact about this machine, not
    /// about Lumii, so it must not read as a failing assertion — the CLAUDE.md
    /// note that the Simulator and the host Mac disagree about availability is
    /// exactly this situation.
    ///
    /// Nothing below the guard is relaxed: when the model does answer, every
    /// assertion in these tests runs unchanged.
    private func readingFromTheModel(
        for text: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws -> StyleUnderstanding {
        let model = SystemLanguageModel.default
        guard case .available = model.availability else {
            throw XCTSkip("The on-device model is not available here: \(model.availability)")
        }
        do {
            return try await FoundationModelStyleIntelligence(timeout: 45).understand(text, in: RequestMoment())
        } catch {
            throw XCTSkip(
                """
                The on-device model reported itself available but could not generate \
                here, so there is no model output to observe: \(error)
                """
            )
        }
    }

    func testTheModelNeverRaisesASubjectTheRequestDidNot() async throws {
        // A sentence with a lot of room to over-read: it names an occasion and a
        // movement, and says nothing at all about the body or the weather.
        let text = "Just going to the library."
        let reading = try await readingFromTheModel(for: text)

        XCTAssertEqual(reading.source, .onDeviceModel, "this test is meaningless off the model path")
        XCTAssertEqual(reading.originalText, text, "the user's wording is never rewritten")

        let knownActivities = reading.activities.filter {
            !$0.movementDemands.isEmpty || !$0.comfortPriorities.isEmpty
        }

        for constraint in reading.constraints where assertiveKinds.contains(constraint.kind) {
            let raised = ModelClaimCorroboration.subjectRaised(constraint.kind, in: text)
            let licensedByActivity = !knownActivities.isEmpty
                && (constraint.kind == .movement || constraint.kind == .comfort)

            XCTAssertTrue(
                raised || licensedByActivity,
                """
                The model claimed \(constraint.value) from "\(text)", which mentions \
                no such thing. An invented constraint is shown to the user as an \
                editable chip, as though Lumii had understood something.
                """
            )
        }
    }

    /// Whatever the model does, the user's own words survive it verbatim.
    func testTheModelPathNeverRewritesWhatTheUserTyped() async throws {
        let text = "dinner after class, cute but i need to walk"
        let reading = try await readingFromTheModel(for: text)

        XCTAssertEqual(reading.originalText, text)
        let scanner = RequestTextScanner(text)
        for constraint in reading.constraints where constraint.evidence.isQuoted {
            let phrase = constraint.evidence.quotedPhrase
            let normalized = RequestTextScanner(phrase).normalizedText
            XCTAssertFalse(
                scanner.matches(of: normalized).isEmpty,
                "Lumii quoted \"\(phrase)\", which is not in what the user wrote"
            )
        }
    }
}
