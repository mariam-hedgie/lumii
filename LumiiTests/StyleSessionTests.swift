import XCTest
@testable import Lumii

/// Preferences have scope. "Not in the mood for oversized today" must expire on
/// its own and must never turn into "never suggest oversized" without the user
/// saying so.
final class StyleSessionTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 780_000_000)

    // MARK: - Expiry

    func testAnOverrideAppliesInsideItsWindowAndStopsAtTheEdge() {
        let override = SessionOverride.lasting(
            3600,
            subject: .coverage,
            effect: .suspend,
            statement: "not in the mood for oversized",
            now: now
        )

        XCTAssertTrue(override.isActive(at: now))
        XCTAssertTrue(override.isActive(at: now.addingTimeInterval(1800)))
        XCTAssertFalse(override.isActive(at: now.addingTimeInterval(3600)), "Expiry is exclusive.")
        XCTAssertTrue(override.hasExpired(at: now.addingTimeInterval(3600)))
        XCTAssertFalse(override.isActive(at: now.addingTimeInterval(7200)))
    }

    func testAnOverrideDoesNotApplyBeforeItWasCreated() {
        let override = SessionOverride.lasting(3600, subject: .palette, effect: .soften, now: now)

        XCTAssertFalse(override.isActive(at: now.addingTimeInterval(-1)))
    }

    func testASessionReadsOnlyLiveOverridesEvenIfNothingHasPruned() {
        var session = SessionContext(startedAt: now)
        session.add(.lasting(3600, subject: .coverage, effect: .suspend, statement: "more coverage today", now: now))
        session.add(.lasting(86_400, subject: .warmthTolerance, effect: .emphasise, statement: "I run cold", now: now))

        let later = now.addingTimeInterval(7200)

        XCTAssertEqual(session.activeOverrides(at: now).count, 2)
        XCTAssertEqual(session.activeOverrides(at: later).map(\.subject), [.warmthTolerance])
        XCTAssertEqual(session.expiredOverrides(at: later).map(\.subject), [.coverage])
        XCTAssertEqual(session.overrides.count, 2, "Nothing was pruned; the read filtered by time.")
    }

    func testASuspendedRuleStopsBeingSuspendedOnceTheOverrideExpires() {
        let ruleID = UUID()
        var session = SessionContext(startedAt: now)
        session.add(.lasting(3600, subject: .fitRule(ruleID), effect: .suspend, now: now))

        XCTAssertTrue(session.isSuspended(.fitRule(ruleID), at: now))
        XCTAssertFalse(session.isSuspended(.fitRule(ruleID), at: now.addingTimeInterval(3601)))
    }

    func testTheMostRecentOverrideForASubjectWins() {
        var session = SessionContext(startedAt: now)
        session.add(.lasting(86_400, subject: .coverage, effect: .suspend, statement: "first", now: now))
        session.add(.lasting(86_400, subject: .coverage, effect: .emphasise, statement: "changed my mind", now: now.addingTimeInterval(60)))

        let active = session.activeOverride(for: .coverage, at: now.addingTimeInterval(120))

        XCTAssertEqual(active?.effect, .emphasise)
        XCTAssertEqual(active?.statement.originalText, "changed my mind")
    }

    func testAnEndOfDayOverrideExpiresAtMidnightRatherThanLingering() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let midMorning = calendar.date(from: DateComponents(year: 2026, month: 8, day: 24, hour: 9))!

        let override = SessionOverride.forTheRestOfToday(
            subject: .bodyState,
            effect: .emphasise,
            statement: "bloated today",
            now: midMorning,
            calendar: calendar
        )

        XCTAssertTrue(override.isActive(at: calendar.date(from: DateComponents(year: 2026, month: 8, day: 24, hour: 23))!))
        XCTAssertFalse(override.isActive(at: calendar.date(from: DateComponents(year: 2026, month: 8, day: 25, hour: 0))!))
    }

    func testPruningIsHousekeepingNotCorrectness() {
        var session = SessionContext(startedAt: now)
        session.add(.lasting(60, subject: .palette, effect: .soften, now: now))

        session.pruneExpired(at: now.addingTimeInterval(120))

        XCTAssertTrue(session.overrides.isEmpty)
        XCTAssertTrue(session.activeOverrides(at: now.addingTimeInterval(120)).isEmpty)
    }

    // MARK: - Session context never silently becomes a preference

    func testAnOverrideOnlyBecomesAPreferenceThroughAnExplicitConfirmation() {
        var system = PersonalStyleSystem()
        let override = SessionOverride.lasting(3600, subject: .palette, effect: .soften, statement: "less pink today", now: now)

        XCTAssertTrue(system.promotedPreferences.isEmpty)

        system.adopt(
            override,
            as: .permanent,
            confirmedBy: UserConfirmation(statement: "yes, keep this", confirmedAt: now)
        )

        XCTAssertEqual(system.promotedPreferences.count, 1)
        XCTAssertEqual(system.promotedPreferences[0].scope, .permanent)
        XCTAssertEqual(system.promotedPreferences[0].statement.originalText, "less pink today")
        XCTAssertEqual(system.promotedPreferences[0].confirmation.statement, "yes, keep this")
    }

    func testTheRequestsOwnConstraintsLeaveTheStyleSystemAlone() {
        var request = StyleRequest(originalText: "bloated, bowling then dessert, probably photos")
        request.constraints.bodyState = [.derived(.bloated, from: .imageInferred, confidence: .medium)]
        request.constraints.intent = [.derived(.photoReady, from: .imageInferred, confidence: .medium)]
        let system = PersonalStyleSystem()

        // There is no API that writes request constraints into the style system.
        // Promotion is the only route, and it demands a UserConfirmation.
        XCTAssertTrue(system.promotedPreferences.isEmpty)
        XCTAssertEqual(request.constraints.confirmedIntents, [], "Nothing derived counts as confirmed.")
        XCTAssertEqual(request.constraints.allBodyState, [.bloated])
    }

    func testARequestKeepsTheUsersWordingWhateverHappensToItsConstraints() {
        let text = "  I'm bloated, want to look hot but not think about my stomach  "
        var request = StyleRequest(originalText: text)

        request.constraints.coverage = .confirmed(.coverStomach)
        request.constraints.intent = [.confirmed(.aLittleHot)]

        XCTAssertEqual(request.originalText, text)
        XCTAssertEqual(request.constraints.confirmedIntents, [.aLittleHot])
    }

    func testAWhitespaceOnlyRequestIsNotUsable() {
        XCTAssertFalse(StyleRequest(originalText: " \n\t ").isUsable)
        XCTAssertTrue(StyleRequest(originalText: "dinner after class").isUsable)
    }

    func testUnconfirmedConstraintsAreListedSoTheUserCanCorrectThem() {
        var request = StyleRequest(originalText: "bowling then dessert, might be cold later")
        request.constraints.occasion = .derived("bowling", from: .imageInferred, confidence: .medium)
        request.constraints.activity = .confirmed("bowling then dessert")
        request.constraints.warmthNeeds = .derived(.cool, from: .imageInferred, confidence: .low)

        let unconfirmed = request.constraints.unconfirmedSummaries

        XCTAssertTrue(unconfirmed.contains("occasion: bowling"))
        XCTAssertTrue(unconfirmed.contains("warmth: cool"))
        XCTAssertFalse(unconfirmed.contains { $0.hasPrefix("activity") })
    }

    func testRequirementsAreDerivedFromConstraintsRatherThanStoredOnTheRequest() {
        var request = StyleRequest(originalText: "it will get cold later")
        request.constraints.warmthNeeds = .confirmed(.cold)
        request.constraints.effortScope = .confirmed(.fullLook)

        let requirements = request.requirements()

        XCTAssertTrue(requirements.needsWarmLayer)
        XCTAssertEqual(requirements.minimumOuterLayerWarmth, .warm)
        XCTAssertEqual(requirements.scope, .fullLook)
        XCTAssertEqual(requirements.requiredCategories, [.top, .bottom, .layer, .shoes])
    }

    func testAMildDayDoesNotDemandALayer() {
        var request = StyleRequest(originalText: "warm afternoon on campus")
        request.constraints.warmthNeeds = .confirmed(.warm)

        XCTAssertFalse(request.requirements().needsWarmLayer)
        XCTAssertEqual(request.requirements().requiredCategories, [.top, .bottom, .shoes])
    }

    func testAChangeableDayAsksForRemovableLayers() {
        XCTAssertTrue(WarmthNeed.variableNeedsLayers.requiresWarmLayer)
        XCTAssertEqual(WarmthNeed.variableNeedsLayers.minimumOuterLayerWarmth, .light)
    }

    func testTheEngineWarnsWhenTheChosenLayerIsThinnerThanTheDayNeeds() {
        var request = StyleRequest(originalText: "freezing out")
        request.constraints.warmthNeeds = .confirmed(.cold)

        let recommendation = OutfitRecommendationEngine().recommend(
            from: [
                ClosetItem(name: "White scoop", category: .top, warmth: 1),
                ClosetItem(name: "Dark jeans", category: .bottom, warmth: 2),
                ClosetItem(name: "Thin cardigan", category: .layer, warmth: 1),
                ClosetItem(name: "Black boots", category: .shoes, warmth: 2)
            ],
            for: request.requirements()
        )

        let weatherNotes = recommendation?.caveats.filter { $0.kind == .weather } ?? []
        XCTAssertTrue(weatherNotes.contains { $0.text.contains("Thin cardigan") && $0.text.contains("may not be warm enough") })
    }

    // MARK: - The style system itself

    func testTheStyleSystemHoldsSeveralActiveDirectionsRankedByPriority() {
        let y2k = StyleDirection(name: "casual Y2K", priority: .primary)
        let preppy = StyleDirection(name: "Northeast preppy", priority: .available)
        let work = StyleDirection(name: "old money for work", priority: .growingInto)
        let system = PersonalStyleSystem(directions: [preppy, work, y2k])

        let active = system.activeDirections(at: now)

        XCTAssertEqual(active.map(\.name), ["casual Y2K", "old money for work", "Northeast preppy"])
    }

    func testAPausedOrNotTodayDirectionDropsOutWithoutBeingDeleted() {
        var system = PersonalStyleSystem(directions: [
            StyleDirection(name: "casual Y2K", priority: .primary),
            StyleDirection(name: "soft feminine", priority: .notToday)
        ])
        system.pauseDirection(id: system.directions[0].id)

        XCTAssertTrue(system.activeDirections(at: now).isEmpty)
        XCTAssertEqual(system.directions.count, 2, "Pausing is not deleting.")
    }

    func testASessionOverrideCanSuspendOneDirectionForTodayOnly() {
        let y2k = StyleDirection(name: "casual Y2K", priority: .primary)
        let system = PersonalStyleSystem(directions: [y2k])
        var session = SessionContext(startedAt: now)
        session.add(.lasting(3600, subject: .styleDirection(y2k.id), effect: .suspend, now: now))

        XCTAssertTrue(system.activeDirections(at: now, session: session).isEmpty)
        XCTAssertEqual(
            system.activeDirections(at: now.addingTimeInterval(3601), session: session).map(\.name),
            ["casual Y2K"],
            "Once the override expires the direction is back on its own."
        )
    }

    func testADirectionScopedToOneOccasionOnlyAppliesThere() {
        let internship = OccasionMode(name: "Internship")
        let work = StyleDirection(name: "old money for work", priority: .primary, applicableOccasionIDs: [internship.id])
        let system = PersonalStyleSystem(directions: [work], occasionModes: [internship])

        XCTAssertEqual(system.activeDirections(at: now, occasionID: internship.id).map(\.name), ["old money for work"])
        XCTAssertTrue(system.activeDirections(at: now, occasionID: UUID()).isEmpty)
        XCTAssertTrue(system.activeDirections(at: now, occasionID: nil).isEmpty)
    }

    func testAvoidAndNeedsASolutionAreKeptApart() {
        let avoid = FitRule(subject: .volume, wording: "big shapeless tops", stance: .usuallyAvoid, appliesTo: [.top])
        let solvable = FitRule(
            subject: .neckline,
            wording: "extreme plunge",
            stance: .onlyWithSolution("an intentional cami underneath"),
            appliesTo: [.top]
        )
        let system = PersonalStyleSystem(fitRules: [avoid, solvable])

        let (blocking, needingSolution) = system.blockingAndSolvableRules(for: .top, at: now)

        XCTAssertEqual(blocking.map { $0.wording.originalText }, ["big shapeless tops"])
        XCTAssertEqual(needingSolution.map { $0.wording.originalText }, ["extreme plunge"])
    }

    func testAHardConstraintIsNotSomethingAMoodOverrideCanSetAside() {
        let hard = FitRule(
            subject: .braCompatibility,
            wording: "must accommodate my bra",
            stance: .usuallyAvoid,
            isHardConstraint: true
        )
        let soft = FitRule(subject: .volume, wording: "not in the mood for oversized", stance: .usuallyAvoid)
        let system = PersonalStyleSystem(fitRules: [hard, soft])
        var session = SessionContext(startedAt: now)
        session.add(.lasting(3600, subject: .fitRule(hard.id), effect: .suspend, now: now))
        session.add(.lasting(3600, subject: .fitRule(soft.id), effect: .suspend, now: now))

        let active = system.activeFitRules(for: .top, at: now, session: session)

        XCTAssertEqual(active.map { $0.wording.originalText }, ["must accommodate my bra"])
    }

    func testTheSystemCanSayWhichPartOfItselfDroveALook() {
        let y2k = StyleDirection(name: "casual Y2K", priority: .primary)
        let soft = StyleDirection(name: "soft feminine", priority: .available)
        let system = PersonalStyleSystem(directions: [y2k, soft])

        XCTAssertEqual(system.explanation(for: [y2k.id]), "This leans on your casual Y2K direction.")
        XCTAssertEqual(
            system.explanation(for: [y2k.id, soft.id]),
            "This mixes your casual Y2K and soft feminine directions."
        )
        XCTAssertEqual(system.explanation(for: []), "This follows your saved formula.")
    }
}
