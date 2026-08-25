import XCTest
@testable import Lumii

/// The gate between what the on-device model said and what Lumii repeats back
/// to the user as their own constraint.
///
/// Every case here is a transcript of something the real model actually did on
/// this machine, with the model available and answering in about two seconds.
/// They are regression tests for observed behaviour, not hypotheticals.
final class ModelClaimCorroborationTests: XCTestCase {

    private func constraint(_ value: ConstraintValue, _ confidence: Confidence = .medium) -> ExtractedConstraint {
        ExtractedConstraint(
            value: value,
            confidence: confidence,
            evidence: .structural("the model said so")
        )
    }

    private func corroborate(
        _ values: [ConstraintValue],
        against text: String,
        activities: [ExtractedActivity] = []
    ) -> (kept: [ConstraintValue], dropped: [ConstraintValue]) {
        let result = ModelClaimCorroboration.corroborate(
            values.map { constraint($0) },
            against: text,
            namedActivities: activities
        )
        return (result.kept.map(\.value), result.dropped.map(\.value))
    }

    private func activity(
        _ name: String,
        movement: [MovementDemand] = [],
        comfort: [ComfortPriority] = []
    ) -> ExtractedActivity {
        ExtractedActivity(
            name: name,
            order: 0,
            movementDemands: movement,
            comfortPriorities: comfort,
            confidence: .high,
            evidence: .structural("named")
        )
    }

    // MARK: - The observed failures

    /// Observed: "Just going to the library." produced `bodyState: tired`.
    /// The sentence says nothing whatever about how the person feels.
    func testAClaimAboutTheBodyIsDroppedWhenTheRequestNeverMentionsTheBody() {
        let result = corroborate([.bodyState(.tired)], against: "Just going to the library.")

        XCTAssertTrue(result.kept.isEmpty)
        XCTAssertEqual(result.dropped, [.bodyState(.tired)])
    }

    /// Observed: the same sentence produced `intent: workAppropriate`. A
    /// library is not a claim about how someone wants to come across.
    func testAClaimAboutHowTheUserWantsToLookIsDroppedWhenTheyDidNotSay() {
        let result = corroborate([.intent(.workAppropriate)], against: "Just going to the library.")

        XCTAssertEqual(result.dropped, [.intent(.workAppropriate)])
    }

    /// Observed: "Dinner after class, cute but I need to walk, and it might
    /// rain later." produced `warmth: hot`. Inventing weather is specifically
    /// forbidden, and this one is also wrong.
    func testAWeatherClaimIsDroppedWhenTheRequestNeverMentionsTheWeather() {
        let result = corroborate([.warmth(.hot)], against: "Bowling then dessert.")

        XCTAssertTrue(result.kept.isEmpty)
        XCTAssertEqual(result.dropped, [.warmth(.hot)])
    }

    /// Observed: "Work all day then drinks, I want to be warm later." produced
    /// an `occasion` of the literal string "notMentioned" — a schema
    /// placeholder from a sibling enum leaking into a free-text field, which
    /// would have been shown to the user as a chip reading "notMentioned".
    func testSchemaPlaceholdersAreNotTreatedAsSomethingTheUserSaid() {
        for leak in ["notMentioned", "not applicable", "N/A", "none", "unknown", "  "] {
            XCTAssertTrue(
                ModelClaimCorroboration.isPlaceholder(leak),
                "\(leak) is the schema saying nothing, not the user naming an occasion"
            )
        }
        XCTAssertFalse(ModelClaimCorroboration.isPlaceholder("Dinner"))
        XCTAssertFalse(ModelClaimCorroboration.isPlaceholder("a friend's wedding"))
    }

    // MARK: - What must survive

    /// The gate must not become a second parser that throws away good readings.
    /// A subject the user genuinely raised stays.
    func testAClaimAboutASubjectTheUserRaisedSurvives() {
        let result = corroborate(
            [.bodyState(.bloated)],
            against: "I'm so bloated today, nothing tight."
        )

        XCTAssertEqual(result.kept, [.bodyState(.bloated)])
        XCTAssertTrue(result.dropped.isEmpty)
    }

    /// A named occasion is not an assertion about the person, so it passes
    /// through untouched.
    func testANamedOccasionIsNeverGated() {
        let result = corroborate([.occasion("Dinner")], against: "Dinner after class.")

        XCTAssertEqual(result.kept, [.occasion("Dinner")])
    }

    /// "Dinner" really does mean sitting after eating. That is a rule Lumii
    /// owns, so an activity with a known profile licenses its own demands.
    func testAnActivityWithAKnownProfileLicensesTheDemandsItCarries() {
        let result = corroborate(
            [.movement(.sittingAfterEating)],
            against: "Dinner after class.",
            activities: [activity("dinner", movement: [.sittingAfterEating], comfort: [.looseWaistband])]
        )

        XCTAssertEqual(result.kept, [.movement(.sittingAfterEating)])
    }

    /// Observed: the model named "going" as an activity for "Just going to the
    /// library." and that licensed `movement: walking` and
    /// `comfort: breathable`. An activity Lumii knows nothing about is just a
    /// word, and must license nothing.
    func testAnActivityWithNoKnownProfileLicensesNothing() {
        let result = corroborate(
            [.comfort(.breathable)],
            against: "Just going to the library.",
            activities: [activity("going")]
        )

        XCTAssertTrue(result.kept.isEmpty, "an unrecognised activity is not evidence")
        XCTAssertEqual(result.dropped, [.comfort(.breathable)])
    }

    // MARK: - A quote outranks an inference

    /// On a single-valued axis, a reading anchored to the user's own word beats
    /// an unanchored model value that contradicts it.
    func testADirectlyQuotedReadingOverrulesAContradictingModelValue() {
        let text = "It's freezing out."
        guard let anchored = ModelClaimCorroboration.directReading(of: .warmth, in: text) else {
            return XCTFail("the lexicon should read the weather out of \(text)")
        }
        XCTAssertNotEqual(anchored, .warmth(.hot))

        let result = corroborate([.warmth(.hot)], against: text)
        XCTAssertEqual(result.dropped, [.warmth(.hot)], "the user's own word wins")
    }

    /// The overrule applies only when the two actually disagree.
    func testAModelValueThatAgreesWithTheQuotedReadingIsKept() {
        let text = "It's freezing out."
        guard let anchored = ModelClaimCorroboration.directReading(of: .warmth, in: text) else {
            return XCTFail("the lexicon should read the weather out of \(text)")
        }

        let result = corroborate([anchored], against: text)
        XCTAssertEqual(result.kept, [anchored])
    }

    // MARK: - The subject test itself

    func testSubjectRaisedFindsTheSubjectsTheRequestActuallyMentions() {
        XCTAssertTrue(ModelClaimCorroboration.subjectRaised(.bodyState, in: "I'm so bloated today"))
        XCTAssertFalse(ModelClaimCorroboration.subjectRaised(.bodyState, in: "Just going to the library."))
        XCTAssertTrue(ModelClaimCorroboration.subjectRaised(.warmth, in: "It's freezing out."))
        XCTAssertFalse(ModelClaimCorroboration.subjectRaised(.warmth, in: "Bowling then dessert."))
    }

    func testAnEmptyRequestRaisesNoSubjectAtAll() {
        for kind in ConstraintKind.allCases {
            XCTAssertFalse(ModelClaimCorroboration.subjectRaised(kind, in: "   "))
        }
        XCTAssertNil(ModelClaimCorroboration.directReading(of: .warmth, in: "   "))
    }
}
