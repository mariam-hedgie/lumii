import XCTest
@testable import Lumii

/// "make it warmer" is not a request for an outfit. It is a request to change
/// one, and it only means anything relative to the look on screen.
final class FollowUpUnderstandingTests: XCTestCase {

    private let parser = DeterministicStyleIntelligence()
    private let now = Date(timeIntervalSinceReferenceDate: 780_000_000)
    private var moment: RequestMoment {
        RequestMoment(now: now, calendar: Calendar(identifier: .gregorian))
    }

    private let outfitID = UUID()

    private func look(originating: StyleUnderstanding? = nil) -> LookContext {
        LookContext(
            outfitID: outfitID,
            worn: [
                .init(itemID: UUID(), slot: .foundation, role: .bra, displayName: "smooth t-shirt bra"),
                .init(itemID: UUID(), slot: .mainGarment, role: .trousers, displayName: "black wide-leg trousers"),
                .init(itemID: UUID(), slot: .functionalLayer, role: .outerLayer, displayName: "cropped denim jacket"),
                .init(itemID: UUID(), slot: .footSystem, role: .shoes, displayName: "white sneakers")
            ],
            originatingUnderstanding: originating
        )
    }

    private func read(_ text: String, against context: LookContext? = nil) throws -> FollowUpUnderstanding {
        try parser.followUpReading(of: text, to: context ?? look(), in: moment)
    }

    // MARK: - Pinning and adjusting at once

    func testKeepingOnePieceAndMovingTheRestAreBothRead() throws {
        let understanding = try read("keep the trousers but make it warmer")
        XCTAssertEqual(understanding.intent, .adjust(axis: .warmth, direction: .more))
        XCTAssertEqual(understanding.pinnedSlots, [.mainGarment])
        XCTAssertEqual(understanding.outfitID, outfitID)
        XCTAssertEqual(understanding.originalText, "keep the trousers but make it warmer")
    }

    func testWarmerStepsOffTheWarmthTheRequestAlreadyHad() throws {
        let originating = try parser.reading(of: "it's chilly out", in: moment)
        XCTAssertTrue(originating.constraints(ofKind: .warmth).map(\.value).contains(.warmth(.cool)))

        let understanding = try read("make it warmer", against: look(originating: originating))
        let warmth = understanding.addedConstraints.compactMap { constraint -> WarmthNeed? in
            if case .warmth(let need) = constraint.value { return need } else { return nil }
        }
        XCTAssertEqual(warmth, [.cold], "one notch warmer than dressing for cool")
    }

    func testLighterStepsTheOtherWay() throws {
        let originating = try parser.reading(of: "it's chilly out", in: moment)
        let understanding = try read("lighter", against: look(originating: originating))
        let warmth = understanding.addedConstraints.compactMap { constraint -> WarmthNeed? in
            if case .warmth(let need) = constraint.value { return need } else { return nil }
        }
        XCTAssertEqual(warmth, [.mild])
    }

    // MARK: - One slot at a time

    func testAskingForSomethingElseChangesOnlyThatSlot() throws {
        let understanding = try read("different shoes")
        XCTAssertEqual(understanding.intent, .replace(slot: .footSystem))
        XCTAssertEqual(understanding.targetedSlot, .footSystem)
        XCTAssertTrue(understanding.pinnedSlots.isEmpty)
    }

    func testLosingAPieceIsARemovalNotAReplacement() throws {
        let understanding = try read("lose the jacket")
        XCTAssertEqual(understanding.intent, .remove(slot: .functionalLayer))
    }

    func testAPieceIsResolvedByWhatTheUserCallsItInThisLook() throws {
        // "denim" is the word for the jacket here, not for a pair of jeans.
        let understanding = try read("lose the denim jacket")
        XCTAssertEqual(understanding.intent, .remove(slot: .functionalLayer))
    }

    func testKeepingAPieceOnItsOwnIsAPin() throws {
        let understanding = try read("keep the trousers")
        XCTAssertEqual(understanding.intent, .pin(slot: .mainGarment))
        XCTAssertEqual(understanding.pinnedSlots, [.mainGarment])
    }

    // MARK: - Questions never change the look

    func testAQuestionAboutFailureIsReadOnly() throws {
        let understanding = try read("what fails if I sit down?")
        XCTAssertEqual(understanding.intent, .interrogate(question: .failureModes))
        XCTAssertTrue(understanding.isReadOnly)
        XCTAssertTrue(understanding.addedConstraints.isEmpty)
    }

    func testAQuestionAboutReasoningIsReadOnly() throws {
        let understanding = try read("why this jacket?")
        XCTAssertEqual(understanding.intent, .interrogate(question: .reasoning))
        XCTAssertTrue(understanding.isReadOnly)
    }

    func testAQuestionAboutWhatGoesUnderneathIsReadOnly() throws {
        let understanding = try read("what bra do I need?")
        XCTAssertEqual(understanding.intent, .interrogate(question: .dependencies))
        XCTAssertTrue(understanding.isReadOnly)
    }

    func testAQuestionAboutTheWeatherIsReadOnly() throws {
        let understanding = try read("will I be warm enough?")
        XCTAssertEqual(understanding.intent, .interrogate(question: .weatherFit))
        XCTAssertTrue(understanding.isReadOnly)
    }

    // MARK: - Not knowing

    func testAnUnreadableFollowUpAsksRatherThanActs() throws {
        let understanding = try read("hmm")
        XCTAssertEqual(understanding.intent, .unclear)
        XCTAssertTrue(understanding.needsClarification)
        XCTAssertNil(understanding.targetedSlot)
    }

    func testAnEmptyFollowUpIsAnError() {
        XCTAssertThrowsError(try read("  ")) { error in
            XCTAssertEqual(error as? StyleIntelligenceError, .emptyRequest)
        }
    }

    // MARK: - Session scoping still holds

    func testConstraintsAFollowUpAddsAreNeverUserConfirmed() throws {
        let understanding = try read("more covered")
        XCTAssertFalse(understanding.addedConstraints.isEmpty)
        for constraint in understanding.addedConstraints {
            XCTAssertFalse(constraint.isUserConfirmed)
            XCTAssertFalse(constraint.explanation.isEmpty)
        }
        XCTAssertEqual(understanding.unreviewedConstraints.count, understanding.addedConstraints.count)
    }

    func testTheParserNamesItselfAsTheSource() throws {
        let understanding = try read("make it warmer")
        XCTAssertEqual(understanding.source, .deterministicRules)
    }
}
