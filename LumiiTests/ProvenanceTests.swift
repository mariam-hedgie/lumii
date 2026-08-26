import XCTest
@testable import Lumii

/// The integrity rule: an inference is never stored as user-confirmed fact, and
/// the user's own wording is never overwritten.
final class ProvenanceTests: XCTestCase {

    // MARK: - Construction

    func testADerivedValueIsNeverUserConfirmed() {
        let fabric = Attributed<String>.derived("cotton", from: .imageInferred, confidence: .medium)

        XCTAssertEqual(fabric.value, "cotton")
        XCTAssertEqual(fabric.provenance, .imageInferred)
        XCTAssertEqual(fabric.confidence, .medium)
        XCTAssertFalse(fabric.isUserConfirmed)
        XCTAssertNil(fabric.confirmedValue)
        XCTAssertTrue(fabric.needsCaveat)
    }

    func testAnUnknownValueStatesItsIgnoranceRatherThanGuessing() {
        let opacity = Attributed<Opacity>.unknown(.opaque)

        XCTAssertEqual(opacity.provenance, .unknown)
        XCTAssertEqual(opacity.confidence, .unknown)
        XCTAssertFalse(opacity.isUserConfirmed)
        XCTAssertEqual(opacity.sourceExplanation, "not known yet")
    }

    func testOnlyAnExplicitConfirmationProducesUserConfirmedProvenance() {
        var fabric = Attributed<String>.derived("polyester", from: .retailerProvided, confidence: .high)
        XCTAssertNotEqual(fabric.provenance, .userConfirmed)

        fabric.confirm("cotton")

        XCTAssertEqual(fabric.value, "cotton")
        XCTAssertEqual(fabric.provenance, .userConfirmed)
        XCTAssertEqual(fabric.confidence, .certain)
        XCTAssertTrue(fabric.isUserConfirmed)
        XCTAssertEqual(fabric.confirmedValue, "cotton")
        XCTAssertFalse(fabric.needsCaveat)
    }

    // MARK: - The confirmation boundary

    func testAnInferenceOverwritesOnlyAValueTheUserHasNotConfirmed() {
        var opacity = Attributed<Opacity>.derived(.opaque, from: .imageInferred, confidence: .low)

        let outcome = opacity.propose(.semiSheer, from: .imageInferred, confidence: .medium)

        XCTAssertEqual(outcome, .applied)
        XCTAssertEqual(opacity.value, .semiSheer)
        XCTAssertNil(opacity.pendingProposal)
    }

    func testAnInferenceCannotOverwriteAUserConfirmedValue() {
        var opacity = Attributed<Opacity>.confirmed(.opaque)

        let outcome = opacity.propose(.sheer, from: .imageInferred, confidence: .high)

        XCTAssertEqual(outcome, .heldForReview)
        XCTAssertEqual(opacity.value, .opaque, "The user's answer must survive the inference.")
        XCTAssertEqual(opacity.provenance, .userConfirmed)
        XCTAssertTrue(opacity.isUserConfirmed)
        XCTAssertEqual(opacity.pendingProposal?.value, .sheer)
        XCTAssertEqual(opacity.pendingProposal?.provenance, .imageInferred)
    }

    func testAHeldProposalBecomesFactOnlyWhenTheUserAcceptsIt() {
        var opacity = Attributed<Opacity>.confirmed(.opaque)
        opacity.propose(.semiSheer, from: .imageInferred, confidence: .high)

        XCTAssertTrue(opacity.acceptPendingProposal())

        XCTAssertEqual(opacity.value, .semiSheer)
        XCTAssertEqual(opacity.provenance, .userConfirmed)
        XCTAssertNil(opacity.pendingProposal)
    }

    func testRejectingAHeldProposalLeavesTheConfirmedValueIntact() {
        var opacity = Attributed<Opacity>.confirmed(.opaque)
        opacity.propose(.sheer, from: .imageInferred, confidence: .high)

        XCTAssertTrue(opacity.rejectPendingProposal())

        XCTAssertEqual(opacity.value, .opaque)
        XCTAssertTrue(opacity.isUserConfirmed)
        XCTAssertNil(opacity.pendingProposal)
    }

