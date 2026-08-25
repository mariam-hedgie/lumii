import XCTest
@testable import Lumii

/// The rules parser is pure and fast, so it is tested hard: it is the thing
/// that has to be right when the on-device model is unavailable, and it is the
/// only reading a user without Apple Intelligence will ever see.
final class DeterministicStyleIntelligenceTests: XCTestCase {

    private let parser = DeterministicStyleIntelligence()
    private let now = Date(timeIntervalSinceReferenceDate: 780_000_000)
    private var moment: RequestMoment {
        RequestMoment(now: now, calendar: Calendar(identifier: .gregorian))
    }

    private func read(_ text: String) throws -> StyleUnderstanding {
        try parser.reading(of: text, in: moment)
    }

    // MARK: - The sentence the product has to survive

    private static let bar = "I'm bloated, want to look hot but not be thinking about my stomach, we're bowling and then getting dessert, and I'll probably take photos."

    func testTheBarSentenceReadsTheBodyStateTheUserActuallyStated() throws {
        let understanding = try read(Self.bar)
        let bodyState = understanding.constraints(ofKind: .bodyState).map(\.value)
        XCTAssertTrue(bodyState.contains(.bodyState(.bloated)))
    }

    func testTheBarSentenceReadsTheExclusionAsAWishNotANegation() throws {
        let understanding = try read(Self.bar)
        // "not be thinking about my stomach" is a request, not a rejection.
        // Reading the "not" as a negation would flip it into an exclusion.
        XCTAssertTrue(understanding.exclusions.isEmpty, "the sentence rules nothing out")

        let coverage = understanding.constraints(ofKind: .coverage).map(\.value)
        XCTAssertTrue(coverage.contains(.coverage(.coverStomach)))

        let comfort = understanding.constraints(ofKind: .comfort).map(\.value)
        XCTAssertTrue(comfort.contains(.comfort(.noTightBand)))
        XCTAssertTrue(comfort.contains(.comfort(.looseWaistband)))
    }

    /// The load-bearing one. "hot" here is a wish about how she looks. Reading
    /// it as the weather would put a coat on her.
    func testHotInTheBarSentenceIsNeverReadAsTheWeather() throws {
        let understanding = try read(Self.bar)
        XCTAssertTrue(
            understanding.constraints(ofKind: .warmth).isEmpty,
            "nothing in the sentence is about temperature"
        )

        let intents = understanding.constraints(ofKind: .intent)
        let hot = try XCTUnwrap(intents.first { $0.value == .intent(.aLittleHot) })
        XCTAssertTrue(hot.isAmbiguous, "the other readings of \u{201C}hot\u{201D} must be carried, not discarded")
        XCTAssertTrue(hot.alternatives.contains(.warmth(.hot)))
        XCTAssertTrue(hot.needsCaveat, "a reading this contestable may not be stated as fact")
    }

    func testTheBarSentenceReadsTwoActivitiesInTheOrderTheyWereSaid() throws {
        let understanding = try read(Self.bar)
        XCTAssertEqual(understanding.activities.map(\.name), ["bowling", "dessert"])
        XCTAssertEqual(understanding.activities.map(\.order), [0, 1])
        XCTAssertEqual(understanding.joinedActivityName, "bowling, then dessert")
    }

    func testTheBarSentenceKeepsBothActivitiesMovementDemands() throws {
        let understanding = try read(Self.bar)
        let demands = understanding.impliedMovementDemands
        // Bowling: an arm swung forward, low over the floor, in front of people.
        XCTAssertTrue(demands.contains(.reaching))
        XCTAssertTrue(demands.contains(.bending))
        // Dessert: sitting down after eating, which is where waistbands are felt.
        XCTAssertTrue(demands.contains(.sittingAfterEating))
    }

