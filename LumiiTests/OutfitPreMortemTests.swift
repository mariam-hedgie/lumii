import XCTest
@testable import Lumii

/// The check Lumii runs before you leave the house.
///
/// A pre-mortem asks "if this outfit goes wrong today, how?" — sitting all
/// afternoon, walking further than you thought, a strap that needs a different
/// bra, a room that will be cold. The point is not to score the outfit. It is
/// to say the one thing a person would want to have known at 7am and cannot
/// see by looking at the clothes on the bed.
///
/// Its hardest requirement is what it must **not** do. Almost none of this is
/// knowable from a photograph, and most closets do not carry the facts. So
/// every check has to be able to answer `unknown`, and an unknown has to be
/// worth reading — "lumii does not know how much this stretches; you would
/// know if you have sat in it" rather than a shrug.
final class OutfitPreMortemTests: XCTestCase {

    // MARK: - Honest unknowns

    func testACheckWithNothingToGoOnReturnsUnknownRatherThanFine() {
        // The failure mode: a closet with no fabric or stretch recorded looks
        // exactly like a closet where everything is fine, and "no risks found"
        // on an outfit Lumii knows nothing about is a lie by omission.
        let bare = ClosetItem(name: "Black trousers", category: .bottom)
        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [bare]),
            closet: [bare],
            plan: DayPlan(sittingFor: .hours(4))
        )
        let sitting = findings.first { $0.concern == .sitting }
        XCTAssertEqual(sitting?.verdict, .unknown)
        XCTAssertFalse(findings.contains { $0.verdict == .fine && $0.concern == .sitting })
    }

    func testAnUnknownSaysWhatWouldSettleIt() {
        let bare = ClosetItem(name: "Black trousers", category: .bottom)
        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [bare]),
            closet: [bare],
            plan: DayPlan(sittingFor: .hours(4))
        )
        for finding in findings where finding.verdict == .unknown {
            XCTAssertFalse(
                finding.whatWouldSettleIt.isEmpty,
                "\(finding.concern) says it does not know and stops there, which is a shrug"
            )
        }
    }

    func testNoFindingIsPhrasedAsACertaintyUnlessTheUserConfirmedIt() {
        // Provenance decides the verb. A stretch value Vision proposed can
        // only ever produce "likely"; "will" is reserved for something the
        // person said themselves.
        var inferred = ClosetItem(name: "Charcoal tailored trousers", category: .bottom)
        inferred.attributes.stretch = proposed(.none)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [inferred]),
            closet: [inferred],
            plan: DayPlan(sittingFor: .hours(6))
        )
        let sitting = findings.first { $0.concern == .sitting }
        XCTAssertEqual(sitting?.confidence, .likely)
        XCTAssertFalse(
            sitting?.sentence.contains("will ") ?? true,
            "an inferred fact is stated as a certainty: \(sitting?.sentence ?? "")"
        )
    }

    func testAConfirmedFactCanBeStatedPlainly() {
        var stated = ClosetItem(name: "Charcoal tailored trousers", category: .bottom)
        stated.attributes.stretch = .confirmed(.none)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [stated]),
            closet: [stated],
            plan: DayPlan(sittingFor: .hours(6))
        )
        XCTAssertEqual(findings.first { $0.concern == .sitting }?.confidence, .stated)
    }

    // MARK: - The checks find real things

    func testSixHoursSittingInSomethingWithNoStretchIsRaised() {
        var rigid = ClosetItem(name: "Charcoal tailored trousers", category: .bottom)
        rigid.attributes.stretch = .confirmed(.none)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [rigid]),
            closet: [rigid],
            plan: DayPlan(sittingFor: .hours(6))
        )
        let sitting = findings.first { $0.concern == .sitting }
        XCTAssertEqual(sitting?.verdict, .worthKnowing)
        XCTAssertTrue(sitting?.sentence.contains("Charcoal tailored trousers") == true)
    }

    func testTheSameTrousersForATwentyMinuteCoffeeAreNotAProblem() {
        // A pre-mortem that fires on everything is noise, and noise is how a
        // useful warning gets ignored. The plan is half the judgement.
        var rigid = ClosetItem(name: "Charcoal tailored trousers", category: .bottom)
        rigid.attributes.stretch = .confirmed(.none)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [rigid]),
            closet: [rigid],
            plan: DayPlan(sittingFor: .minutes(20))
        )
        XCTAssertNotEqual(findings.first { $0.concern == .sitting }?.verdict, .worthKnowing)
    }

    func testASheerTopWithNothingUnderneathIsRaisedAsCoverage() {
        var sheer = ClosetItem(name: "White lace-trim cami", category: .top)
        sheer.attributes.opacity = .confirmed(.sheer)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [sheer]),
            closet: [sheer],
            plan: DayPlan()
        )
        let coverage = findings.first { $0.concern == .coverage }
        XCTAssertEqual(coverage?.verdict, .worthKnowing)
        XCTAssertTrue(coverage?.sentence.contains("underneath") == true)
    }

    func testASheerTopWithABaseLayerUnderItIsFine() {
        var sheer = ClosetItem(name: "White lace-trim cami", category: .top)
        sheer.attributes.opacity = .confirmed(.sheer)
        var under = ClosetItem(name: "Nude seamless tee", category: .foundation, roles: [.baseLayer])
        under.attributes.opacity = .confirmed(.opaque)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [under, sheer]),
            closet: [under, sheer],
            plan: DayPlan()
        )
        XCTAssertEqual(findings.first { $0.concern == .coverage }?.verdict, .fine)
    }

    func testWalkingFarInSomethingWithNoFootSupportIsRaised() {
        var heels = ClosetItem(name: "Black heeled boots", category: .shoes)
        heels.attributes.footConstruction = .confirmed(.heeled)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [heels]),
            closet: [heels],
            plan: DayPlan(walking: .far)
        )
        XCTAssertEqual(findings.first { $0.concern == .movement }?.verdict, .worthKnowing)
    }

    func testAnOutfitWithNoShoesAtAllSaysSoRatherThanPassingTheFootCheck() {
        let top = ClosetItem(name: "White scoop", category: .top)
        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [top]),
            closet: [top],
            plan: DayPlan(walking: .far)
        )
        XCTAssertEqual(findings.first { $0.concern == .movement }?.verdict, .unknown)
    }

    func testAStraplessTopWithAnOrdinaryBraIsRaisedAsSupport() {
        var strapless = ClosetItem(name: "Black silk cami", category: .top)
        strapless.attributes.neckline = .confirmed(.strapless)
        let bra = ClosetItem(name: "Everyday bra", category: .foundation, roles: [.bra])

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [bra, strapless]),
            closet: [bra, strapless],
            plan: DayPlan()
        )
        let support = findings.first { $0.concern == .support }
        XCTAssertEqual(support?.verdict, .worthKnowing)
        XCTAssertTrue(support?.sentence.contains("strap") == true)
    }

    func testAColdDayInSomethingLightIsRaisedAsWeather() {
        var light = ClosetItem(name: "White scoop", category: .top, warmth: 1)
        light.attributes.warmth = .confirmed(.veryLight)

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [light]),
            closet: [light],
            plan: DayPlan(weather: .cold)
        )
        XCTAssertEqual(findings.first { $0.concern == .weather }?.verdict, .worthKnowing)
    }

    func testWithNoWeatherInThePlanTheWeatherCheckIsUnknownNotFine() {
        // Lumii has no live weather and is not going to pretend. A day with no
        // forecast attached must not come back as "warm enough".
        let light = ClosetItem(name: "White scoop", category: .top, warmth: 1)
        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [light]),
            closet: [light],
            plan: DayPlan()
        )
        XCTAssertEqual(findings.first { $0.concern == .weather }?.verdict, .unknown)
    }

    // MARK: - Shape of the answer

    func testEveryConcernIsAnsweredExactlyOnce() {
        let piece = ClosetItem(name: "White scoop", category: .top)
        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [piece]),
            closet: [piece],
            plan: DayPlan()
        )
        XCTAssertEqual(
            Set(findings.map(\.concern)), Set(PreMortemConcern.allCases),
            "a concern that silently disappears is indistinguishable from one that passed"
        )
        XCTAssertEqual(findings.count, PreMortemConcern.allCases.count)
    }

    func testWhatIsWorthKnowingComesFirstAndUnknownsLast() {
        // Miller's Law: somebody late for work reads the first line. The order
        // is the design.
        var rigid = ClosetItem(name: "Charcoal tailored trousers", category: .bottom)
        rigid.attributes.stretch = .confirmed(.none)
        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [rigid]),
            closet: [rigid],
            plan: DayPlan(sittingFor: .hours(6))
        )
        let ranks = findings.map { $0.verdict.readingOrder }
        XCTAssertEqual(ranks, ranks.sorted(), "the findings are not ordered by what matters")
    }

    func testTheHeadlineIsTheOneThingWorthSayingAndNothingWhenThereIsNothing() {
        var rigid = ClosetItem(name: "Charcoal tailored trousers", category: .bottom)
        rigid.attributes.stretch = .confirmed(.none)
        let risky = OutfitPreMortem.check(
            outfit: outfit(with: [rigid]),
            closet: [rigid],
            plan: DayPlan(sittingFor: .hours(6))
        )
        XCTAssertNotNil(OutfitPreMortem.headline(risky))

        var easy = ClosetItem(name: "Dark jeans", category: .bottom)
        easy.attributes.stretch = .confirmed(.moderate)
        let calm = OutfitPreMortem.check(
            outfit: outfit(with: [easy]),
            closet: [easy],
            plan: DayPlan(sittingFor: .hours(6))
        )
        XCTAssertNil(
            OutfitPreMortem.headline(calm),
            "lumii invented something to say. saying nothing is allowed."
        )
    }

    func testEverySentenceLumiiWritesIsLowercase() {
        var strapless = ClosetItem(name: "Black silk cami", category: .top)
        strapless.attributes.neckline = .confirmed(.strapless)
        strapless.attributes.opacity = .confirmed(.sheer)
        strapless.attributes.stretch = .confirmed(.none)
        let bra = ClosetItem(name: "Everyday bra", category: .foundation, roles: [.bra])

        let findings = OutfitPreMortem.check(
            outfit: outfit(with: [bra, strapless]),
            closet: [bra, strapless],
            plan: DayPlan(sittingFor: .hours(6), walking: .far, weather: .cold)
        )
        for finding in findings {
            // The garment names are the person's words and keep their capitals;
            // everything else is Lumii's own writing.
            var lumiiWords = finding.sentence + " " + finding.whatWouldSettleIt
            for name in ["Black silk cami", "Everyday bra"] {
                lumiiWords = lumiiWords.replacingOccurrences(of: name, with: "")
            }
            XCTAssertEqual(
                lumiiWords, lumiiWords.lowercased(),
                "\(finding.concern) writes \u{201C}\(finding.sentence)\u{201D}, which is not lowercase"
            )
            assertLowercase(finding.concern.displayName)
            assertLowercase(finding.verdict.displayName)
        }
    }

    func testTheCheckIsPureAndRepeatable() {
        // A pre-mortem that gives two answers to the same question is not a
        // check, and this one is going to be run on every recommendation.
        var piece = ClosetItem(name: "Dark jeans", category: .bottom)
        piece.attributes.stretch = .confirmed(.slight)
        let plan = DayPlan(sittingFor: .hours(5), walking: .far, weather: .cold)
        let first = OutfitPreMortem.check(outfit: outfit(with: [piece]), closet: [piece], plan: plan)
        let second = OutfitPreMortem.check(outfit: outfit(with: [piece]), closet: [piece], plan: plan)
        XCTAssertEqual(first, second)
    }

    // MARK: - Helpers

    private func assertLowercase(_ value: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(value, value.lowercased(), "\u{201C}\(value)\u{201D} is not lowercase", file: file, line: line)
    }

    private func proposed(_ stretch: StretchLevel) -> Attributed<StretchLevel> {
        var attributed = Attributed<StretchLevel>.unknown(stretch)
        attributed.propose(stretch, from: .imageInferred, confidence: .high)
        return attributed
    }

    private func outfit(with items: [ClosetItem]) -> Outfit {
        Outfit(layers: items.map { item in
            OutfitLayer(
                slot: item.category.defaultSlot,
                role: item.roles.first ?? .tee,
                itemID: item.id
            )
        })
    }
}
