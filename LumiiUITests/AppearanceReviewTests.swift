import XCTest

/// Walks Lumii's screens and attaches a screenshot of each.
///
/// Wave 5 exists because dark mode, AX5 Dynamic Type, and Reduce Motion had
/// been authored and contrast-audited but never *looked at*. A contrast ratio
/// computed in a test is a different claim from a screen a person can read, and
/// only one of the two can be checked by a machine.
///
/// So this is a review harness as much as a test. It asserts the thing a
/// machine can settle — that every screen actually renders and announces its
/// own name — and attaches the evidence a person has to judge. Run it under
/// each condition:
///
///     xcrun simctl ui booted appearance dark
///     xcrun simctl ui booted content_size accessibility-extra-extra-extra-large
///
/// The attachments land in the .xcresult bundle.
final class AppearanceReviewTests: XCTestCase {

    private func launchFreshApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-lumiiUseInMemoryStore"]
        app.launch()
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Opens one destination from the menu, captures it, and closes it again.
    private func visit(
        _ app: XCUIApplication,
        _ destination: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let menu = app.buttons["open menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 6), "no way back to the menu", file: file, line: line)
        menu.tap()

        // At AX5 the menu rows are tall enough that the last two fall below the
        // fold, and a SwiftUI List does not build rows it has not shown — so
        // the element genuinely does not exist until it is scrolled to. That is
        // ordinary scrolling, not a defect, but the harness has to do it.
        var row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", destination)).firstMatch
        for _ in 0..<4 where !row.exists {
            app.swipeUp()
            row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", destination)).firstMatch
        }
        XCTAssertTrue(row.waitForExistence(timeout: 6), "the menu does not offer \(destination)", file: file, line: line)
        row.tap()

        // Every screen names itself in its nav bar. If this is missing the
        // screenshot below is of something else and the review is of the wrong
        // thing — Search had no navigationTitle at all until this caught it.
        //
        // One cheap query with one short timeout, deliberately. The first
        // version fell back to a `staticTexts` lookup, and on Search — a screen
        // with a great many text elements — the repeated hierarchy dumps took
        // long enough to time the runner out, so a missing title crashed the
        // suite instead of failing it.
        XCTAssertTrue(
            app.navigationBars[destination].waitForExistence(timeout: 5),
            "the \(destination) screen does not name itself in its nav bar",
            file: file, line: line
        )

        capture(app, destination)
        app.buttons["close"].firstMatch.tap()
    }

    /// The closet in its second mode, which is a different screen rather than
    /// the same one restyled — and the one where the placeholder does most of
    /// the work, because the sample closet has no photographs at all.
    ///
    /// The choice is remembered between launches (it is a preference, not view
    /// state), and `-lumiiUseInMemoryStore` swaps the closet store rather than
    /// the defaults, so this cannot assume which way round it starts.
    @MainActor
    private func captureTheClosetAsPictures(_ app: XCUIApplication) {
        let menu = app.buttons["open menu"]
        guard menu.waitForExistence(timeout: 6) else {
            return XCTFail("no way back to the menu")
        }
        menu.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "closet")).firstMatch
        guard row.waitForExistence(timeout: 6) else {
            return XCTFail("the menu does not offer closet")
        }
        row.tap()
        XCTAssertTrue(app.navigationBars["closet"].waitForExistence(timeout: 6))

        let toPictures = app.buttons.matching(NSPredicate(format: "label CONTAINS 'as pictures'")).firstMatch
        if toPictures.waitForExistence(timeout: 4) { toPictures.tap() }
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label CONTAINS 'as a list'")).firstMatch
                .waitForExistence(timeout: 6),
            "the closet is not showing pictures"
        )

        capture(app, "closet — as pictures")
        app.swipeUp()
        app.swipeUp()
        capture(app, "closet — as pictures, scrolled")

        // Leave it as it was found, so the next screen in the walk — and the
        // next run of this harness — sees the ordinary closet.
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'as a list'")).firstMatch.tap()
        app.buttons["close"].firstMatch.tap()
    }

    /// Set `LUMII_REVIEW=1` in the environment to run this.
    ///
    /// It is a review tool, not a gate. It launches the app, visits all nine
    /// screens, and captures each one, which takes about fifty seconds and
    /// drives far more of the app than any other test here. Run back to back
    /// with the rest of the suite it destabilised the test runner — the runner
    /// timed out mid-navigation and restarted, reporting a suite failure with
    /// no failed assertion in it, twice.
    ///
    /// So it is opt-in rather than deleted. The screenshots are the deliverable
    /// of an observation pass, and those happen deliberately, under a chosen
    /// appearance and content size — not on every gate run, where the
    /// simulator's current settings are whatever the last run left behind.
    @MainActor
    func testEveryScreenRendersAndIsCapturedForReview() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["LUMII_REVIEW"] == "1",
            "screenshot review harness: set LUMII_REVIEW=1 to run it"
        )
        let app = launchFreshApp()

        XCTAssertTrue(app.textFields["outfit request"].waitForExistence(timeout: 8))
        capture(app, "today — resting")

        for destination in ["closet", "search", "lookbooks", "memory", "settings"] {
            visit(app, destination)
        }

        captureTheClosetAsPictures(app)

        // The dressing session, which is where the accent, the canvas, and the
        // dock all appear at once — the densest screen in the app.
        let composer = app.textFields["outfit request"]
        XCTAssertTrue(composer.waitForExistence(timeout: 6))
        composer.tap()
        composer.typeText("dinner after class")
        app.buttons["find an outfit"].tap()
        XCTAssertTrue(app.buttons["keep this"].waitForExistence(timeout: 8), "the look never arrived")
        capture(app, "today — dressing session")

        // The quick strip: low, non-blocking, over the look.
        app.buttons.matching(NSPredicate(format: "label ENDSWITH 'the base'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["swap"].waitForExistence(timeout: 6))
        capture(app, "today — quick strip")

        // The swap tray: a few ranked replacements, never the whole closet.
        app.buttons["swap"].tap()
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label CONTAINS 'a different read on the same job'"))
                .firstMatch.waitForExistence(timeout: 6)
        )
        capture(app, "today — swap tray")
    }
}