    func testTheBarSentenceReadsThePhotoConsiderationAsAHedgedGuess() throws {
        let understanding = try read(Self.bar)
        let photo = try XCTUnwrap(
            understanding.constraints(ofKind: .intent).first { $0.value == .intent(.photoReady) }
        )
        XCTAssertEqual(photo.confidence, .medium, "\u{201C}probably\u{201D} is not a commitment")
        XCTAssertTrue(photo.needsCaveat)
    }

    func testTheBarSentenceIsPreservedWordForWord() throws {
        let understanding = try read(Self.bar)
        XCTAssertEqual(understanding.originalText, Self.bar)
        XCTAssertEqual(understanding.styleRequest(now: now).originalText, Self.bar)
    }

    func testEveryConstraintInTheBarSentenceCanExplainItself() throws {
        let understanding = try read(Self.bar)
        XCTAssertFalse(understanding.activeConstraints.isEmpty)
        for constraint in understanding.activeConstraints {
            XCTAssertFalse(constraint.explanation.isEmpty)
            XCTAssertFalse(constraint.accessibilityDescription.isEmpty)
            XCTAssertFalse(
                constraint.evidence.quotedPhrase.isEmpty,
                "\(constraint.value) should quote the user's own words"
            )
            XCTAssertTrue(
                Self.bar.localizedCaseInsensitiveContains(constraint.evidence.quotedPhrase),
                "quoted \u{201C}\(constraint.evidence.quotedPhrase)\u{201D} is not in what the user wrote"
            )
        }
    }

    // MARK: - Unknown is a correct answer

    func testABareAmbiguousWordBecomesAQuestionRatherThanAConstraint() throws {
        let understanding = try read("hot")
        XCTAssertTrue(understanding.activeConstraints.isEmpty, "\u{201C}hot\u{201D} alone settles nothing")
        XCTAssertEqual(understanding.ambiguities.count, 1)
        let ambiguity = try XCTUnwrap(understanding.ambiguities.first)
        XCTAssertEqual(ambiguity.candidates.count, 3)
        XCTAssertTrue(ambiguity.candidates.contains(.warmth(.hot)))
        XCTAssertTrue(ambiguity.candidates.contains(.bodyState(.runningHot)))
        XCTAssertTrue(ambiguity.candidates.contains(.intent(.aLittleHot)))
        XCTAssertEqual(understanding.openQuestions.count, 1)
    }

    func testResolvingAnAmbiguityTakesAnExplicitUserConfirmation() throws {
        let understanding = try read("hot")
        let ambiguity = try XCTUnwrap(understanding.ambiguities.first)
        let resolved = ambiguity.resolved(
            to: .intent(.aLittleHot),
            by: UserConfirmation(statement: "how I want to look", confirmedAt: now)
        )
        XCTAssertTrue(resolved.isUserConfirmed)
        XCTAssertEqual(resolved.confidence, .certain)
    }

    func testAWordAboutTheSpeakerIsNotReadAsAWordAboutTheWeather() throws {
        let mine = try read("I'm freezing")
        XCTAssertTrue(mine.constraints(ofKind: .bodyState).map(\.value).contains(.bodyState(.runningCold)))
        XCTAssertTrue(mine.constraints(ofKind: .warmth).isEmpty)

        let outside = try read("it's freezing out")
        XCTAssertTrue(outside.constraints(ofKind: .warmth).map(\.value).contains(.warmth(.cold)))
        XCTAssertTrue(outside.constraints(ofKind: .bodyState).isEmpty)
    }

    func testAnUnsettleableWordStaysAQuestionEvenWhenItCouldBeSettled() throws {
        // No cue either way: neither the speaker nor the weather is named.
        let understanding = try read("cold")
        XCTAssertEqual(understanding.ambiguities.count, 1)
        XCTAssertTrue(understanding.activeConstraints.isEmpty)
    }

    // MARK: - Negation

