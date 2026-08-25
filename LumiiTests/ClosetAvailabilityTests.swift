import XCTest
@testable import Lumii

/// Availability is a styling constraint, not a footnote: a recommendation that
/// uses something in the laundry is wrong, and one that silently drops it
/// without saying why is unhelpful.
final class ClosetAvailabilityTests: XCTestCase {

    func testOnlyCleanAndRewearableItemsCanBeWornToday() {
        for availability in Availability.allCases {
            let expected = availability == .clean || availability == .wornButRewearable
            XCTAssertEqual(
                availability.isWearableToday,
                expected,
                "\(availability.rawValue) wearability is wrong"
            )
        }
    }

    func testAWornButRewearablePieceIsStillAnAnswer() {
        let closet = [
            item("Dark jeans", category: .bottom, availability: .wornButRewearable),
            item("White scoop", category: .top)
        ]

        XCTAssertEqual(closet.wearableToday().map(\.name).sorted(), ["Dark jeans", "White scoop"])
    }

    func testEverythingRequiringAnInterveningStepIsExcluded() {
        let closet: [ClosetItem] = [
            item("In the wash", category: .top, availability: .laundry),
            item("Still drying", category: .top, availability: .drying),
            item("At the tailor", category: .top, availability: .tailoring),
            item("Being repaired", category: .top, availability: .repair),
            item("Lent out", category: .top, availability: .lent),
            item("Packed", category: .top, availability: .packed),
            item("In storage", category: .top, availability: .stored),
            item("Listed", category: .top, availability: .listed),
            item("Donated", category: .top, availability: .donated),
            item("Lost", category: .top, availability: .lost),
            item("Unavailable", category: .top, availability: .unavailable),
            item("Clean tee", category: .top)
        ]

        XCTAssertEqual(closet.wearableToday().map(\.name), ["Clean tee"])
    }

    func testAvailabilityDistinguishesNotTodayFromGone() {
        XCTAssertTrue(Availability.laundry.isStillOwned)
        XCTAssertTrue(Availability.packed.isStillOwned)
        XCTAssertTrue(Availability.tailoring.isStillOwned)
        XCTAssertFalse(Availability.donated.isStillOwned)
        XCTAssertFalse(Availability.lost.isStillOwned)

        XCTAssertTrue(Availability.drying.becomesAvailableAgain)
        XCTAssertFalse(Availability.donated.becomesAvailableAgain)
    }

    func testStillOwnedKeepsLaundryButDropsDonatedAndLost() {
        let closet = [
            item("In the wash", category: .top, availability: .laundry),
            item("Donated coat", category: .outerwear, availability: .donated),
            item("Lost scarf", category: .accessory, availability: .lost),
            item("Clean tee", category: .top)
        ]

        XCTAssertEqual(closet.stillOwned().map(\.name), ["In the wash", "Clean tee"])
    }

    func testACleanItemThatNeedsARepairIsStillNotAnAnswer() {
        var coat = item("Black coat", category: .outerwear)
        coat.condition = .needsRepair

        XCTAssertFalse(coat.isWearableToday)
        XCTAssertEqual(coat.unavailabilityExplanation, "it needs a repair")
    }

    func testACleanItemInStorageIsNotReachableWhileDressing() {
        var swim = item("Swim top", category: .top)
        swim.location = PhysicalLocation(place: .storage, detail: "under-bed box")

        XCTAssertFalse(swim.isWearableToday)
        XCTAssertEqual(swim.unavailabilityExplanation, "it is in storage (under-bed box)")
    }

    func testAnItemInADrawerIsReachable() {
        var tee = item("White tee", category: .top)
        tee.location = PhysicalLocation(place: .drawer, detail: "top drawer")

        XCTAssertTrue(tee.isWearableToday)
        XCTAssertNil(tee.unavailabilityExplanation)
    }

    func testSkippedItemsComeBackWithAPlainLanguageReason() {
        let closet = [
            item("Cream cardigan", category: .layer, availability: .drying),
            item("Clean tee", category: .top)
        ]

        let skipped = closet.unavailableToday()

        XCTAssertEqual(skipped.count, 1)
        XCTAssertEqual(skipped[0].item.name, "Cream cardigan")
        XCTAssertEqual(skipped[0].reason, "it is still drying")
    }

    // MARK: - Roles

    func testOnePhysicalItemCanFillSeveralRoles() {
        let buttonDown = ClosetItem(
            name: "Blue button-down",
            category: .top,
            roles: [.shirt, .overshirt, .waistLayer]
        )

        XCTAssertTrue(buttonDown.canPlay(.shirt))
        XCTAssertTrue(buttonDown.canPlay(.overshirt))
        XCTAssertTrue(buttonDown.canPlay(.waistLayer))
        XCTAssertFalse(buttonDown.canPlay(.shoes))
        XCTAssertTrue(buttonDown.canPlayAny(of: [.shoes, .waistLayer]))
    }

