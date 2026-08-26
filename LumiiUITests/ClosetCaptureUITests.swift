import XCTest

final class ClosetCaptureUITests: XCTestCase {
    private func launchFreshApp() -> XCUIApplication {
        let app = XCUIApplication()
        // A test run must never inherit the simulator's saved closet, looks, or
        // feedback. This is a test-only launch contract, not a user reset.
        app.launchArguments = ["-resetLumiiLocalClosetForTesting"]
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
        XCTAssertTrue(app.navigationBars["Closet"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testRequestCreatesTheNewDressingSession() {
        let app = launchFreshApp()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Dinner after class")
        XCTAssertFalse(app.buttons["Done"].exists)
        app.buttons["Find an outfit"].tap()

        XCTAssertTrue(app.staticTexts["Your first idea"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Keep this"].exists)
    }

    @MainActor
    func testSettingsCanStartTheSampleClosetAndReturnHome() {
        let app = launchFreshApp()
        app.buttons["Open menu"].tap()
        app.buttons["Open settings"].tap()

        app.buttons["Use the sample closet"].tap()

        app.buttons["close"].tap()
        XCTAssertTrue(app.textFields["Outfit request"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testSavedLookMemoryIsReachable() {
        let app = launchFreshApp()
        app.buttons["Open menu"].tap()
        app.buttons["Open memory"].tap()

        XCTAssertTrue(app.navigationBars["Memory"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testDressingActionsHaveEqualWidths() {
        let app = launchFreshApp()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Dinner after class")
        XCTAssertFalse(app.buttons["Done"].exists)
        app.buttons["Find an outfit"].tap()

        let change = app.buttons["Change a piece"]
        let keep = app.buttons["Keep this"]
        XCTAssertTrue(change.waitForExistence(timeout: 4))
        XCTAssertEqual(change.frame.width, keep.frame.width, accuracy: 1)
    }
}