    func testSomethingRuledOutBecomesAnExclusionNotAConstraint() throws {
        let understanding = try read("not too dressy")
        XCTAssertTrue(understanding.constraints(ofKind: .intent).isEmpty)
        XCTAssertTrue(understanding.exclusions.map(\.excluded).contains(.intent(.preppyPolished)))
        XCTAssertFalse(try XCTUnwrap(understanding.exclusions.first).explanation.isEmpty)
    }

    /// A negation belongs to its own clause. Letting it reach across a comma
    /// silently deletes the next thing the user asked for.
    func testANegationDoesNotReachIntoTheNextClause() throws {
        let understanding = try read("not too dressy, quick, all day")
        XCTAssertTrue(
            understanding.constraints(ofKind: .effortScope).map(\.value).contains(.effortScope(.fastClothesAndShoes))
        )
        XCTAssertEqual(understanding.constraints(ofKind: .timeWindow).count, 1)
    }

    func testANegationDoesNotReachAcrossAConjunction() throws {
        let understanding = try read("not too dressy but breathable")
        XCTAssertTrue(understanding.constraints(ofKind: .comfort).map(\.value).contains(.comfort(.breathable)))
    }

    // MARK: - Hedging

    func testAHedgeWordLowersConfidenceWithoutDiscardingTheReading() throws {
        let flat = try read("taking photos")
        let hedged = try read("maybe taking photos")
        let flatConfidence = try XCTUnwrap(flat.constraints(ofKind: .intent).first).confidence
        let hedgedConfidence = try XCTUnwrap(hedged.constraints(ofKind: .intent).first).confidence
        XCTAssertGreaterThan(flatConfidence, hedgedConfidence)
    }

    // MARK: - Time

    func testALongDayIsReadAsALongDay() throws {
        let understanding = try read("out all day")
        let window = try XCTUnwrap(
            understanding.constraints(ofKind: .timeWindow).compactMap { constraint -> TimeWindow? in
                if case .timeWindow(let window) = constraint.value { return window } else { return nil }
            }.first
        )
        XCTAssertTrue(window.isLongDay)
    }

    func testAShortOutingIsNotReadAsALongDay() throws {
        let understanding = try read("out for a couple of hours")
        let window = try XCTUnwrap(
            understanding.constraints(ofKind: .timeWindow).compactMap { constraint -> TimeWindow? in
                if case .timeWindow(let window) = constraint.value { return window } else { return nil }
            }.first
        )
        XCTAssertFalse(window.isLongDay)
        XCTAssertEqual(window.duration, 3 * 3600, accuracy: 1)
    }

    // MARK: - Session scoping, the non-negotiable

