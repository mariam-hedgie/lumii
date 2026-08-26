import XCTest
@testable import Lumii

/// Lumii learns only from feedback the user released. Silence is not consent.
final class FeedbackLearningPermissionTests: XCTestCase {
    func testLocalOutfitRepositoryRoundTripsPrivateFeedback() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumii-feedback-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = LocalOutfitRepository(fileURL: directory.appendingPathComponent("outfits.json"))
        var feedback = WearFeedback(outfitID: UUID(), wasWorn: true, note: "comfortable all day")
        feedback.grantLearningPermission()

        try repository.saveFeedback(FeedbackLedger(entries: [feedback]))

        XCTAssertEqual(try repository.loadFeedback(), FeedbackLedger(entries: [feedback]))
    }


    func testFeedbackDefaultsToNotBeingLearnableFrom() {
        let feedback = WearFeedback(outfitID: UUID(), wasWorn: true, note: "great until the walk home")

        XCTAssertEqual(feedback.learningPermission, .notGranted)
        XCTAssertNil(LearnableFeedback(feedback), "Recorded is not the same as released.")
    }

    func testOnlyGrantedFeedbackCanBeWrappedAsLearnable() {
        var feedback = WearFeedback(outfitID: UUID(), wasWorn: true)

        XCTAssertNil(LearnableFeedback(feedback))

        feedback.grantLearningPermission()
        XCTAssertNotNil(LearnableFeedback(feedback))

        feedback.withdrawLearningPermission()
        XCTAssertNil(LearnableFeedback(feedback), "Withdrawing permission takes it back out of reach.")
    }

    func testAnExplicitExceptionIsNeverLearnableFrom() {
        var feedback = WearFeedback(outfitID: UUID(), wasWorn: false, note: "do not learn from this one")
        feedback.markAsException()

        XCTAssertEqual(feedback.learningPermission, .exception)
        XCTAssertNil(LearnableFeedback(feedback))
    }

    func testTheLedgerSeparatesWhatCanBeLearnedFromWhatCanBeShown() {
        let outfitID = UUID()
        var granted = WearFeedback(outfitID: outfitID, wasWorn: true, note: "loved it")
        granted.grantLearningPermission()
        var exception = WearFeedback(outfitID: outfitID, wasWorn: true, note: "only wore it for the photo")
        exception.markAsException()
        let silent = WearFeedback(outfitID: outfitID, wasWorn: false)

        var ledger = FeedbackLedger()
        ledger.record(granted)
        ledger.record(exception)
        ledger.record(silent)

        XCTAssertEqual(ledger.all.count, 3, "The user can see all of their own history.")
        XCTAssertEqual(ledger.learnable.map(\.id), [granted.id])
        XCTAssertEqual(ledger.exceptions.map(\.id), [exception.id])
        XCTAssertEqual(ledger.awaitingPermission.map(\.id), [silent.id])
    }

    func testRecordingTheSameFeedbackAgainReplacesItRatherThanDuplicating() {
        var feedback = WearFeedback(outfitID: UUID(), wasWorn: true)
        var ledger = FeedbackLedger()
        ledger.record(feedback)

        feedback.grantLearningPermission()
        ledger.record(feedback)

        XCTAssertEqual(ledger.all.count, 1)
        XCTAssertEqual(ledger.learnable.count, 1)
    }

    func testLearnableFeedbackForAnOutfitComesBackMostRecentFirst() {
        let outfitID = UUID()
        let base = Date(timeIntervalSinceReferenceDate: 780_000_000)
        var older = WearFeedback(outfitID: outfitID, recordedAt: base, wasWorn: true)
        older.grantLearningPermission()
        var newer = WearFeedback(outfitID: outfitID, recordedAt: base.addingTimeInterval(86_400), wasWorn: true)
        newer.grantLearningPermission()
        var other = WearFeedback(outfitID: UUID(), recordedAt: base, wasWorn: true)
        other.grantLearningPermission()

        var ledger = FeedbackLedger()
        ledger.record(older)
        ledger.record(newer)
        ledger.record(other)

        XCTAssertEqual(ledger.learnable(forOutfitID: outfitID).map(\.id), [newer.id, older.id])
    }

    func testFeedbackCapturesTheFullContextualSignalSet() {
        var feedback = WearFeedback(
            outfitID: UUID(),
            wasWorn: true,
            comfortAtStart: .great,
            comfortAtEnd: .poor,
            confidence: .good,
            temperature: .slightlyCold,
            movement: .okay,
            support: .good,
            coverage: .good,
            occasionFit: .great,
            wouldRepeat: true,
            note: "the waistband after dinner"
        )
        feedback.grantLearningPermission()

        XCTAssertEqual(feedback.comfortDegraded, true)
        XCTAssertEqual(feedback.note.originalText, "the waistband after dinner")
        XCTAssertNotNil(LearnableFeedback(feedback))
    }

    func testAVerdictIsWithheldWhenThereIsNothingToBaseItOn() {
        let empty = WearFeedback(outfitID: UUID(), wasWorn: true)
        XCTAssertNil(empty.wentWell)
        XCTAssertNil(empty.comfortDegraded)

        let partial = WearFeedback(outfitID: UUID(), wasWorn: true, comfortAtStart: .great)
        XCTAssertNil(partial.comfortDegraded, "One end of the day is not a trend.")
    }

    func testAGoodDayIsOnlyCalledGoodWhenEverySignalAgrees() {
        let good = WearFeedback(outfitID: UUID(), wasWorn: true, comfortAtEnd: .good, confidence: .great)
        XCTAssertEqual(good.wentWell, true)

        let mixed = WearFeedback(outfitID: UUID(), wasWorn: true, comfortAtEnd: .bad, confidence: .great)
        XCTAssertEqual(mixed.wentWell, false)
    }

    func testFeedbackCanBeAttributedToOneLayerRatherThanAWholeAesthetic() {
        let layerID = UUID()
        let feedback = WearFeedback(
            outfitID: UUID(),
            wasWorn: true,
            note: "the rise was the problem, not the outfit",
            attributedToLayerIDs: [layerID]
        )

        XCTAssertEqual(feedback.attributedToLayerIDs, [layerID])
    }

    func testTheLedgerRoundTripsThroughJSONWithPermissionsIntact() throws {
        var granted = WearFeedback(outfitID: UUID(), wasWorn: true)
        granted.grantLearningPermission()
        var ledger = FeedbackLedger()
        ledger.record(granted)
        ledger.record(WearFeedback(outfitID: UUID(), wasWorn: false))

        let decoded = try JSONDecoder().decode(FeedbackLedger.self, from: JSONEncoder().encode(ledger))

        XCTAssertEqual(decoded.all.count, 2)
        XCTAssertEqual(decoded.learnable.count, 1)
    }
}

