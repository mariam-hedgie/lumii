import XCTest
@testable import Lumii

/// Making the personal style system something a person can actually change.
///
/// The types have existed since Wave 1 and the engine has always read them —
/// `RecommendationContext.profile` is wired all the way from `LumiiAppModel`
/// through `TodayView` — but nobody could edit any of it and nothing was ever
/// written to disk. A style system that resets on every launch is a data model,
/// not a feature.
///
/// Two rules run through everything here:
///
/// - **The person's wording is theirs.** A direction they described as "old
///   money but not boring" keeps those words exactly, forever, however Lumii
///   later summarises it.
/// - **An override for today expires by itself.** "Nothing tight today" must
///   never quietly become "never suggest anything fitted". The only route from
///   one to the other runs through an explicit confirmation, and the type
///   system already enforces that — these tests check nothing here routes
///   around it.
@MainActor
final class StyleSystemEditingTests: XCTestCase {

    // MARK: - Editing keeps the person's words

    func testADirectionKeepsTheWordsThePersonWroteExactly() {
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Old money", describedAs: "Old money but NOT boring — no beige.")

        let direction = editor.system.directions.first { $0.id == id }
        XCTAssertEqual(direction?.name, "Old money")
        XCTAssertEqual(
            direction?.description.originalText, "Old money but NOT boring — no beige.",
            "lumii tidied up somebody's own sentence"
        )
    }

    func testRewordingADirectionReplacesTheWordingWithTheNewOnesVerbatim() {
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Old money", describedAs: "no beige")
        editor.describe(directionID: id, as: "No beige, and NOTHING shiny.")

        XCTAssertEqual(
            editor.system.directions.first { $0.id == id }?.description.originalText,
            "No beige, and NOTHING shiny."
        )
    }

    func testAnEmptyNameIsRefusedRatherThanCreatingAnUnnamedDirection() {
        let editor = StyleSystemEditor()
        XCTAssertNil(editor.addDirection(named: "   ", describedAs: "something"))
        XCTAssertTrue(editor.system.directions.isEmpty)
    }

    func testChangingAPriorityDoesNotTouchTheWording() {
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "Low rise, going OUT.")
        editor.setPriority(.occasional, forDirectionID: id)