    func testAcceptingWithNothingPendingDoesNothing() {
        var opacity = Attributed<Opacity>.confirmed(.opaque)

        XCTAssertFalse(opacity.acceptPendingProposal())
        XCTAssertFalse(opacity.rejectPendingProposal())
        XCTAssertEqual(opacity.value, .opaque)
    }

    func testEveryDerivedProvenanceMapsToANonAuthoritativeProvenance() {
        // The structural claim: `propose` takes a `DerivedProvenance`, and no
        // case of that enum can produce `userConfirmed`.
        for derived in DerivedProvenance.allCases {
            XCTAssertNotEqual(derived.provenance, .userConfirmed)
            XCTAssertFalse(derived.provenance.isAuthoritative)

            var attribute = Attributed<String>.unknown("")
            attribute.propose("x", from: derived, confidence: .certain)
            XCTAssertFalse(attribute.isUserConfirmed)
        }
    }

    func testTextInferredIsADerivedProvenanceThatNamesItsSourceHonestly() {
        // Lumii reads constraints out of sentences the user types. Before
        // `textInferred` existed those values were pinned to `.unknown`, which
        // was honest but said "not known yet" about something Lumii had in fact
        // just read. The case must name the source without ever implying the
        // user confirmed it.
        var warmth = Attributed<WarmthLevel>.unknown(.light)
        let outcome = warmth.propose(.warm, from: .textInferred, confidence: .medium)

        XCTAssertEqual(outcome, .applied)
        XCTAssertEqual(warmth.provenance, .textInferred)
        XCTAssertFalse(warmth.isUserConfirmed)
        XCTAssertFalse(warmth.provenance.isAuthoritative)
        XCTAssertEqual(warmth.sourceExplanation, "lumii read this from what you wrote")
    }

    func testAReadingOfTheUsersWordsCannotOverwriteWhatTheUserConfirmed() {
        var warmth = Attributed<WarmthLevel>.confirmed(.warm)

        let outcome = warmth.propose(.light, from: .textInferred, confidence: .high)

        XCTAssertEqual(outcome, .heldForReview)
        XCTAssertEqual(warmth.value, .warm)
        XCTAssertEqual(warmth.provenance, .userConfirmed)
        XCTAssertEqual(warmth.pendingProposal?.value, .light)
    }

    // MARK: - Persistence is a trust boundary too

    func testAConfirmedAttributeSurvivesAJSONRoundTrip() throws {
        let original = Attributed<String>.confirmed("dusty rose")
        let decoded = try JSONDecoder().decode(
            Attributed<String>.self,
            from: JSONEncoder().encode(original)
        )

        XCTAssertEqual(decoded, original)
        XCTAssertTrue(decoded.isUserConfirmed)
    }

    func testAStoredRecordCannotClaimUserConfirmationItsProvenanceDoesNotSupport() throws {
        let forged = Data("""
        {"value":"cotton","provenance":"imageInferred","confidence":"certain","isUserConfirmed":true}
        """.utf8)

        let decoded = try JSONDecoder().decode(Attributed<String>.self, from: forged)

        XCTAssertFalse(decoded.isUserConfirmed, "An inference must not become fact by going through JSON.")
        XCTAssertEqual(decoded.provenance, .imageInferred)
        XCTAssertLessThanOrEqual(decoded.confidence, .high)
        XCTAssertNil(decoded.confirmedValue)
    }

    func testAStoredRecordClaimingUserProvenanceWithoutConfirmationIsDemotedToUnknown() throws {
        let forged = Data("""
        {"value":"cotton","provenance":"userConfirmed","confidence":"certain","isUserConfirmed":false}
        """.utf8)

        let decoded = try JSONDecoder().decode(Attributed<String>.self, from: forged)

        XCTAssertFalse(decoded.isUserConfirmed)
        XCTAssertEqual(decoded.provenance, .unknown)
    }

    // MARK: - The user's wording

    func testATranslationNeverReplacesTheOriginalWording() {
        var note = UserWording("linty, so casual only")

        note.proposeTranslation("formality: casual; fabric picks up lint", from: .imageInferred, confidence: .medium)

        XCTAssertEqual(note.originalText, "linty, so casual only")
        XCTAssertEqual(note.quotable, "linty, so casual only")
        XCTAssertEqual(note.derivedRestatement?.text, "formality: casual; fabric picks up lint")
        XCTAssertEqual(note.derivedRestatement?.needsCaveat, true)
    }

