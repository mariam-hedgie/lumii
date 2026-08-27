import XCTest
@testable import Lumii

/// Day-long weather reasoning, behind a seam, with no forecast in sight.
///
/// Live weather is **parked**: WeatherKit needs a paid Apple Developer
/// entitlement, and a paid dependency is Mariam's decision rather than
/// something that quietly becomes infrastructure. So what ships is the
/// reasoning and a deterministic fixture — which is the right order anyway,
/// because the reasoning has to be correct before it is ever pointed at a real
/// forecast, and a fixture is the only way to know that it is.
///
/// The failure it exists to prevent is dressing for 8am. A day that is mild at
/// lunch and cold at six is a day somebody walks home from in the wrong coat.
final class WeatherReasoningTests: XCTestCase {

    // MARK: - A day that changes

    func testADayThatTurnsColdProducesATransitionAndSomethingToBring() {
        let reading = DayWeatherReasoner.read(FixtureWeatherProvider.mildTurningCold)
        XCTAssertEqual(reading.coldest, .cold)
        XCTAssertEqual(reading.transition, "it turns cold around 6pm.")
        XCTAssertEqual(reading.whatToBring, "take a layer for later; it is cold by 6pm.")
    }

    func testAFlatDaySaysNothingAtAll() {
        // A line on every day is a line nobody reads. Silence is the correct
        // output for a day where nothing happens.
        let reading = DayWeatherReasoner.read(FixtureWeatherProvider.steadyMild)
        XCTAssertEqual(reading.coldest, .mild)
        XCTAssertNil(reading.transition)
        XCTAssertNil(reading.whatToBring)
    }

    func testOneStepOfChangeIsWeatherAndTwoIsADifferentDay() {
        // mild -> cool is one step and stays quiet; mild -> cold is two and
        // does not. Without a threshold every day looks eventful.
        let oneStep = WeatherDay(moments: [
            WeatherMoment(minuteOfDay: 8 * 60, temperature: .mild),
            WeatherMoment(minuteOfDay: 18 * 60, temperature: .cool)
        ])
        XCTAssertNil(DayWeatherReasoner.read(oneStep).transition)

        let twoSteps = WeatherDay(moments: [
            WeatherMoment(minuteOfDay: 8 * 60, temperature: .mild),
            WeatherMoment(minuteOfDay: 18 * 60, temperature: .cold)
        ])
        XCTAssertNotNil(DayWeatherReasoner.read(twoSteps).transition)
    }

    func testTheColdestPartOfTheDayIsWhatTheOutfitIsJudgedAgainst() {
        // Not the average and not the start. The outfit has to survive the
        // worst of it, because that is the bit somebody is standing in.
        let reading = DayWeatherReasoner.read(FixtureWeatherProvider.mildTurningCold)
        XCTAssertEqual(reading.coldest, .cold, "the day averages out mild, which is the wrong thing to dress for")
    }

    func testRainIsWhatToBringEvenWhenTheTemperatureBarelyMoves() {
        let reading = DayWeatherReasoner.read(FixtureWeatherProvider.rainLater)
        XCTAssertEqual(reading.whatToBring, "take something for the rain; it starts around 5pm.")
    }

    // MARK: - The provider is allowed to know nothing

    func testAProviderThatKnowsNothingProducesAnHonestUnknown() {
        let reading = DayWeatherReasoner.read(FixtureWeatherProvider.knowsNothing)
        XCTAssertTrue(reading.isUnknown)
        XCTAssertNil(reading.coldest)
        XCTAssertNil(reading.transition)
        XCTAssertNil(reading.whatToBring)
    }

    func testDressingStillWorksWithNoWeatherAtAllAndSaysSo() {
        // The deterministic-fallback rule. Weather is an enhancement of getting
        // dressed, never a precondition for it — and an absent forecast must
        // read as "lumii does not know", never as "warm enough".
        let piece = ClosetItem(name: "White scoop", category: .top, warmth: 1)
        let plan = DayPlan().withWeather(from: FixtureWeatherProvider.knowsNothing)
        XCTAssertNil(plan.weather)

        let findings = OutfitPreMortem.check(
            outfit: Outfit(layers: [OutfitLayer(slot: .mainGarment, role: .tee, itemID: piece.id)]),
            closet: [piece],
            plan: plan
        )
        let weather = findings.first { $0.concern == .weather }
        XCTAssertEqual(weather?.verdict, .unknown)
        XCTAssertFalse(weather?.whatWouldSettleIt.isEmpty ?? true)
    }

    func testAKnownDayReachesThePreMortemAsItsColdestPart() {
        let light = ClosetItem(name: "White scoop", category: .top, warmth: 1)
        let plan = DayPlan().withWeather(from: FixtureWeatherProvider.mildTurningCold)
        XCTAssertEqual(plan.weather, .cold)

        let findings = OutfitPreMortem.check(
            outfit: Outfit(layers: [OutfitLayer(slot: .mainGarment, role: .tee, itemID: light.id)]),
            closet: [light],
            plan: plan
        )
        XCTAssertEqual(findings.first { $0.concern == .weather }?.verdict, .worthKnowing)
    }

    // MARK: - Shape

    func testEverySentenceIsLowercase() {
        for provider in [
            FixtureWeatherProvider.mildTurningCold,
            .steadyMild,
            .rainLater,
            .knowsNothing
        ] {
            let reading = DayWeatherReasoner.read(provider)
            for sentence in [reading.transition, reading.whatToBring].compactMap({ $0 }) {
                XCTAssertEqual(sentence, sentence.lowercased(), "\u{201C}\(sentence)\u{201D} is not lowercase")
            }
        }
    }

    func testMomentsReadBackInTimeOrderHoweverTheyWerePutIn() {
        let day = WeatherDay(moments: [
            WeatherMoment(minuteOfDay: 18 * 60, temperature: .cold),
            WeatherMoment(minuteOfDay: 8 * 60, temperature: .mild)
        ])
        XCTAssertEqual(day.moments.map(\.minuteOfDay), [8 * 60, 18 * 60])
    }

    func testTheClockPhraseReadsTheWayAPersonSaysIt() {
        XCTAssertEqual(WeatherMoment(minuteOfDay: 0, temperature: .cold).clockPhrase, "12am")
        XCTAssertEqual(WeatherMoment(minuteOfDay: 8 * 60, temperature: .cold).clockPhrase, "8am")
        XCTAssertEqual(WeatherMoment(minuteOfDay: 12 * 60, temperature: .cold).clockPhrase, "12pm")
        XCTAssertEqual(WeatherMoment(minuteOfDay: 18 * 60, temperature: .cold).clockPhrase, "6pm")
    }

    func testTheReadingIsRepeatable() {
        let first = DayWeatherReasoner.read(FixtureWeatherProvider.mildTurningCold)
        let second = DayWeatherReasoner.read(FixtureWeatherProvider.mildTurningCold)
        XCTAssertEqual(first, second)
    }

    // MARK: - The boundary this must not cross

    func testNothingInTheWeatherLayerReachesForALocationOrANetwork() {
        // The check that matters most here is one a type can hold: the only
        // way weather enters Lumii is through `WeatherProviding`, and the only
        // implementation is a fixture somebody hands it. There is no
        // initialiser that takes coordinates, and nothing to configure.
        //
        // `LumiiPrivacyTests` greps the sources for the rest of it.
        let provider: any WeatherProviding = FixtureWeatherProvider.steadyMild
        XCTAssertTrue(provider.day().isKnown)
    }
}
