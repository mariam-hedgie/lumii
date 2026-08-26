import XCTest
@testable import Lumii

/// Wear count and last-worn date are shown to a person as facts about their own
/// life. These tests are about them staying facts.
@MainActor
final class WardrobeMemoryTruthfulnessTests: XCTestCase {
    private let day = Date(timeIntervalSinceReferenceDate: 780_000_000)

    private func modelWithOneSavedLook() -> (LumiiAppModel, ClosetItem, SavedOutfit) {
        let item = ClosetItem(name: "Cream cardigan", category: .layer)
        let model = LumiiAppModel.preview(closet: [item])
        let look = SavedOutfit(originalRequest: "dinner after class", itemIDs: [item.id], savedAt: day)
        model.saveOutfit(look)
        return (model, item, look)
    }

    private func wear(_ model: LumiiAppModel, _ itemID: UUID) -> ClosetItem? {
        model.closet.first { $0.id == itemID }
    }

    func testRecordingTheSameWornReflectionTwiceDoesNotInventASecondWear() {
        let (model, item, look) = modelWithOneSavedLook()

        model.record(WearFeedback(outfitID: look.id, recordedAt: day, wasWorn: true))
        model.record(WearFeedback(outfitID: look.id, recordedAt: day.addingTimeInterval(60), wasWorn: true))

        XCTAssertEqual(
            wear(model, item.id)?.wearCount, 1,
            "describing one day twice is one wear, not two"
        )
    }

    func testCorrectingAReflectionFromWornToNotWornTakesTheWearBack() {
        let (model, item, look) = modelWithOneSavedLook()

        model.record(WearFeedback(outfitID: look.id, recordedAt: day, wasWorn: true))
        model.record(WearFeedback(outfitID: look.id, recordedAt: day.addingTimeInterval(3600), wasWorn: false))

        XCTAssertEqual(wear(model, item.id)?.wearCount, 0)
        XCTAssertNil(
            wear(model, item.id)?.lastWornAt,
            "with the wear withdrawn there is no honest last-worn date left to show"
        )
    }

    func testANotWornReflectionNeverTouchesWearMemory() {
        let (model, item, look) = modelWithOneSavedLook()

        model.record(WearFeedback(outfitID: look.id, recordedAt: day, wasWorn: false))

        XCTAssertEqual(wear(model, item.id)?.wearCount, 0)
        XCTAssertNil(wear(model, item.id)?.lastWornAt)
    }

    func testASavedLookKeepsOneReflectionSoHistoryShowsTheLatestWord() {
        let (model, _, look) = modelWithOneSavedLook()

        model.record(WearFeedback(outfitID: look.id, recordedAt: day, wasWorn: true, note: "first go"))
        model.record(WearFeedback(outfitID: look.id, recordedAt: day.addingTimeInterval(3600), wasWorn: false, note: "changed my mind"))

        XCTAssertEqual(model.feedback.all.filter { $0.outfitID == look.id }.count, 1)
        XCTAssertEqual(model.latestReflection(forOutfitID: look.id)?.note.originalText, "changed my mind")
    }

    func testAReflectionWithoutPermissionStaysOutOfLearnableSignalEvenAfterACorrection() {
        let (model, _, look) = modelWithOneSavedLook()
        var granted = WearFeedback(outfitID: look.id, recordedAt: day, wasWorn: true)
        granted.grantLearningPermission()

        model.record(granted)
        XCTAssertEqual(model.feedback.learnable.count, 1)

        // Re-recording without permission is the person withdrawing it.
        model.record(WearFeedback(outfitID: look.id, recordedAt: day.addingTimeInterval(60), wasWorn: true))
        XCTAssertTrue(
            model.feedback.learnable.isEmpty,
            "silence is not consent, including silence in a correction"
        )
    }

    func testWithdrawingAWearNeverGoesBelowZero() {
        var item = ClosetItem(name: "Cream cardigan", category: .layer)

        item.withdrawWear(recordedAt: day)

        XCTAssertEqual(item.wearCount, 0)
        XCTAssertNil(item.lastWornAt)
    }
}

/// The sample closet is an offer to a new person, never a thing that grows back.
@MainActor
final class SampleClosetFallbackTests: XCTestCase {

    private func temporaryRepository() -> (LocalClosetRepository, URL) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumii-closet-\(UUID().uuidString)", isDirectory: true)
        return (LocalClosetRepository(fileURL: directory.appendingPathComponent("closet.json")), directory)
    }

    private func model(store: some ClosetStoring) -> LumiiAppModel {
        LumiiAppModel(
            closetStore: store,
            outfitStore: LocalOutfitRepository(
                fileURL: FileManager.default.temporaryDirectory
                    .appendingPathComponent("lumii-outfits-\(UUID().uuidString).json")
            ),
            theme: .ephemeral(),
            intelligence: DeterministicStyleIntelligence()
        )
    }

    func testAClosetThatWasNeverWrittenOffersTheSample() throws {
        let (repository, directory) = temporaryRepository()
        defer { try? FileManager.default.removeItem(at: directory) }

        let app = model(store: repository)
        app.loadIfNeeded()

        XCTAssertFalse(app.closet.isEmpty)
        XCTAssertTrue(app.isShowingSampleCloset, "a brand-new install should have something to reason about")
    }

    func testAClosetTheUserEmptiedStaysEmpty() throws {
        let (repository, directory) = temporaryRepository()
        defer { try? FileManager.default.removeItem(at: directory) }
        // The person added a piece, then removed it.
        try repository.save([ClosetItem(name: "Cream cardigan", category: .layer)])
        try repository.save([])

        let app = model(store: repository)
        app.loadIfNeeded()

        XCTAssertTrue(
            app.closet.isEmpty,
            "bringing the sample back after someone deleted everything makes their deletions look undone"
        )
    }

    func testAnInMemoryStoreSeededWithItemsIsNotTreatedAsASavedCloset() {
        let store = InMemoryClosetStore(items: [ClosetItem(name: "Cream cardigan", category: .layer)])
        XCTAssertFalse(store.hasStoredCloset, "seeding a store is not the person having saved a closet")

        try? store.save([])
        XCTAssertTrue(store.hasStoredCloset)
    }
}

/// A frame too flat to judge carries no garment detail, so nothing downstream
/// may claim any.
final class IndeterminateCaptureTests: XCTestCase {

    private func assessment(sharpness: CaptureSharpness, exposure: CaptureExposure) -> CaptureQualityAssessment {
        CaptureQualityAssessment(
            laplacianVariance: 0, rmsContrast: 0, edgeAcuity: 0, meanLuminance: 0.5,
            clippedShadowFraction: 0, clippedHighlightFraction: 0,
            sharpness: sharpness, exposure: exposure,
            score: sharpness.confidenceMultiplier * exposure.confidenceMultiplier,
            guidance: []
        )
    }

    func testAnIndeterminateFrameScoresZeroRatherThanLookingHealthy() {
        XCTAssertEqual(CaptureSharpness.undetermined.confidenceMultiplier, 0)

        let flat = assessment(sharpness: .undetermined, exposure: .balanced)
        XCTAssertEqual(flat.score, 0)
        XCTAssertFalse(flat.isUsable)
        XCTAssertEqual(flat.confidenceCeiling, .unknown)
    }

    func testASharpWellExposedFrameIsStillUsable() {
        let good = assessment(sharpness: .sharp, exposure: .balanced)
        XCTAssertTrue(good.isUsable)
        XCTAssertEqual(good.confidenceCeiling, .high)
    }
}