/// A reference is inspiration to translate, not a promise that the pictured
/// thing exists in the user's closet.
final class StyleReferenceTests: XCTestCase {

    func testAnIngredientWithNoOwnedMatchIsReportedAsAGap() {
        let ingredient = StylingIngredient(
            kind: .silhouette,
            description: .derived("long clean line", from: .imageInferred, confidence: .medium)
        )
        let reference = StyleReference(
            sourceType: .screenshot,
            note: "love this",
            ingredients: [ingredient]
        )

        XCTAssertEqual(reference.unmatchedIngredients.map(\.id), [ingredient.id])
        XCTAssertFalse(reference.canApplyWholeFormulaCleanly)
    }

    func testAMappingWithNoClosetItemIsAnHonestNoRatherThanALooseYes() {
        let ingredient = StylingIngredient(
            kind: .layering,
            description: .derived("cropped over full", from: .imageInferred, confidence: .high)
        )
        var reference = StyleReference(sourceType: .screenshot, ingredients: [ingredient])
        reference.setMapping(
            ReferenceClosetMapping(
                ingredientID: ingredient.id,
                closetItemID: nil,
                confidence: .unknown,
                explanation: "You do not own a cropped layer that reads this way."
            )
        )

        XCTAssertTrue(reference.mapping(forIngredientID: ingredient.id)?.isUnmatched == true)
        XCTAssertEqual(reference.unmatchedIngredients.count, 1)
    }

