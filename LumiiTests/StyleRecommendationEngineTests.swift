import XCTest
@testable import Lumii

/// The scored engine, tested on constructed closets where the right answer is
/// known by hand and the reason for it is checkable.
final class StyleRecommendationEngineTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_750_000_000)
    private let engine = StyleRecommendationEngine()

    // MARK: - Scoring picks a winner, and changes when an input changes

    func testAColderDayChangesWhichLayerWins() {
        let closet = [
            top("Ribbed tee", warmth: 2),
            bottom("Straight trousers", warmth: 2),
            layer("Cream cardigan", warmth: 3),
            layer("Wool puffer", warmth: 5),
            shoes("Black boots", warmth: 2)
        ]

        let cool = recommend(closet, warmth: .cool)
        let cold = recommend(closet, warmth: .cold)

        XCTAssertEqual(cool?.items.map(\.name).filter { $0.contains("cardigan") || $0.contains("puffer") }, ["Cream cardigan"])
        XCTAssertEqual(cold?.items.map(\.name).filter { $0.contains("cardigan") || $0.contains("puffer") }, ["Wool puffer"])

        // And the reason names warmth as the decisive factor, not an adjective.
        XCTAssertTrue(cold?.score.contributingFactors.contains { $0.kind == .warmth } ?? false)
    }

    func testAMovementDemandChangesWhichShoesWin() {
        let closet = [
            top("Ribbed tee", warmth: 2),
            bottom("Straight trousers", warmth: 2),
            shoes("Heeled slingbacks", warmth: 1, construction: .heeled),
            shoes("Leather loafers", warmth: 1, construction: .structuredClosed)
        ]

        var quiet = StyleRequest(originalText: "coffee downstairs")
        quiet.constraints.effortScope = .confirmed(.fastClothesAndShoes)

        var walking = quiet
        walking.constraints.movementDemands = [.confirmed(.walking)]

        let quietLook = engine.recommend(context(closet, request: quiet)).look
        let walkingLook = engine.recommend(context(closet, request: walking)).look

        // With nothing said about the day, nothing separates the two shoes and
        // the published tie-break — closet order — decides.
        XCTAssertEqual(quietLook?.items.last?.name, "Heeled slingbacks")
        XCTAssertEqual(walkingLook?.items.last?.name, "Leather loafers")
    }

    func testTheWholeLookIsScoredRatherThanEachPieceAlone() {
        let businessTop = top("Silk blouse", warmth: 1, formality: .business)
        let casualTop = top("Ribbed tee", warmth: 1, formality: .casual)

        let withTrousers = [
            businessTop,
            casualTop,
            bottom("Tailored trousers", warmth: 2, formality: .business),
            shoes("Leather loafers", warmth: 1, formality: .business)
        ]
        let withJeans = [
            businessTop,
            casualTop,
            bottom("Washed jeans", warmth: 2, formality: .casual),
            shoes("White trainers", warmth: 1, formality: .casual)
        ]

        // Identical tops, identical per-piece merit. Only the rest of the look
        // differs, and it changes which top is right.
        XCTAssertEqual(recommend(withTrousers, warmth: nil)?.items.first?.name, "Silk blouse")
        XCTAssertEqual(recommend(withJeans, warmth: nil)?.items.first?.name, "Ribbed tee")
    }

    func testAFitRuleTheUserLovesMovesTheAnswer() {
        let closet = [
            top("Ribbed tee", warmth: 2),
            bottom("Straight trousers", warmth: 2),
            bottom("Low-rise bootcut jeans", warmth: 2),
            shoes("Black boots", warmth: 2)
        ]

        let plain = engine.recommend(context(closet)).look
        XCTAssertEqual(plain?.items[1].name, "Straight trousers", "Nothing separates them, so closet order decides.")

        let profile = PersonalStyleSystem(fitRules: [
            FitRule(subject: .rise, wording: "low-rise bootcut", stance: .love, appliesTo: [.bottom])
        ])
        let loved = engine.recommend(context(closet, profile: profile)).look

        XCTAssertEqual(loved?.items[1].name, "Low-rise bootcut jeans")
        XCTAssertTrue(
            loved?.score.contributingFactors.contains { $0.kind == .fitRule && $0.evidence == .userConfirmed("you love low-rise bootcut") } ?? false
        )
    }

    func testAHardConstraintRuleRemovesAnItemEntirely() {
        let closet = [
            top("Halter top", warmth: 1),
            bottom("Straight trousers", warmth: 2),
            shoes("Black boots", warmth: 2)
        ]
        let profile = PersonalStyleSystem(fitRules: [
            FitRule(
                subject: .braCompatibility,
                wording: "halter necklines",
                stance: .usuallyAvoid,
                appliesTo: [.top],
                isHardConstraint: true
            )
        ])

        guard case .needs(let gaps) = engine.recommend(context(closet, profile: profile)) else {
            return XCTFail("A hard constraint should remove the only top, leaving no look.")
        }
        XCTAssertTrue(gaps.contains { $0.isBlocking && $0.slot == .mainGarment })
    }

    func testAUsuallyAvoidRuleWeighsAgainstAnItemWithoutBanningIt() {
        let closet = [
            top("Oversized poplin shirt", warmth: 1),
            bottom("Straight trousers", warmth: 2),
            shoes("Black boots", warmth: 2)
        ]
        let profile = PersonalStyleSystem(fitRules: [
            FitRule(subject: .volume, wording: "oversized shirts", stance: .usuallyAvoid, appliesTo: [.top])
        ])

        let look = engine.recommend(context(closet, profile: profile)).look
        XCTAssertEqual(look?.items.first?.name, "Oversized poplin shirt", "Usually avoid is a weight, not a ban.")
        XCTAssertTrue(look?.score.contributingFactors.contains { $0.kind == .fitRule && $0.direction == .opposes } ?? false)
    }

    // MARK: - Session overrides

    func testAnActiveOverrideChangesTheAnswerAndAnExpiredOneDoesNot() {
        let preppy = StyleDirection(name: "preppy", priority: .primary)
        let profile = PersonalStyleSystem(directions: [preppy])
        let closet = [
            top("Ribbed tee", warmth: 2),
            bottom("Straight trousers", warmth: 2),
            shoes("Black boots", warmth: 2),
            shoes("Preppy loafers", warmth: 1)
        ]

        let plain = engine.recommend(context(closet, profile: profile)).look
        XCTAssertEqual(plain?.items.last?.name, "Preppy loafers", "The primary direction earns the loafers their place.")

        let live = SessionOverride(
            subject: .styleDirection(preppy.id),
            effect: .suspend,
            statement: "not feeling preppy today",
            createdAt: now.addingTimeInterval(-600),
            expiresAt: now.addingTimeInterval(3_600)
        )
        var suspended = StyleRequest(originalText: "something for today")
        suspended.sessionContext.add(live)
        XCTAssertEqual(
            engine.recommend(context(closet, request: suspended, profile: profile)).look?.items.last?.name,
            "Black boots"
        )

        let stale = SessionOverride(
            subject: .styleDirection(preppy.id),
            effect: .suspend,
            statement: "not feeling preppy yesterday",
            createdAt: now.addingTimeInterval(-90_000),
            expiresAt: now.addingTimeInterval(-3_600)
        )
        var expired = StyleRequest(originalText: "something for today")
        expired.sessionContext.add(stale)
        XCTAssertEqual(
            engine.recommend(context(closet, request: expired, profile: profile)).look?.items.last?.name,
            "Preppy loafers",
            "An override that has run out stops applying on its own."
        )
    }

    func testAnUnmappedOverrideIsRecordedAsUnknownRatherThanGuessedAt() {
        let closet = [top("Ribbed tee", warmth: 2), bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)]
        var request = StyleRequest(originalText: "make it interesting")
        request.sessionContext.add(
            SessionOverride(
                subject: .custom("more sparkle"),
                effect: .emphasise,
                statement: "more sparkle",
                createdAt: now.addingTimeInterval(-60),
                expiresAt: now.addingTimeInterval(3_600)
            )
        )

        let look = engine.recommend(context(closet, request: request)).look
        let unknowns = look?.score.unknowns.filter { $0.kind == .sessionOverride } ?? []

        XCTAssertEqual(unknowns.count, 1)
        XCTAssertEqual(unknowns.first?.contribution, 0)
        XCTAssertTrue(unknowns.first?.detail.contains("more sparkle") ?? false)
    }

    // MARK: - Determinism

    func testTheSameClosetRequestAndProfileGiveTheIdenticalAnswer() {
        let closet = fullCloset()
        var request = StyleRequest(originalText: "long day on campus then dinner")
        request.constraints.warmthNeeds = .confirmed(.cool)
        request.constraints.movementDemands = [.confirmed(.walking), .confirmed(.sittingAfterEating)]
        let profile = PersonalStyleSystem(
            directions: [StyleDirection(name: "preppy", priority: .primary)],
            fitRules: [FitRule(subject: .rise, wording: "low-rise bootcut", stance: .love, appliesTo: [.bottom])]
        )

        let first = engine.recommend(context(closet, request: request, profile: profile)).look
        let second = engine.recommend(context(closet, request: request, profile: profile)).look

        XCTAssertNotNil(first)
        XCTAssertEqual(first, second, "Same closet, same request, same profile — byte-identical answer.")
        XCTAssertEqual(first?.outfit.id, second?.outfit.id, "Even the graph identifiers are derived, not random.")
    }

    func testTiesBreakOnClosetOrderAndNotOnDictionaryOrdering() {
        // Three tops that are identical in every scored respect.
        let closet = [
            top("Alpha tee", warmth: 2),
            top("Bravo tee", warmth: 2),
            top("Charlie tee", warmth: 2),
            bottom("Straight trousers", warmth: 2),
            shoes("Black boots", warmth: 2)
        ]

        for _ in 0..<25 {
            XCTAssertEqual(engine.recommend(context(closet)).look?.items.first?.name, "Alpha tee")
        }

        // Reordering the closet changes the answer, which is the point: the
        // rule is "the first one you added", not "whatever the hash gives".
        let reordered = [closet[2], closet[1], closet[0], closet[3], closet[4]]
        XCTAssertEqual(engine.recommend(context(reordered)).look?.items.first?.name, "Charlie tee")
    }

    // MARK: - Learning permission

    func testFeedbackWithoutPermissionCannotInfluenceARecommendation() {
        let disliked = top("Cotton tee", warmth: 2)
        let untried = top("Silk shell", warmth: 2)
        let closet = [disliked, untried, bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)]

        let pastOutfit = Outfit(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            layers: [OutfitLayer(slot: .mainGarment, role: .shirt, itemID: disliked.id)],
            status: .worn
        )
        let badDay = WearFeedback(
            outfitID: pastOutfit.id,
            recordedAt: now.addingTimeInterval(-86_400),
            wasWorn: true,
            comfortAtEnd: .bad,
            confidence: .bad
        )

        var withheld = FeedbackLedger()
        withheld.record(badDay)
        XCTAssertTrue(withheld.learnable.isEmpty, "Silence is not consent.")

        let withheldLook = engine.recommend(
            RecommendationContext(closet: closet, profile: PersonalStyleSystem(), ledger: withheld, wornHistory: [pastOutfit], now: now)
        ).look
        XCTAssertEqual(withheldLook?.items.first?.name, "Cotton tee", "Unreleased feedback must not move the answer at all.")
        XCTAssertFalse(withheldLook?.score.allFactors.contains { $0.kind == .learnedFeedback } ?? true)

        var released = FeedbackLedger()
        var granted = badDay
        granted.grantLearningPermission()
        released.record(granted)

        let releasedLook = engine.recommend(
            RecommendationContext(closet: closet, profile: PersonalStyleSystem(), ledger: released, wornHistory: [pastOutfit], now: now)
        ).look
        XCTAssertEqual(releasedLook?.items.first?.name, "Silk shell", "Released feedback is the only thing that learns.")

        // And the piece it learned against is still offered as a swap, with the
        // learned signal named as the thing that changes.
        let topLayer = releasedLook?.outfit.layers(in: .mainGarment).first
        let swap = topLayer.flatMap { releasedLook?.alternatives(forLayerID: $0.id) }?.options.first
        XCTAssertEqual(swap?.item.name, "Cotton tee")
        XCTAssertEqual(swap?.kind, .learnedFeedback)
        XCTAssertEqual(swap?.reason, "one you told Lumii did not work")
    }

    func testAnExplicitExceptionIsNoMoreUsableThanSilence() {
        let disliked = top("Cotton tee", warmth: 2)
        let closet = [disliked, top("Silk shell", warmth: 2), bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)]
        let pastOutfit = Outfit(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            layers: [OutfitLayer(slot: .mainGarment, role: .shirt, itemID: disliked.id)],
            status: .worn
        )

        var exception = WearFeedback(outfitID: pastOutfit.id, wasWorn: true, comfortAtEnd: .bad, confidence: .bad)
        exception.markAsException()
        var ledger = FeedbackLedger()
        ledger.record(exception)

        XCTAssertTrue(ledger.learnable.isEmpty)
        XCTAssertEqual(
            engine.recommend(
                RecommendationContext(closet: closet, ledger: ledger, wornHistory: [pastOutfit], now: now)
            ).look?.items.first?.name,
            "Cotton tee"
        )
    }

    // MARK: - Dependencies

    func testAConfirmedStrapExposingNecklineRaisesTheDependency() {
        var halter = top("Linen halter", warmth: 1)
        halter.attributes.neckline = .confirmed(.halter)

        let look = engine.recommend(context([halter, bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)])).look
        let dependency = look?.outfit.dependencies.first

        XCTAssertEqual(look?.outfit.dependencies.count, 1)
        XCTAssertEqual(dependency?.kind, .requiresSolution)
        XCTAssertEqual(dependency?.resolution, .unresolved, "A confirmed cut is a real question, not a maybe.")
        XCTAssertTrue(dependency?.explanation.contains("halter") ?? false)
        XCTAssertTrue(dependency?.explanation.contains("bra straps") ?? false)
    }

    func testAnUncertainNecklineIsFlaggedUnknownRatherThanTreatedAsAProblem() {
        var halter = top("Linen halter", warmth: 1)
        halter.attributes.neckline = .derived(.halter, from: .imageInferred, confidence: .low)

        let look = engine.recommend(context([halter, bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)])).look

        XCTAssertEqual(look?.outfit.dependencies.count, 1)
        if case .unknown(let reason)? = look?.outfit.dependencies.first?.resolution {
            XCTAssertTrue(reason.contains("not certain"))
        } else {
            XCTFail("A low-confidence guess about a neckline must not become an outstanding problem.")
        }
        XCTAssertTrue(look?.outfit.outstandingDependencies.isEmpty ?? false)
    }

    func testNoNecklineAttributeRaisesNothingAtAll() {
        let plain = top("Ribbed tee", warmth: 2)
        XCTAssertNil(plain.attributes.neckline)

        let look = engine.recommend(context([plain, bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)])).look
        XCTAssertEqual(look?.outfit.dependencies, [], "Unknown means unknown. Nothing is guessed from an absent attribute.")
    }

    func testASheerMainGarmentAsksForAnUnderlayerAndAnOpaqueOneDoesNot() {
        var sheer = top("Sheer blouse", warmth: 1)
        sheer.attributes.opacity = .confirmed(.sheer)
        var opaque = top("Sheer blouse", warmth: 1)
        opaque.attributes.opacity = .confirmed(.opaque)

        let rest = [bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)]

        let sheerLook = engine.recommend(context([sheer] + rest)).look
        XCTAssertEqual(sheerLook?.outfit.dependencies.count, 1)
        XCTAssertTrue(sheerLook?.outfit.dependencies.first?.explanation.contains("sheer enough") ?? false)

        XCTAssertEqual(engine.recommend(context([opaque] + rest)).look?.outfit.dependencies, [])
    }

    func testShoesOnlyAskForSocksOnceTheDayIsDescribed() {
        var loafers = shoes("Leather loafers", warmth: 1, construction: .structuredClosed)
        loafers.attributes.footConstruction = .confirmed(.structuredClosed)
        let closet = [top("Ribbed tee", warmth: 2), bottom("Straight trousers", warmth: 2), loafers]

        // Nothing said about the day: Lumii does not invent a long one.
        XCTAssertEqual(engine.recommend(context(closet)).look?.outfit.dependencies, [])

        var walking = StyleRequest(originalText: "walking all afternoon")
        walking.constraints.movementDemands = [.confirmed(.walking)]
        let walked = engine.recommend(context(closet, request: walking)).look

        XCTAssertEqual(walked?.outfit.dependencies.count, 1)
        XCTAssertTrue(walked?.outfit.dependencies.first?.explanation.contains("socks or hosiery") ?? false)
    }

    func testADependencyIsSatisfiedByAPieceAlreadyInTheLook() {
        var halter = top("Linen halter", warmth: 1)
        halter.attributes.neckline = .confirmed(.halter)
        let convertible = ClosetItem(name: "Convertible bra", category: .foundation, roles: [.convertibleBra], warmth: 0)

        let look = engine.recommend(
            context([halter, bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2), convertible])
        ).look

        XCTAssertTrue(look?.items.contains { $0.name == "Convertible bra" } ?? false)
        XCTAssertTrue(look?.outfit.outstandingDependencies.isEmpty ?? false)
        if case .satisfied? = look?.outfit.dependencies.first?.resolution {} else {
            XCTFail("The convertible bra in the look should resolve the strap question.")
        }
    }

    // MARK: - One item, several roles

    func testOnePieceCanCoverTwoJobsInsteadOfAskingForASecond() {
        let bodysuit = ClosetItem(name: "Ribbed bodysuit", category: .top, roles: [.bodysuit], warmth: 2)
        let look = engine.recommend(
            context([bodysuit, bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)])
        ).look

        XCTAssertEqual(look?.items.count, 3)
        XCTAssertTrue(look?.score.lookFactors.contains { $0.kind == .multiRole } ?? false)
        XCTAssertFalse(look?.gaps.contains { $0.slot == .foundation } ?? true, "Nothing is missing; one piece is doing both jobs.")
    }

    // MARK: - Sparse closets

    func testASparseClosetAsksForTheMissingRoleRatherThanReturningABadOutfit() {
        let closet = [top("Ribbed tee", warmth: 2)]

        guard case .needs(let gaps) = engine.recommend(context(closet)) else {
            return XCTFail("A closet with one top cannot make a look.")
        }
        XCTAssertTrue(gaps.allSatisfy(\.isBlocking))
        XCTAssertTrue(gaps.contains { $0.slot == .mainGarment })
        XCTAssertTrue(gaps.contains { $0.slot == .footSystem })
        XCTAssertTrue(gaps.allSatisfy { !$0.request.isEmpty })
    }

    func testAGapNamesThePieceTheUserOwnsButCannotWearToday() {
        let closet = [
            top("Ribbed tee", warmth: 2),
            ClosetItem(name: "Wide trousers", category: .bottom, availability: .laundry, warmth: 2),
            shoes("Black boots", warmth: 2)
        ]

        guard case .needs(let gaps) = engine.recommend(context(closet)) else {
            return XCTFail("The only bottom is in the laundry.")
        }
        let bottomGap = gaps.first { $0.slot == .mainGarment }
        XCTAssertEqual(bottomGap?.request, "This look needs the bottom. Your Wide trousers would do it, but it is in the laundry.")
    }

    func testAnEmptyClosetDoesNotCrashAndSaysWhatIsNeeded() {
        guard case .needs(let gaps) = engine.recommend(context([])) else {
            return XCTFail("An empty closet cannot make a look.")
        }
        XCTAssertFalse(gaps.isEmpty)
    }

    // MARK: - Alternatives

    func testAlternativesAreRankedExcludeTheWornItemAndCarryAReason() {
        var walking = StyleRequest(originalText: "on my feet all day")
        walking.constraints.movementDemands = [.confirmed(.walking)]

        let closet = [
            top("Ribbed tee", warmth: 2),
            bottom("Straight trousers", warmth: 2),
            shoes("Heeled slingbacks", warmth: 1, construction: .heeled),
            shoes("Leather loafers", warmth: 1, construction: .structuredClosed),
            shoes("Suede boots", warmth: 2, construction: .boot),
            shoes("Laundry sneakers", warmth: 1, construction: .athletic, availability: .laundry)
        ]

        let look = engine.recommend(context(closet, request: walking)).look
        let shoeLayer = look?.outfit.layers(in: .footSystem).first
        let swaps = shoeLayer.flatMap { look?.alternatives(forLayerID: $0.id) }

        XCTAssertEqual(look?.items.last?.name, "Leather loafers")
        XCTAssertNotNil(swaps)
        XCTAssertFalse(swaps?.options.contains { $0.item.id == shoeLayer?.itemID } ?? true, "Never offer what is already on.")
        XCTAssertFalse(swaps?.options.contains { $0.item.name == "Laundry sneakers" } ?? true, "Never offer what cannot be worn today.")
        XCTAssertEqual(swaps?.options.map(\.item.name), ["Suede boots", "Heeled slingbacks"], "Ranked by what they do to the look.")
        XCTAssertTrue(swaps?.options.allSatisfy { !$0.reason.isEmpty } ?? false)
        XCTAssertEqual(swaps?.options.last?.reason, "less steady for walking")
    }

    func testASwapThatSolvesTheBraQuestionSaysSo() {
        var halter = top("Linen halter", warmth: 1)
        halter.attributes.neckline = .confirmed(.halter)
        var crew = top("Cotton crew", warmth: 1)
        crew.attributes.neckline = .confirmed(.crew)

        let look = engine.recommend(
            context([halter, crew, bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)])
        ).look
        let topLayer = look?.outfit.layers(in: .mainGarment).first { $0.itemID == halter.id }
        let swaps = topLayer.flatMap { look?.alternatives(forLayerID: $0.id) }

        XCTAssertEqual(swaps?.options.first?.item.name, "Cotton crew")
        XCTAssertEqual(swaps?.options.first?.reason, "works with your everyday bra")
    }

    // MARK: - Explainability

    func testTheExplanationIsStructuredAndEveryFactorCarriesItsEvidence() {
        var request = StyleRequest(originalText: "cold walk to the studio")
        request.constraints.warmthNeeds = .confirmed(.cold)

        let profile = PersonalStyleSystem(directions: [StyleDirection(name: "preppy", priority: .primary)])
        let closet = fullCloset()
        let look = engine.recommend(context(closet, request: request, profile: profile)).look

        let factors = look?.score.contributingFactors ?? []
        XCTAssertFalse(factors.isEmpty)
        XCTAssertTrue(factors.allSatisfy { !$0.detail.isEmpty })
        XCTAssertTrue(factors.allSatisfy { !$0.evidence.summary.isEmpty }, "Every factor is traceable to a rule or a user-approved input.")
        XCTAssertTrue(factors.allSatisfy { $0.direction != .unknown })
        XCTAssertEqual(factors.map { abs($0.contribution) }, factors.map { abs($0.contribution) }.sorted(by: >))

        // The reason is built from the same structure, not written separately.
        let reason = look?.reason
        XCTAssertFalse(reason?.clauses.isEmpty ?? true)
        XCTAssertTrue(reason?.clauses.allSatisfy { !$0.text.isEmpty } ?? false)
        XCTAssertTrue(reason?.sentence.hasSuffix(".") ?? false)
        XCTAssertTrue(reason?.clauses.allSatisfy { clause in factors.contains { $0.detail == clause.text } } ?? false)
    }

    func testAnUnknownAttributeIsReportedAsUnknownAndNeverGuessed() {
        var request = StyleRequest(originalText: "cold today")
        request.constraints.warmthNeeds = .confirmed(.cold)

        let mystery = ClosetItem(name: "Mystery cardigan", category: .layer)
        let closet = [top("Ribbed tee", warmth: 2), bottom("Straight trousers", warmth: 2), mystery, shoes("Black boots", warmth: 2)]

        let look = engine.recommend(context(closet, request: request)).look
        let warmthFactors = look?.score.allFactors.filter { $0.kind == .warmth } ?? []
        let unknown = warmthFactors.filter { $0.direction == .unknown }

        XCTAssertTrue(unknown.contains { $0.detail.contains("Mystery cardigan") })
        XCTAssertTrue(unknown.allSatisfy { $0.contribution == 0 }, "An unknown never moves the score.")
        XCTAssertTrue(look?.caveats.contains { $0.confidence == .unknown && $0.text.contains("Mystery cardigan") } ?? false)
    }

    func testACaveatIsOnlyRaisedWhereEvidenceSupportsOne() {
        let closet = [top("Ribbed tee", warmth: 2), bottom("Straight trousers", warmth: 2), shoes("Black boots", warmth: 2)]
        let look = engine.recommend(context(closet)).look

        XCTAssertEqual(look?.caveats, [], "Everything is known and nothing is wrong; there is nothing to warn about.")
    }

    func testTheUsersOwnFitNoteForTodaysBodyStateIsSurfaced() {
        var jeans = bottom("Dark jeans", warmth: 2)
        jeans.confirmFitNote("waistband folds when I'm bloated", bodyState: "bloated", situation: "sitting")

        var request = StyleRequest(originalText: "feeling bloated today")
        request.constraints.bodyState = [.confirmed(.bloated)]

        let look = engine.recommend(
            context([top("Ribbed tee", warmth: 2), jeans, shoes("Black boots", warmth: 2)], request: request)
        ).look

        XCTAssertTrue(
            look?.caveats.contains { $0.kind == .comfort && $0.text.contains("waistband folds") && $0.confidence == .certain } ?? false
        )
    }

    // MARK: - The user's own formula

    func testASavedOccasionFormulaShapesTheLookItself() {
        let formula = OutfitFormula(
            name: "campus",
            steps: [
                FormulaStep(role: .cami, description: "fitted base"),
                FormulaStep(role: .jeans, description: "intentional bottom"),
                FormulaStep(role: .midLayer, description: "one light third piece"),
                FormulaStep(role: .shoes, description: "flat shoes")
            ],
            isDefaultFallback: true
        )
        let profile = PersonalStyleSystem(occasionModes: [OccasionMode(name: "campus", formulas: [formula])])

        var request = StyleRequest(originalText: "campus all day")
        request.constraints.occasion = .confirmed("campus")

        let closet = [
            ClosetItem(name: "Lace cami", category: .top, roles: [.cami], warmth: 1),
            ClosetItem(name: "Ribbed tee", category: .top, roles: [.tee], warmth: 2),
            ClosetItem(name: "Low-rise bootcut jeans", category: .bottom, roles: [.jeans], warmth: 2),
            ClosetItem(name: "Cream cardigan", category: .layer, roles: [.midLayer], warmth: 3),
            shoes("Black boots", warmth: 2)
        ]

        let look = engine.recommend(context(closet, request: request, profile: profile)).look

        XCTAssertEqual(look?.items.map(\.name), ["Lace cami", "Low-rise bootcut jeans", "Cream cardigan", "Black boots"])
        XCTAssertEqual(look?.outfit.layers.compactMap(\.note), ["fitted base", "intentional bottom", "one light third piece", "flat shoes"])
        XCTAssertTrue(look?.score.contributingFactors.contains { $0.kind == .formula } ?? false)
    }

    // MARK: - Fixtures

    private func context(
        _ closet: [ClosetItem],
        request: StyleRequest? = nil,
        profile: PersonalStyleSystem = PersonalStyleSystem()
    ) -> RecommendationContext {
        RecommendationContext(
            closet: closet,
            request: request ?? StyleRequest(originalText: "something for today"),
            profile: profile,
            now: now
        )
    }

    private func recommend(_ closet: [ClosetItem], warmth: WarmthNeed?) -> StyledRecommendation? {
        var request = StyleRequest(originalText: "something for today")
        if let warmth { request.constraints.warmthNeeds = .confirmed(warmth) }
        return engine.recommend(context(closet, request: request)).look
    }

    private func top(_ name: String, warmth: Int, formality: FormalityLevel? = nil) -> ClosetItem {
        var item = ClosetItem(name: name, category: .top, roles: [.shirt], warmth: warmth)
        if let formality { item.attributes.formality = .confirmed(formality) }
        return item
    }

    private func bottom(_ name: String, warmth: Int, formality: FormalityLevel? = nil) -> ClosetItem {
        var item = ClosetItem(name: name, category: .bottom, roles: [.trousers], warmth: warmth)
        if let formality { item.attributes.formality = .confirmed(formality) }
        return item
    }

    private func layer(_ name: String, warmth: Int) -> ClosetItem {
        ClosetItem(name: name, category: .layer, roles: [.midLayer], warmth: warmth)
    }

    private func shoes(
        _ name: String,
        warmth: Int,
        construction: FootConstruction? = nil,
        formality: FormalityLevel? = nil,
        availability: Availability = .clean
    ) -> ClosetItem {
        var item = ClosetItem(name: name, category: .shoes, roles: [.shoes], availability: availability, warmth: warmth)
        if let construction { item.attributes.footConstruction = .confirmed(construction) }
        if let formality { item.attributes.formality = .confirmed(formality) }
        return item
    }

    private func fullCloset() -> [ClosetItem] {
        [
            top("Ribbed tee", warmth: 2),
            top("Silk blouse", warmth: 1, formality: .business),
            bottom("Straight trousers", warmth: 2),
            bottom("Low-rise bootcut jeans", warmth: 2),
            layer("Cream cardigan", warmth: 3),
            layer("Wool puffer", warmth: 5),
            shoes("Preppy loafers", warmth: 1, construction: .structuredClosed),
            shoes("Heeled slingbacks", warmth: 1, construction: .heeled)
        ]
    }
}