    func testAConfirmedTranslationStillLeavesTheOriginalUntouched() {
        var note = UserWording("looks comfortable but hurts after dinner")

        note.confirmTranslation("comfortable standing, tight when seated after eating")

        XCTAssertEqual(note.originalText, "looks comfortable but hurts after dinner")
        XCTAssertEqual(note.derivedRestatement?.needsCaveat, false)
    }

    func testAnInferenceCannotOverwriteATranslationTheUserConfirmed() {
        var note = UserWording("dusty rose rather than pink")
        note.confirmTranslation("colour: dusty rose")

        let outcome = note.proposeTranslation("colour: pink", from: .imageInferred, confidence: .high)

        XCTAssertEqual(outcome, .heldForReview)
        XCTAssertEqual(note.derivedRestatement?.text, "colour: dusty rose")
        XCTAssertEqual(note.originalText, "dusty rose rather than pink")
    }

    // MARK: - On a closet item

    func testCapturedWarmthIsTreatedAsSomethingTheUserSaid() {
        let item = ClosetItem(name: "Cream cardigan", category: .layer, warmth: 3)

        XCTAssertEqual(item.warmth, 3)
        XCTAssertEqual(item.warmthAttribute?.provenance, .userConfirmed)
        XCTAssertTrue(item.warmthAttribute?.isUserConfirmed == true)
    }

    func testAnItemWithNoWarmthSaysZeroWithoutClaimingToKnow() {
        let item = ClosetItem(name: "Gold hoops", category: .accessory)

        XCTAssertEqual(item.warmth, 0)
        XCTAssertNil(item.warmthAttribute, "Absent warmth must stay absent, not become a confident zero.")
    }

    func testVisionProposalsOnACapturedItemAreHeldRatherThanApplied() {
        var item = ClosetItem(name: "White scoop", category: .top, warmth: 1)

        let outcome = item.attributes.warmth!.propose(.warm, from: .imageInferred, confidence: .high)

        XCTAssertEqual(outcome, .heldForReview)
        XCTAssertEqual(item.warmth, 1)
        XCTAssertTrue(item.attributes.hasProposalsHeldForReview)
    }

    func testAReviewCardCanSeeWhichDerivedAttributesStillNeedTheUser() {
        var attributes = GarmentAttributes()
        attributes.opacity = .derived(.semiSheer, from: .imageInferred, confidence: .low)
        attributes.formality = .confirmed(.casual)
        attributes.colors = [.derived(GarmentColor(name: "pink"), from: .imageInferred, confidence: .medium)]

        let pending = attributes.attributesAwaitingConfirmation

        XCTAssertTrue(pending.contains("opacity"))
        XCTAssertTrue(pending.contains("colour"))
        XCTAssertFalse(pending.contains("formality"))
    }

    func testFitNotesAreOnlyEverWrittenByTheUser() {
        var item = ClosetItem(name: "Dark jeans", category: .bottom)

        item.confirmFitNote("waistband folds when I'm bloated", bodyState: "bloated", situation: "sitting")

        XCTAssertEqual(item.fitNotes.count, 1)
        XCTAssertEqual(item.fitNotes[0].wording.originalText, "waistband folds when I'm bloated")
        XCTAssertEqual(item.fitNotes[0].bodyState, "bloated")
    }

    func testAClosetItemRoundTripsThroughJSONWithItsProvenanceIntact() throws {
        var item = ClosetItem(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Button-down",
            category: .top,
            roles: [.shirt, .overshirt, .waistLayer],
            warmth: 2,
            originalNote: "Great over a tank, sleeves catch on my watch."
        )
        item.attributes.opacity = .derived(.semiOpaque, from: .retailerProvided, confidence: .high)

        let decoded = try JSONDecoder().decode(ClosetItem.self, from: JSONEncoder().encode(item))

        XCTAssertEqual(decoded, item)
        XCTAssertEqual(decoded.originalNote, "Great over a tank, sleeves catch on my watch.")
        XCTAssertEqual(decoded.attributes.opacity?.provenance, .retailerProvided)
        XCTAssertFalse(decoded.attributes.opacity?.isUserConfirmed ?? true)
    }
}