        let direction = editor.system.directions.first { $0.id == id }
        XCTAssertEqual(direction?.priority, .occasional)
        XCTAssertEqual(direction?.description.originalText, "Low rise, going OUT.")
    }

    func testPausingADirectionKeepsItRatherThanDeletingIt() {
        // "Not right now" and "this was never me" are different statements,
        // and a style system that only offers delete makes people lose things.
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "low rise")
        editor.setPaused(true, forDirectionID: id)

        XCTAssertEqual(editor.system.directions.count, 1)
        XCTAssertEqual(editor.system.directions.first?.isPaused, true)
        XCTAssertTrue(editor.system.activeDirections(at: Date()).isEmpty)
    }

    func testAFitRuleKeepsItsWordingAndItsStance() {
        let editor = StyleSystemEditor()
        let id = editor.addFitRule(
            about: .waistPlacement,
            saying: "Nothing that sits ON my waist.",
            stance: .usuallyAvoid
        )
        let rule = editor.system.fitRules.first { $0.id == id }
        XCTAssertEqual(rule?.wording.originalText, "Nothing that sits ON my waist.")
        XCTAssertEqual(rule?.stance, .usuallyAvoid)
        XCTAssertEqual(rule?.subject, .waistPlacement)
    }

    func testRemovingSomethingRemovesOnlyThatThing() {
        let editor = StyleSystemEditor()
        let keep = editor.addDirection(named: "Old money", describedAs: "quiet")
        let drop = editor.addDirection(named: "Y2K", describedAs: "loud")
        editor.removeDirection(id: drop!)

        XCTAssertEqual(editor.system.directions.map(\.id), [keep!])
    }

    // MARK: - An inference can never masquerade as the person

    func testNothingTheEditorWritesIsMarkedAsAnInference() {
        // Everything here is the person typing. The inverse rule — that an
        // inference can never be recorded as confirmed — is held by
        // `DerivedProvenance` having no `userConfirmed` case; this is the other
        // direction, and it is a wording question rather than a type one.
        let editor = StyleSystemEditor()
        _ = editor.addDirection(named: "Old money", describedAs: "quiet luxury")
        for direction in editor.system.directions {
            XCTAssertFalse(
                direction.description.originalText.isEmpty,
                "a direction with no wording means lumii is the only author of it"
            )
        }
    }

    // MARK: - Session overrides expire on their own

    func testAnOverrideForTodayStopsApplyingByItself() {
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "low rise")!
        let now = Date()

        editor.suspendForToday(directionID: id, saying: "not in the mood", at: now)
        XCTAssertTrue(editor.session.isSuspended(.styleDirection(id), at: now))

        let tomorrow = now.addingTimeInterval(60 * 60 * 36)
        XCTAssertFalse(
            editor.session.isSuspended(.styleDirection(id), at: tomorrow),
            "an override that outlives the day it was made is a preference in disguise"
        )
    }

    func testASuspendedDirectionIsActuallyLeftOutOfTodaySRecommendation() {
        // The override has to reach the engine, not just the screen. This is
        // the assertion that would have caught it being edited into a model
        // nothing reads.
        let editor = StyleSystemEditor()
        let quiet = editor.addDirection(named: "Old money", describedAs: "quiet")!
        let loud = editor.addDirection(named: "Y2K", describedAs: "loud")!
        let now = Date()

        XCTAssertEqual(Set(editor.system.activeDirections(at: now).map(\.id)), [quiet, loud])

        editor.suspendForToday(directionID: loud, saying: "not today", at: now)
        XCTAssertEqual(
            editor.system.activeDirections(at: now, session: editor.session).map(\.id), [quiet],
            "the override did not reach the reasoning"
        )
    }

    func testLiftingAnOverrideEarlyPutsTheDirectionBack() {
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "loud")!
        let now = Date()
        editor.suspendForToday(directionID: id, saying: "not today", at: now)
        editor.liftOverride(for: .styleDirection(id))

        XCTAssertFalse(editor.session.isSuspended(.styleDirection(id), at: now))
    }

    func testAnOverrideKeepsTheReasonThePersonGave() {
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "loud")!
        let now = Date()
        editor.suspendForToday(directionID: id, saying: "Bloated and CRANKY.", at: now)

        XCTAssertEqual(
            editor.session.activeOverride(for: .styleDirection(id), at: now)?.statement.originalText,
            "Bloated and CRANKY."
        )
    }

    func testAnOverrideNeverBecomesAPreferenceOnItsOwn() {
        // The structural guarantee, checked from the outside: after an
        // override, nothing has landed in `promotedPreferences`. The only way
        // in is `promotion(to:confirmedBy:)`, which needs a `UserConfirmation`.
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "loud")!
        editor.suspendForToday(directionID: id, saying: "not today", at: Date())

        XCTAssertTrue(
            editor.system.promotedPreferences.isEmpty,
            "an override for one day has become a lasting preference without anybody confirming it"
        )
    }

    func testExpiredOverridesArePrunedRatherThanAccumulating() {
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "loud")!
        let now = Date()
        editor.suspendForToday(directionID: id, saying: "not today", at: now)

        editor.pruneExpiredOverrides(at: now.addingTimeInterval(60 * 60 * 36))
        XCTAssertTrue(editor.session.overrides.isEmpty)
    }

    // MARK: - It survives a relaunch

    func testTheStyleSystemIsWrittenAndReadBack() throws {
        let url = temporaryFile()
        let store = LocalStyleSystemRepository(fileURL: url)

        var system = PersonalStyleSystem()
        system.directions = [
            StyleDirection(name: "Old money", description: "Old money but NOT boring.", priority: .primary)
        ]
        try store.save(system)

        let read = try store.load()
        XCTAssertEqual(read.directions.first?.name, "Old money")
        XCTAssertEqual(read.directions.first?.description.originalText, "Old money but NOT boring.")
    }

    func testAStoreWithNothingInItReadsAsAnEmptySystemRatherThanFailing() throws {
        // A first launch is not an error, and neither is a file somebody has
        // never written. The distinction that matters is between "empty" and
        // "unreadable", and only the second is a problem to report.
        let store = LocalStyleSystemRepository(fileURL: temporaryFile())
        XCTAssertEqual(try store.load(), PersonalStyleSystem())
    }

    func testACorruptFileIsReportedRatherThanSilentlyDiscardingSomebodySWork() throws {
        let url = temporaryFile()
        try Data("not json".utf8).write(to: url)
        let store = LocalStyleSystemRepository(fileURL: url)
        XCTAssertThrowsError(try store.load())
    }

    func testEditingThroughTheAppModelPersistsAndReachesTheEngine() throws {
        let url = temporaryFile()
        let model = LumiiAppModel.preview(styleSystemStore: LocalStyleSystemRepository(fileURL: url))

        let id = model.styleEditor.addDirection(named: "Old money", describedAs: "quiet")
        XCTAssertNotNil(id)

        // Same file, fresh reader: this is what a relaunch sees.
        let reread = try LocalStyleSystemRepository(fileURL: url).load()
        XCTAssertEqual(reread.directions.first?.name, "Old money")
        XCTAssertEqual(model.styleSystem.directions.first?.name, "Old money")
    }

    // MARK: - Today's overrides reach the dressing session

    func testTheOverrideRidesIntoTheEngineOnTheRequest() async {
        // The wiring this covers is one line in `TodaySession.recommend`, and
        // it is the line that decides whether "not today" is a real feature or
        // a switch in a screen nothing reads. `SessionContext` lives on the
        // `StyleRequest`, and the request is built inside the session from the
        // understanding, so the session context has to be put back on it after
        // it is built or it is silently the default empty one.
        let editor = StyleSystemEditor()
        let id = editor.addDirection(named: "Y2K", describedAs: "loud")!
        editor.suspendForToday(directionID: id, saying: "not today")

        let session = TodaySession()
        await session.submit("Dinner after class", using: TodaySession.Dependencies(
            intelligence: DeterministicStyleIntelligence(),
            engine: StyleRecommendationEngine(),
            closet: LumiiSampleCloset.items,
            profile: editor.system,
            session: editor.session
        ))

        XCTAssertNotNil(session.lastRequest, "the session never asked the engine anything")
        XCTAssertTrue(
            session.lastRequest?.sessionContext.isSuspended(.styleDirection(id), at: Date()) ?? false,
            "the override did not reach the request the engine was given"
        )
    }

    // MARK: - Copy

    func testEveryWordTheEditorPutsOnScreenIsLowercase() {
        for stance in [FitRuleStance.love, .usuallyAvoid, .onlyWithSolution("a cami"), .openToExperiment] {
            XCTAssertEqual(stance.displayName, stance.displayName.lowercased())
        }
        for subject in FitSubject.allCases {
            XCTAssertEqual(subject.displayName, subject.displayName.lowercased())
        }
        for priority in StyleDirectionPriority.allCases {
            XCTAssertEqual(priority.displayName, priority.displayName.lowercased())
        }
    }

    // MARK: - Helpers

    private func temporaryFile() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumii-style-\(UUID().uuidString).json")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
}
