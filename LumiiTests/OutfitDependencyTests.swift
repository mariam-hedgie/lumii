import XCTest
@testable import Lumii

/// An outfit is a dependency graph. The canonical case: a neckline that exposes
/// everyday bra straps is not a styling error — it is a decision with three
/// legitimate answers, and the graph has to hold all of them.
final class OutfitDependencyTests: XCTestCase {

    func testAnOutfitOrdersItsLayersFromFoundationOutwards() {
        let outfit = Outfit(layers: [
            OutfitLayer(slot: .accessory, role: .jewelry),
            OutfitLayer(slot: .foundation, role: .bra),
            OutfitLayer(slot: .footSystem, role: .shoes),
            OutfitLayer(slot: .mainGarment, role: .tee)
        ])

        XCTAssertEqual(outfit.layers.map(\.slot), [.foundation, .mainGarment, .footSystem, .accessory])
    }

    func testLayersWithinASlotKeepTheOrderTheyGoOnIn() {
        let outfit = Outfit(layers: [
            OutfitLayer(slot: .functionalLayer, role: .outerLayer, orderWithinSlot: 1),
            OutfitLayer(slot: .functionalLayer, role: .midLayer, orderWithinSlot: 0)
        ])

        XCTAssertEqual(outfit.layers.map(\.role), [.midLayer, .outerLayer])
    }

    func testAnUnfilledRequiredLayerIsAVisibleHoleRatherThanASilentOne() {
        let outfit = Outfit(layers: [
            OutfitLayer(slot: .mainGarment, role: .tee, itemID: UUID()),
            OutfitLayer(slot: .footSystem, role: .shoes, itemID: nil),
            OutfitLayer(slot: .accessory, role: .jewelry, itemID: nil, isRequired: false)
        ])

        XCTAssertEqual(outfit.unfilledRequiredLayers.map(\.role), [.shoes])
        XCTAssertFalse(outfit.isComplete)
    }

    // MARK: - The bra-strap dependency

    func testAnExposedNecklineRaisesAnExplainedDependencyWithRealOptions() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let dependency = OutfitDependency.exposedBraStraps(
            sourceLayerID: top.id,
            necklineDescription: "This square neckline"
        )