    func testAWholeFormulaOnlyPastesCleanlyWhenEveryIngredientHasAConfidentMatch() {
        let silhouette = StylingIngredient(kind: .silhouette, description: .confirmed("fitted base"))
        let color = StylingIngredient(kind: .colorRelationship, description: .confirmed("cream on cream"))
        var reference = StyleReference(sourceType: .savedOutfit, ingredients: [silhouette, color])

        reference.setMapping(ReferenceClosetMapping(ingredientID: silhouette.id, closetItemID: UUID(), confidence: .high, explanation: "Your white scoop"))
        reference.setMapping(ReferenceClosetMapping(ingredientID: color.id, closetItemID: UUID(), confidence: .low, explanation: "Closest cream you own"))

        XCTAssertFalse(reference.canApplyWholeFormulaCleanly, "A low-confidence mapping earns a caveat, not a silent paste.")
        XCTAssertEqual(reference.lowConfidenceMappings.count, 1)

        var confirmed = reference.mapping(forIngredientID: color.id)!
        confirmed.confirm(closetItemID: UUID())
        reference.setMapping(confirmed)

        XCTAssertTrue(reference.canApplyWholeFormulaCleanly)
    }

    func testAReferenceKeepsWhyTheUserSavedItInTheirOwnWords() {
        let reference = StyleReference(sourceType: .userPhoto, note: "the way the trench sits over a fitted base")

        XCTAssertEqual(reference.note.originalText, "the way the trench sits over a fitted base")
    }

    func testAReferenceHoldsAPathAndNeverImageData() {
        let image = LocalImageReference(relativePath: "references/2026-08-24-trench.heic", kind: .front)
        let reference = StyleReference(sourceType: .screenshot, localSourceReference: image)

        XCTAssertEqual(reference.localSourceReference?.relativePath, "references/2026-08-24-trench.heic")
        XCTAssertFalse(reference.localSourceReference!.relativePath.contains("://"), "Local paths only, never a remote URL.")
    }

    func testALookbookCollectsOutfitsItemsReferencesAndAChecklist() {
        var lookbook = Lookbook(name: "Euro summer", note: "two weeks, one carry-on")
        let outfitID = UUID()
        let itemID = UUID()
        let referenceID = UUID()

        lookbook.add(outfitID: outfitID)
        lookbook.add(outfitID: outfitID)
        lookbook.add(itemID: itemID)
        lookbook.add(referenceID: referenceID)
        lookbook.checklist = [
            ChecklistEntry(text: "Wash the linen shirt"),
            ChecklistEntry(text: "Charge the steamer", isDone: true)
        ]

        XCTAssertEqual(lookbook.outfitIDs, [outfitID], "Adding the same outfit twice does not duplicate it.")
        XCTAssertEqual(lookbook.itemIDs, [itemID])
        XCTAssertEqual(lookbook.referenceIDs, [referenceID])
        XCTAssertEqual(lookbook.outstandingChecklist.map(\.text), ["Wash the linen shirt"])
        XCTAssertFalse(lookbook.isEmpty)
        XCTAssertEqual(lookbook.note.originalText, "two weeks, one carry-on")
    }

    func testALookbookRoundTripsThroughJSON() throws {
        var lookbook = Lookbook(name: "College week 1", timeWindow: TimeWindow(
            start: Date(timeIntervalSinceReferenceDate: 780_000_000),
            end: Date(timeIntervalSinceReferenceDate: 780_604_800)
        ))
        lookbook.add(outfitID: UUID())

        let decoded = try JSONDecoder().decode(Lookbook.self, from: JSONEncoder().encode(lookbook))

        XCTAssertEqual(decoded, lookbook)
    }

    func testATimeWindowCannotEndBeforeItStarts() {
        let start = Date(timeIntervalSinceReferenceDate: 780_000_000)
        let window = TimeWindow(start: start, end: start.addingTimeInterval(-3600))

        XCTAssertEqual(window.end, start)
        XCTAssertEqual(window.duration, 0)
        XCTAssertFalse(window.isLongDay)
        XCTAssertTrue(TimeWindow(start: start, end: start.addingTimeInterval(9 * 3600)).isLongDay)
    }
}
