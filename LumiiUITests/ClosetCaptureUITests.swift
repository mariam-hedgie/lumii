import XCTest

final class ClosetCaptureUITests: XCTestCase {
    @MainActor
    func testWaveThreeShellUsesTheNewTodayScreenAndRoutesToCloset() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.textFields["Outfit request"].waitForExistence(timeout: 2))
        app.buttons["Open menu"].tap()
        XCTAssertTrue(app.buttons["Open closet"].waitForExistence(timeout: 2))
        app.buttons["Open closet"].tap()
        XCTAssertTrue(app.navigationBars["closet"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testRequestCreatesTheNewDressingSession() {
        let app = XCUIApplication()
        app.launch()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Dinner after class")
        XCTAssertFalse(app.buttons["Done"].exists)
        app.buttons["Find an outfit"].tap()

        XCTAssertTrue(app.staticTexts["Your first idea"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Keep this"].exists)
    }

    @MainActor
    func testSettingsConfirmsTheSampleClosetAndCanBeClosed() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open menu"].tap()
        app.buttons["Open settings"].tap()

        app.buttons["Use the sample closet"].tap()
        XCTAssertTrue(app.staticTexts["Sample closet ready"].waitForExistence(timeout: 2))

        app.buttons["close"].tap()
        XCTAssertTrue(app.textFields["Outfit request"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testDressingActionsHaveEqualWidths() {
        let app = XCUIApplication()
        app.launch()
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