        XCTAssertEqual(dependency.kind, .requiresSolution)
        XCTAssertEqual(dependency.explanation, "This square neckline exposes everyday bra straps.")
        XCTAssertEqual(dependency.options.count, 3)
        XCTAssertTrue(dependency.options.contains("Wear the straps visible on purpose"))
        XCTAssertTrue(dependency.satisfyingRoles.contains(.convertibleBra))
        XCTAssertTrue(dependency.resolution.isOutstanding)
    }

    func testAConvertibleBraInTheLookSatisfiesTheDependency() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let bra = OutfitLayer(slot: .foundation, role: .convertibleBra, itemID: UUID())
        var outfit = Outfit(layers: [top, bra])

        outfit.addDependency(.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline"))

        XCTAssertEqual(outfit.dependencies[0].resolution, .satisfied(byLayerID: bra.id))
        XCTAssertTrue(outfit.outstandingDependencies.isEmpty)
        XCTAssertTrue(outfit.isComplete)
    }

    func testAnEverydayBraDoesNotSatisfyIt() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let bra = OutfitLayer(slot: .foundation, role: .bra, itemID: UUID())
        var outfit = Outfit(layers: [top, bra])

        outfit.addDependency(.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline"))

        XCTAssertEqual(outfit.dependencies[0].resolution, .unresolved)
        XCTAssertEqual(outfit.outstandingExplanations, ["This neckline exposes everyday bra straps."])
        XCTAssertFalse(outfit.isComplete)
    }

    func testAnEmptyFoundationSlotDoesNotSatisfyADependency() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let emptyBraSlot = OutfitLayer(slot: .foundation, role: .convertibleBra, itemID: nil)
        var outfit = Outfit(layers: [top, emptyBraSlot])

        outfit.addDependency(.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline"))

        XCTAssertEqual(outfit.dependencies[0].resolution, .unresolved, "A slot with nothing in it solves nothing.")
    }

    func testThePhysicalItemsRolesAreConsultedNotJustTheLayersDeclaredRole() {
        // The bodysuit is filed as the main garment, but it is also a foundation
        // solution — which is exactly the multi-role case the closet graph exists for.
        let bodysuitID = UUID()
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let bodysuitLayer = OutfitLayer(slot: .mainGarment, role: .sweater, itemID: bodysuitID, orderWithinSlot: 1)
        var outfit = Outfit(layers: [top, bodysuitLayer])
        outfit.addDependency(.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline"))

        XCTAssertEqual(outfit.dependencies[0].resolution, .unresolved)

        let closet = [ClosetItem(id: bodysuitID, name: "Ribbed bodysuit", category: .top, roles: [.bodysuit, .sweater])]
        outfit.resolveDependencies(using: closet)

        XCTAssertEqual(outfit.dependencies[0].resolution, .satisfied(byLayerID: bodysuitLayer.id))
    }

    func testTheUserCanAcceptADependencyAsTheAnswer() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        var outfit = Outfit(layers: [top])
        outfit.addDependency(.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline"))

        XCTAssertTrue(outfit.acceptDependency(id: outfit.dependencies[0].id, note: "visible straps on purpose"))

        XCTAssertEqual(outfit.dependencies[0].resolution, .acceptedByUser(note: "visible straps on purpose"))
        XCTAssertTrue(outfit.outstandingDependencies.isEmpty)
        XCTAssertTrue(outfit.isComplete)
    }

    func testResolutionNeverOverwritesTheUsersOwnDecision() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let bra = OutfitLayer(slot: .foundation, role: .convertibleBra, itemID: UUID())
        var outfit = Outfit(layers: [top, bra])
        outfit.addDependency(
            OutfitDependency.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline")
        )
        outfit.acceptDependency(id: outfit.dependencies[0].id, note: "straps on purpose")

        outfit.resolveDependencies()

        XCTAssertEqual(outfit.dependencies[0].resolution, .acceptedByUser(note: "straps on purpose"))
    }

    func testAnAdmittedUnknownIsLeftAloneRatherThanQuietlyResolved() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let bra = OutfitLayer(slot: .foundation, role: .convertibleBra, itemID: UUID())
        var dependency = OutfitDependency.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline")
        dependency.resolution = .unknown(reason: "Lumii cannot tell how open the back is.")
        var outfit = Outfit(layers: [top, bra], dependencies: [dependency])

        outfit.resolveDependencies()

        XCTAssertEqual(outfit.dependencies[0].resolution, .unknown(reason: "Lumii cannot tell how open the back is."))
        XCTAssertFalse(outfit.outstandingDependencies.contains { $0.id == dependency.id })
    }

    // MARK: - Swapping re-runs the graph

    func testSwappingInASolutionResolvesTheDependencyImmediately() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let braSlot = OutfitLayer(slot: .foundation, role: .convertibleBra, itemID: nil)
        var outfit = Outfit(layers: [top, braSlot])
        outfit.addDependency(.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline"))
        XCTAssertEqual(outfit.dependencies[0].resolution, .unresolved)

        XCTAssertTrue(outfit.setItem(UUID(), forLayerID: braSlot.id))

        XCTAssertEqual(outfit.dependencies[0].resolution, .satisfied(byLayerID: braSlot.id))
    }

    func testPreviewingAResolutionDoesNotMutateTheLook() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        let bra = OutfitLayer(slot: .foundation, role: .convertibleBra, itemID: UUID())
        let dependency = OutfitDependency.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline")
        let outfit = Outfit(layers: [top, bra], dependencies: [dependency])

        let previewed = outfit.resolvingDependencies()

        XCTAssertEqual(outfit.dependencies[0].resolution, .unresolved)
        XCTAssertEqual(previewed.dependencies[0].resolution, .satisfied(byLayerID: bra.id))
    }

    func testRemovingALayerTakesItsDependenciesWithIt() {
        let top = OutfitLayer(slot: .mainGarment, role: .cami, itemID: UUID())
        var outfit = Outfit(layers: [top])
        outfit.addDependency(.exposedBraStraps(sourceLayerID: top.id, necklineDescription: "This neckline"))

        outfit.removeLayer(id: top.id)

        XCTAssertTrue(outfit.dependencies.isEmpty)
    }

    // MARK: - Other well-known dependencies

    func testASheerPieceAsksForAnUnderlayerAndACamiSatisfiesIt() {
        let sheerTop = OutfitLayer(slot: .mainGarment, role: .shirt, itemID: UUID())
        let cami = OutfitLayer(slot: .foundation, role: .cami, itemID: UUID())
        var outfit = Outfit(layers: [sheerTop, cami])

        outfit.addDependency(.needsUnderlayer(sourceLayerID: sheerTop.id, itemName: "The white shirt"))

        XCTAssertEqual(outfit.dependencies[0].resolution, .satisfied(byLayerID: cami.id))
    }

    func testShoesAskForSocksForALongWalkingDay() {
        let shoes = OutfitLayer(slot: .footSystem, role: .shoes, itemID: UUID())
        var outfit = Outfit(layers: [shoes])

        outfit.addDependency(.needsFootLayer(sourceLayerID: shoes.id, itemName: "The loafers"))

        XCTAssertEqual(outfit.dependencies[0].resolution, .unresolved)
        XCTAssertTrue(outfit.outstandingExplanations[0].contains("socks or hosiery"))
    }

    // MARK: - From recommendation to graph

    func testARecommendationBecomesAGraphWithTheRequestAttached() {
        let request = StyleRequest(originalText: "Cute but practical for bowling tonight")
        let recommendation = OutfitRecommendationEngine().recommend(
            from: [
                ClosetItem(name: "White scoop", category: .top, roles: [.tee], warmth: 1),
                ClosetItem(name: "Dark jeans", category: .bottom, roles: [.jeans], warmth: 2),
                ClosetItem(name: "Black boots", category: .shoes, roles: [.shoes], warmth: 2)
            ],
            for: OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
        )

        let outfit = recommendation!.outfit(for: request)

        XCTAssertEqual(outfit.layers.map(\.slot), [.mainGarment, .mainGarment, .footSystem])
        XCTAssertEqual(outfit.request?.originalText, "Cute but practical for bowling tonight")
        XCTAssertEqual(outfit.status, .proposed)
        XCTAssertEqual(outfit.itemIDs.count, 3)
        XCTAssertTrue(outfit.isComplete)
    }

    func testASavedOutfitKeepsBothTheFlatListAndTheGraph() {
        let request = StyleRequest(originalText: "  dinner after class  ")
        let itemID = UUID()
        let outfit = Outfit(
            layers: [OutfitLayer(slot: .mainGarment, role: .tee, itemID: itemID)],
            request: request
        )

        let saved = SavedOutfit(outfit: outfit)

        XCTAssertEqual(saved.originalRequest, "  dinner after class  ", "The user's wording, spaces and all.")
        XCTAssertEqual(saved.itemIDs, [itemID])
        XCTAssertEqual(saved.graph?.status, .saved)
    }

    func testAFormulaProducesAnEmptySkeletonReadyToFill() {
        let formula = OutfitFormula(
            name: "Default",
            steps: [
                FormulaStep(role: .cami, description: "fitted base"),
                FormulaStep(role: .jeans, description: "intentional bottom"),
                FormulaStep(role: .midLayer, description: "one light third piece"),
                FormulaStep(role: .jewelry, description: "small accessory", isOptional: true)
            ],
            isDefaultFallback: true
        )

        let skeleton = formula.outfitSkeleton()

        XCTAssertEqual(skeleton.layers.map(\.slot), [.mainGarment, .mainGarment, .functionalLayer, .accessory])
        XCTAssertEqual(skeleton.unfilledRequiredLayers.count, 3, "The optional accessory is not a hole.")
        XCTAssertEqual(skeleton.itemIDs, [])
    }

    func testGettingReadyScopeNarrowsWhatIsOfferedFirstWithoutRemovingCategories() {
        XCTAssertTrue(OutfitLayerSlot.mainGarment.isIncluded(in: .fastClothesAndShoes))
        XCTAssertTrue(OutfitLayerSlot.footSystem.isIncluded(in: .fastClothesAndShoes))
        XCTAssertFalse(OutfitLayerSlot.foundation.isIncluded(in: .fastClothesAndShoes))

        XCTAssertTrue(OutfitLayerSlot.foundation.isIncluded(in: .outfitWithLayers))
        XCTAssertFalse(OutfitLayerSlot.practicalExtra.isIncluded(in: .outfitWithLayers))

        for slot in OutfitLayerSlot.allCases {
            XCTAssertTrue(slot.isIncluded(in: .fullLook))
        }
    }
}
