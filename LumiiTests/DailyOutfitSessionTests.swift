import XCTest
@testable import Lumii

final class DailyOutfitSessionTests: XCTestCase {
    func testSubmitRejectsAWhitespaceOnlyRequest() {
        let outcome = DailyOutfitSession(closet: completeCloset)
            .submit(
                request: " \n\t ",
                requirements: OutfitRequirements(needsWarmLayer: false, requiresShoes: false)
            )

        XCTAssertEqual(outcome, .invalidRequest)
    }

    func testSubmitReturnsACompleteOutfitAndPreservesTheOriginalRequest() {
        let request = "  Cute but practical for bowling tonight  "

        let outcome = DailyOutfitSession(closet: completeCloset)
            .submit(
                request: request,
                requirements: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
            )

        guard case let .outfit(styleRequest, recommendation) = outcome else {
            return XCTFail("Expected an outfit for a complete clean closet.")
        }

        XCTAssertEqual(styleRequest.originalText, request)
        XCTAssertEqual(
            recommendation.items.map(\.name),
            ["White scoop", "Dark jeans", "Cream cardigan", "Black boots"]
        )
    }

    func testSubmitRequestsTopCaptureBeforeAnyOtherMissingRole() {
        let closet = completeCloset.filter { $0.category != .top }

        let outcome = DailyOutfitSession(closet: closet)
            .submit(
                request: "I need an outfit",
                requirements: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
            )

        XCTAssertEqual(outcome, .needsCapture(role: .top))
    }

    func testSubmitRequestsBottomCaptureAfterATopIsAvailable() {
        let closet = completeCloset.filter { $0.category != .bottom }

        let outcome = DailyOutfitSession(closet: closet)
            .submit(
                request: "I need an outfit",
                requirements: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
            )

        XCTAssertEqual(outcome, .needsCapture(role: .bottom))
    }

    func testSubmitRequestsLayerCaptureWhenAWarmLayerIsRequired() {
        let closet = completeCloset.filter { $0.category != .layer }

        let outcome = DailyOutfitSession(closet: closet)
            .submit(
                request: "It will get cold later",
                requirements: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
            )

        XCTAssertEqual(outcome, .needsCapture(role: .layer))
    }

    func testSubmitRequestsShoeCaptureAfterAllEarlierRequiredRolesAreAvailable() {
        let closet = completeCloset.filter { $0.category != .shoes }

        let outcome = DailyOutfitSession(closet: closet)
            .submit(
                request: "I need an outfit",
                requirements: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
            )

        XCTAssertEqual(outcome, .needsCapture(role: .shoes))
    }

    func testSubmitDoesNotRequestAnOptionalLayerWhenACompleteOutfitIsAvailable() {
        let closet = completeCloset.filter { $0.category != .layer }

        let outcome = DailyOutfitSession(closet: closet)
            .submit(
                request: "A quick daytime outfit",
                requirements: OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
            )

        assertOutfit(outcome)
    }

    func testSubmitDoesNotRequestOptionalShoesWhenACompleteOutfitIsAvailable() {
        let closet = completeCloset.filter { $0.category != .shoes }

        let outcome = DailyOutfitSession(closet: closet)
            .submit(
                request: "A quick daytime outfit",
                requirements: OutfitRequirements(needsWarmLayer: true, requiresShoes: false)
            )

        assertOutfit(outcome)
    }

    func testSubmitTreatsLaundryAndUnavailableItemsAsMissingForCapturePriority() {
        let closet = [
            item("Laundry top", category: .top, availability: .laundry),
            item("Unavailable top", category: .top, availability: .unavailable),
            item("Dark jeans", category: .bottom),
            item("Black boots", category: .shoes)
        ]

        let outcome = DailyOutfitSession(closet: closet)
            .submit(
                request: "I need an outfit",
                requirements: OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
            )

        XCTAssertEqual(outcome, .needsCapture(role: .top))
    }

    private var completeCloset: [ClosetItem] {
        [
            item("White scoop", category: .top),
            item("Dark jeans", category: .bottom),
            item("Cream cardigan", category: .layer),
            item("Black boots", category: .shoes)
        ]
    }

    private func item(
        _ name: String,
        category: ClosetCategory,
        availability: Availability = .clean
    ) -> ClosetItem {
        ClosetItem(
            id: UUID(),
            name: name,
            category: category,
            availability: availability,
            warmth: 1
        )
    }

    private func assertOutfit(
        _ outcome: DailyOutfitSessionOutcome,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard case .outfit = outcome else {
            return XCTFail("Expected a complete outfit rather than a capture request.", file: file, line: line)
        }
    }
}