    func testABodyStateBecomesAnOverrideThatExpiresRatherThanAnAttribute() throws {
        let understanding = try read(Self.bar)
        let calendar = Calendar(identifier: .gregorian)
        let overrides = understanding.sessionOverrides(now: now, calendar: calendar)

        let bodyStateOverride = try XCTUnwrap(overrides.first { $0.subject == .bodyState })
        XCTAssertTrue(bodyStateOverride.isActive(at: now))

        let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: now))
        XCTAssertTrue(bodyStateOverride.hasExpired(at: tomorrow), "\u{201C}bloated today\u{201D} must not survive the day")
        XCTAssertFalse(bodyStateOverride.isActive(at: tomorrow))
    }

    func testNothingTheParserProducesIsUserConfirmed() throws {
        let understanding = try read(Self.bar)
        for constraint in understanding.constraints {
            XCTAssertFalse(constraint.isUserConfirmed)
            XCTAssertNil(constraint.userConfirmation)
        }
        let folded = understanding.requestConstraints()
        XCTAssertTrue(folded.confirmedIntents.isEmpty)
        XCTAssertTrue(folded.bodyState.allSatisfy { !$0.isUserConfirmed })
        XCTAssertTrue(folded.comfortPriorities.allSatisfy { !$0.isUserConfirmed })
        XCTAssertNil(folded.coverage?.confirmedValue)
    }

    func testTheSessionCarriesTheUsersWholeSentenceNotTheExtraction() throws {
        let understanding = try read(Self.bar)
        let request = understanding.styleRequest(now: now)
        XCTAssertEqual(request.sessionContext.bodyStateWording?.originalText, Self.bar)
    }

    func testConfirmingAChipIsTheOnlyRouteToAnAuthoritativeValue() throws {
        let understanding = try read(Self.bar)
        let chip = try XCTUnwrap(understanding.constraints(ofKind: .bodyState).first)
        let confirmed = chip.confirmed(UserConfirmation(statement: "yes, bloated", confirmedAt: now))
        let updated = understanding.replacing(confirmed)

        let folded = updated.requestConstraints()
        let state = try XCTUnwrap(folded.bodyState.first)
        XCTAssertTrue(state.isUserConfirmed)
        XCTAssertEqual(state.provenance, .userConfirmed)
    }

    func testDismissingAChipRemovesItFromTheRequestButNotFromTheRecord() throws {
        let understanding = try read(Self.bar)
        let chip = try XCTUnwrap(understanding.constraints(ofKind: .coverage).first)
        let updated = understanding.replacing(chip.dismissed())

        XCTAssertTrue(updated.constraints(ofKind: .coverage).isEmpty)
        XCTAssertNil(updated.requestConstraints().coverage)
        XCTAssertEqual(updated.constraints.count, understanding.constraints.count, "the reading stays auditable")
    }

    // MARK: - Contract

    func testNoWordsIsAnErrorNotAnEmptyReading() {
        XCTAssertThrowsError(try read("   \n  ")) { error in
            XCTAssertEqual(error as? StyleIntelligenceError, .emptyRequest)
        }
    }

    func testAnUnreadableSentenceIsAnEmptyReadingNotAnError() throws {
        let understanding = try read("qwerty asdf zxcv")
        XCTAssertTrue(understanding.isEmpty)
        XCTAssertEqual(understanding.originalText, "qwerty asdf zxcv")
        XCTAssertEqual(understanding.source, .deterministicRules)
    }

    func testTheSameSentenceAlwaysReadsTheSameWay() throws {
        let first = try read(Self.bar)
        let second = try read(Self.bar)
        XCTAssertEqual(first.activeConstraints.map(\.value), second.activeConstraints.map(\.value))
        XCTAssertEqual(first.activeConstraints.map(\.confidence), second.activeConstraints.map(\.confidence))
        XCTAssertEqual(first.activities.map(\.name), second.activities.map(\.name))
    }

    func testTheParserNamesItselfAsTheSource() throws {
        let understanding = try read(Self.bar)
        XCTAssertEqual(understanding.source, .deterministicRules)
        XCTAssertFalse(understanding.source.usedFallback)
        XCTAssertFalse(understanding.source.isModelBacked)
    }

    // MARK: - Everyday sentences

    func testAWeatherSentenceReadsWarmthAndDistance() throws {
        let understanding = try read("It's freezing out and I'm walking a lot today.")
        XCTAssertTrue(understanding.constraints(ofKind: .warmth).map(\.value).contains(.warmth(.cold)))
        XCTAssertTrue(understanding.constraints(ofKind: .comfort).map(\.value).contains(.comfort(.shoesForDistance)))
        XCTAssertTrue(understanding.requestConstraints().warmthNeeds?.value.requiresWarmLayer == true)
    }

    func testOneRequestNamesOneOccasion() throws {
        let understanding = try read("work meeting this afternoon")
        XCTAssertEqual(understanding.constraints(ofKind: .occasion).count, 1)
    }

    func testAnActivityContributesItsOwnComfortRequirements() throws {
        let understanding = try read("flying to Lisbon")
        let comfort = understanding.constraints(ofKind: .comfort).map(\.value)
        XCTAssertTrue(comfort.contains(.comfort(.breathable)))
        XCTAssertTrue(comfort.contains(.comfort(.easyBathroomAccess)))
    }
}