    func testRoleFilteringFindsWearableItemsForAJobRatherThanACategory() {
        let closet = [
            ClosetItem(name: "Blue button-down", category: .top, roles: [.shirt, .overshirt]),
            ClosetItem(name: "Laundry button-down", category: .top, roles: [.shirt, .overshirt], availability: .laundry),
            ClosetItem(name: "Baby tee", category: .top, roles: [.tee])
        ]

        XCTAssertEqual(closet.wearableToday(playing: .overshirt).map(\.name), ["Blue button-down"])
        XCTAssertEqual(closet.wearableToday(playing: .tee).map(\.name), ["Baby tee"])
    }

    func testAnItemFallsBackToItsCategoryRolesWhenNoneAreGiven() {
        let dress = ClosetItem(name: "Cotton dress", category: .dress)

        XCTAssertEqual(dress.roles, ClosetCategory.dress.defaultRoles)
        XCTAssertTrue(dress.canPlay(.dress))
    }

    func testRolesAreEditableByTheUser() {
        var dress = ClosetItem(name: "Cotton dress", category: .dress)

        dress.addRole(.skirtSubstitute)

        XCTAssertTrue(dress.canPlay(.skirtSubstitute), "A dress worn under a sweater is a skirt.")

        dress.removeRole(.skirtSubstitute)
        XCTAssertFalse(dress.canPlay(.skirtSubstitute))
    }

    // MARK: - Engine behaviour under the wider availability model

    func testTheEngineUsesARewearablePieceRatherThanRefusing() {
        let closet = [
            item("White scoop", category: .top),
            item("Dark jeans", category: .bottom, availability: .wornButRewearable),
            item("Black boots", category: .shoes)
        ]

        let recommendation = OutfitRecommendationEngine().recommend(
            from: closet,
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
        )

        XCTAssertEqual(recommendation?.items.map(\.name), ["White scoop", "Dark jeans", "Black boots"])
    }

    func testTheEngineRefusesWhenTheOnlyCandidateIsAtTheTailor() {
        let closet = [
            item("White scoop", category: .top),
            item("Wide trousers", category: .bottom, availability: .tailoring)
        ]

        XCTAssertNil(
            OutfitRecommendationEngine().recommend(
                from: closet,
                for: OutfitRequirements(needsWarmLayer: false, requiresShoes: false)
            )
        )
    }

    func testEveryRecommendationCarriesTheReasonItWasMade() {
        let recommendation = OutfitRecommendationEngine().recommend(
            from: [
                item("White scoop", category: .top, warmth: 1),
                item("Dark jeans", category: .bottom, warmth: 2)
            ],
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: false)
        )

        XCTAssertEqual(recommendation?.reasons.isEmpty, false)
    }

    func testARecommendationSaysSoWhenItDoesNotKnowHowWarmSomethingIs() {
        let recommendation = OutfitRecommendationEngine().recommend(
            from: [
                ClosetItem(name: "Mystery top", category: .top),
                ClosetItem(name: "Dark jeans", category: .bottom, warmth: 2)
            ],
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: false)
        )

        let unknownNotes = recommendation?.caveats.filter { $0.confidence == .unknown } ?? []
        XCTAssertEqual(unknownNotes.count, 1)
        XCTAssertTrue(unknownNotes[0].text.contains("Mystery top"))
    }

    func testARecommendationExplainsWhatItLeftOutAndWhy() {
        let recommendation = OutfitRecommendationEngine().recommend(
            from: [
                item("White scoop", category: .top, warmth: 1),
                item("Dark jeans", category: .bottom, warmth: 2),
                item("Favourite boots", category: .shoes, availability: .lent, warmth: 2),
                item("Black boots", category: .shoes, warmth: 2)
            ],
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
        )

        let careNotes = recommendation?.caveats.filter { $0.kind == .care } ?? []
        XCTAssertEqual(careNotes.count, 1)
        XCTAssertEqual(careNotes[0].text, "Favourite boots is not in this look because you have lent it out.")
    }

    func testSwapAlternativesOnlyOfferWearableItemsThatShareARole() {
        let engine = OutfitRecommendationEngine()
        let worn = ClosetItem(name: "White scoop", category: .top, roles: [.tee])
        let closet = [
            worn,
            ClosetItem(name: "Baby tee", category: .top, roles: [.tee]),
            ClosetItem(name: "Laundry tee", category: .top, roles: [.tee], availability: .laundry),
            ClosetItem(name: "Black boots", category: .shoes, roles: [.shoes])
        ]

        let alternatives = engine.alternatives(to: worn, in: closet, for: OutfitRequirements(needsWarmLayer: false, requiresShoes: true))

        XCTAssertEqual(alternatives.map(\.name), ["Baby tee"])
    }

    // MARK: - Helpers

    private func item(
        _ name: String,
        category: ClosetCategory,
        availability: Availability = .clean,
        warmth: Int = 1
    ) -> ClosetItem {
        ClosetItem(name: name, category: category, availability: availability, warmth: warmth)
    }
}
