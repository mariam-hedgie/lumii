import XCTest
@testable import Lumii

final class ClosetItemDraftTests: XCTestCase {
    func testWardrobeMemoryDefaultsAreTruthfullyUnknownUntilTheUserRecordsThem() {
        let item = ClosetItem(name: "Cream cardigan", category: .layer)

        XCTAssertFalse(item.isFavourite)
        XCTAssertEqual(item.wearCount, 0)
        XCTAssertNil(item.lastWornAt)
        XCTAssertTrue(item.confirmedSeasons.isEmpty)
    }

    func testExplicitWearUpdatesOnlyTheChosenItemMemory() {
        let wornAt = Date(timeIntervalSinceReferenceDate: 780_000_000)
        var item = ClosetItem(name: "Cream cardigan", category: .layer)

        item.recordWear(at: wornAt)
        item.recordWear(at: wornAt.addingTimeInterval(86_400))

        XCTAssertEqual(item.wearCount, 2)
        XCTAssertEqual(item.lastWornAt, wornAt.addingTimeInterval(86_400))
    }

    @MainActor
    func testAppModelChangesWardrobeMemoryOnlyThroughExplicitActions() {
        let item = ClosetItem(name: "Cream cardigan", category: .layer)
        let model = LumiiAppModel.preview(closet: [item])
        let date = Date(timeIntervalSinceReferenceDate: 780_000_000)

        model.toggleFavourite(itemID: item.id)
        model.setConfirmedSeasons([.autumn, .winter], for: item.id)
        model.recordWear(of: item.id, at: date)

        let changed = try! XCTUnwrap(model.closet.first)
        XCTAssertTrue(changed.isFavourite)
        XCTAssertEqual(changed.confirmedSeasons, [.autumn, .winter])
        XCTAssertEqual(changed.wearCount, 1)
        XCTAssertEqual(changed.lastWornAt, date)
    }

    func testValidatedItemPreservesOriginalUserNoteAndEditableFields() throws {
        let draft = ClosetItemDraft(
            name: "  Dusty rose lace cami  ",
            category: .top,
            availability: .clean,
            warmth: 1,
            originalNote: "Linty, so casual only; less comfy after dinner."
        )

        let item = try draft.validatedItem(id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!)

        XCTAssertEqual(item.id, UUID(uuidString: "11111111-1111-1111-1111-111111111111")!)
        XCTAssertEqual(item.name, "Dusty rose lace cami")
        XCTAssertEqual(item.category, .top)
        XCTAssertEqual(item.availability, .clean)
        XCTAssertEqual(item.warmth, 1)
        XCTAssertEqual(item.originalNote, "Linty, so casual only; less comfy after dinner.")
    }

    func testValidatedItemRejectsAnEmptyOrWhitespaceOnlyName() {
        let draft = ClosetItemDraft(
            name: " \n\t ",
            category: .accessory,
            availability: .clean,
            warmth: 0,
            originalNote: "Gold hoops"
        )

        XCTAssertThrowsError(try draft.validatedItem()) { error in
            XCTAssertEqual(error as? ClosetItemDraftError, .missingName)
        }
    }

    func testValidatedItemDoesNotSilentlyChangeTheUserNote() throws {
        let originalNote = "Looks comfy but hurts after dinner"
        let draft = ClosetItemDraft(
            name: "Black boots",
            category: .shoes,
            availability: .clean,
            warmth: 2,
            originalNote: originalNote
        )

        let item = try draft.validatedItem()

        XCTAssertEqual(item.originalNote, originalNote)
    }

    func testLocalRepositoryRoundTripsAnOrdinaryClosetItemWithoutChangingItsNote() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumii-tests-\(UUID().uuidString)", isDirectory: true)
        let repository = LocalClosetRepository(fileURL: directory.appendingPathComponent("closet.json"))
        let item = ClosetItem(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: "Cream cardigan",
            category: .layer,
            availability: .clean,
            warmth: 3,
            originalNote: "Soft, but the sleeves catch on my watch."
        )
        defer { try? FileManager.default.removeItem(at: directory) }

        try repository.save([item])

        XCTAssertEqual(try repository.load(), [item])
    }

    func testLocalRepositoryReturnsAnEmptyClosetBeforeAnythingHasBeenSaved() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumii-tests-\(UUID().uuidString)", isDirectory: true)
        let repository = LocalClosetRepository(fileURL: directory.appendingPathComponent("closet.json"))
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertEqual(try repository.load(), [])
    }
}
