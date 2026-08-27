import XCTest

extension XCUIElement {
    /// Waits until the element can actually receive a tap.
    ///
    /// `waitForExistence` is not enough on a sheet: an element is in the
    /// accessibility tree while the presentation animation is still running, and
    /// a tap synthesized then is swallowed. Every "the first tap did nothing"
    /// flake in this suite has been this.
    func waitForHittable(timeout: TimeInterval) -> Bool {
        let hittable = NSPredicate(format: "isHittable == true")
        let expectation = XCTNSPredicateExpectation(predicate: hittable, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

final class ClosetCaptureUITests: XCTestCase {
    private func launchFreshApp() -> XCUIApplication {
        let app = XCUIApplication()
        // A test run must never inherit the simulator's saved closet, looks, or
        // feedback. This selects an in-memory store; it does not reset, delete,
        // or otherwise touch a person's local files.
        app.launchArguments = ["-lumiiUseInMemoryStore"]
        app.launch()
        return app
    }

    @MainActor
    func testWaveThreeShellUsesTheNewTodayScreenAndRoutesToCloset() {
        let app = launchFreshApp()

        XCTAssertTrue(app.textFields["Outfit request"].waitForExistence(timeout: 2))
        app.buttons["Open menu"].tap()
        XCTAssertTrue(app.buttons["Open closet"].waitForExistence(timeout: 2))
        app.buttons["Open closet"].tap()
        XCTAssertTrue(app.navigationBars["closet"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testRequestCreatesTheNewDressingSession() {
        let app = launchFreshApp()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Dinner after class")
        XCTAssertFalse(app.buttons["Done"].exists)
        app.buttons["Find an outfit"].tap()

        XCTAssertTrue(app.staticTexts["your first idea"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["keep this"].exists)
    }

    @MainActor
    func testSettingsConfirmsTheSampleClosetAndCanBeClosed() {
        let app = launchFreshApp()
        app.buttons["Open menu"].tap()
        app.buttons["Open settings"].tap()

        // Wait for the sheet's presentation animation to finish. A tap
        // synthesized mid-animation is swallowed, which is what made this
        // assertion look flaky — the assertion was right and the timing was
        // wrong, so the wait is the fix, not deleting the check.
        //
        // Then scroll to it. Wave 6 added a "your style" section above the
        // data and sample ones, which pushed this control below the fold — and
        // a SwiftUI `Form` is a collection view that does not build rows it has
        // not shown, so the element genuinely does not exist until it is
        // scrolled to. Ordinary scrolling, not a defect, but the test has to do
        // it; the same is true of the menu in `AppearanceReviewTests`.
        //
        // The assertion itself is untouched. Reaching a control that moved is
        // not the same as lowering the bar for it.
        let startSample = app.buttons["use the sample closet"]
        for _ in 0..<4 where !startSample.exists {
            app.swipeUp()
        }
        XCTAssertTrue(startSample.waitForExistence(timeout: 5))
        XCTAssertTrue(startSample.waitForHittable(timeout: 5))
        startSample.tap()

        // The confirmation is the whole point of the control: without it the
        // person taps and nothing visibly happens.
        XCTAssertTrue(app.staticTexts["Sample closet ready"].waitForExistence(timeout: 5))

        app.buttons["close"].tap()
        XCTAssertTrue(app.textFields["Outfit request"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testSavedLookMemoryIsReachable() {
        let app = launchFreshApp()
        app.buttons["Open menu"].tap()
        app.buttons["Open memory"].tap()

        XCTAssertTrue(app.navigationBars["memory"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testDressingActionsHaveEqualWidths() {
        let app = launchFreshApp()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Dinner after class")
        XCTAssertFalse(app.buttons["Done"].exists)
        app.buttons["Find an outfit"].tap()

        let change = app.buttons["change a piece"]
        let keep = app.buttons["keep this"]
        XCTAssertTrue(change.waitForExistence(timeout: 4))
        XCTAssertEqual(change.frame.width, keep.frame.width, accuracy: 1)
    }
}
