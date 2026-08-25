import XCTest
@testable import Lumii

final class OutfitRecommendationEngineTests: XCTestCase {
    func testRecommendationUsesOnlyCleanItemsAndAddsRequiredWarmLayer() {
        let items = [
            ClosetItem(id: UUID(), name: "White scoop", category: .top, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Dark jeans", category: .bottom, availability: .clean, warmth: 2),
            ClosetItem(id: UUID(), name: "Cream cardigan", category: .layer, availability: .clean, warmth: 3),
            ClosetItem(id: UUID(), name: "Black boots", category: .shoes, availability: .clean, warmth: 2),
            ClosetItem(id: UUID(), name: "Laundry jacket", category: .layer, availability: .laundry, warmth: 5)
        ]

        let recommendation = OutfitRecommendationEngine().recommend(
            from: items,
            for: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
        )

        XCTAssertEqual(recommendation?.items.map(\.name), ["White scoop", "Dark jeans", "Cream cardigan", "Black boots"])
    }

    func testRecommendationReturnsNilWhenTheRequestCannotBeCompleted() {
        let items = [
            ClosetItem(id: UUID(), name: "White scoop", category: .top, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Dark jeans", category: .bottom, availability: .clean, warmth: 2)
        ]

        let recommendation = OutfitRecommendationEngine().recommend(
            from: items,
            for: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
        )

        XCTAssertNil(recommendation)
    }

    func testRecommendationExcludesLaundryAndUnavailableItems() {
        let items = [
            ClosetItem(id: UUID(), name: "Laundry top", category: .top, availability: .laundry, warmth: 1),
            ClosetItem(id: UUID(), name: "Unavailable top", category: .top, availability: .unavailable, warmth: 1),
            ClosetItem(id: UUID(), name: "Clean top", category: .top, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Clean trousers", category: .bottom, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Clean loafers", category: .shoes, availability: .clean, warmth: 1)
        ]

        let recommendation = OutfitRecommendationEngine().recommend(
            from: items,
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
        )

        XCTAssertEqual(recommendation?.items.map(\.name), ["Clean top", "Clean trousers", "Clean loafers"])
    }

    func testRecommendationReturnsNilWhenOnlyAnUnavailableRequiredCategoryExists() {
        let items = [
            ClosetItem(id: UUID(), name: "Clean top", category: .top, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Clean jeans", category: .bottom, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Wet boots", category: .shoes, availability: .unavailable, warmth: 1)
        ]

        let recommendation = OutfitRecommendationEngine().recommend(
            from: items,
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
        )

        XCTAssertNil(recommendation)
    }

    func testRecommendationOmitsOptionalLayerAndShoesWhenNotRequested() {
        let items = [
            ClosetItem(id: UUID(), name: "White tank", category: .top, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Straight jeans", category: .bottom, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Cream cardigan", category: .layer, availability: .clean, warmth: 3),
            ClosetItem(id: UUID(), name: "Black boots", category: .shoes, availability: .clean, warmth: 2)
        ]

        let recommendation = OutfitRecommendationEngine().recommend(
            from: items,
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: false)
        )

        XCTAssertEqual(recommendation?.items.map(\.name), ["White tank", "Straight jeans"])
    }

    func testRecommendationChoosesTheFirstCleanEligibleItemForEachRequiredRole() {
        let items = [
            ClosetItem(id: UUID(), name: "First top", category: .top, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Second top", category: .top, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "First bottom", category: .bottom, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Second bottom", category: .bottom, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "First layer", category: .layer, availability: .clean, warmth: 2),
            ClosetItem(id: UUID(), name: "Second layer", category: .layer, availability: .clean, warmth: 4),
            ClosetItem(id: UUID(), name: "First shoes", category: .shoes, availability: .clean, warmth: 1),
            ClosetItem(id: UUID(), name: "Second shoes", category: .shoes, availability: .clean, warmth: 1)
        ]

        let recommendation = OutfitRecommendationEngine().recommend(
            from: items,
            for: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
        )

        XCTAssertEqual(recommendation?.items.map(\.name), ["First top", "First bottom", "First layer", "First shoes"])
    }
}
