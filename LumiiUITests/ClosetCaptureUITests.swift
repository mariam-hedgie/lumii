import XCTest

final class ClosetCaptureUITests: XCTestCase {
    @MainActor
    func testMenuOpensTheLocalClosetCaptureSheet() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open menu"].tap()

        XCTAssertTrue(app.navigationBars["Add to closet"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.textFields["Name"].exists)
        XCTAssertTrue(app.buttons["Add"].exists)
        XCTAssertTrue(app.buttons["Cancel"].exists)
    }

    @MainActor
    func testCaptureSheetShowsAUsefulValidationMessageForAnUnnamedItem() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open menu"].tap()
        app.buttons["Add"].tap()

        XCTAssertTrue(
            app.alerts["Can’t add this yet"].waitForExistence(timeout: 2)
        )
    }

    @MainActor
    func testAddingAPieceMakesTheSavedPieceCountVisible() {
        let app = XCUIApplication()
        app.launchArguments.append("-resetLumiiLocalClosetForTesting")
        app.launchEnvironment["LUMII_UI_TESTING"] = "1"
        app.launch()
        app.buttons["Open menu"].tap()
        app.textFields["Name"].tap()
        app.textFields["Name"].typeText("Blue fitted tee")
        app.buttons["Add"].tap()

        XCTAssertEqual(app.staticTexts["Personal piece count"].label, "1 personal piece")
    }

    @MainActor
    func testSavedPieceCountSurvivesARelaunch() {
        let app = XCUIApplication()
        app.launchArguments.append("-resetLumiiLocalClosetForTesting")
        app.launchEnvironment["LUMII_UI_TESTING"] = "1"
        app.launch()
        app.buttons["Open menu"].tap()
        app.textFields["Name"].tap()
        app.textFields["Name"].typeText("Cream ballet flats")
        app.buttons["Add"].tap()
        XCTAssertEqual(app.staticTexts["Personal piece count"].label, "1 personal piece")

        app.terminate()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()

        XCTAssertTrue(app.staticTexts["Personal piece count"].waitForExistence(timeout: 2))
        XCTAssertEqual(app.staticTexts["Personal piece count"].label, "1 personal piece")
    }

    @MainActor
    func testAnOrdinaryRequestRevealsOneCompleteStartingLook() {
        let app = XCUIApplication()
        app.launch()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Dinner after class, cute but I need to walk")
        app.buttons["Done"].tap()
        app.buttons["Find an outfit"].tap()

        XCTAssertTrue(app.staticTexts["Your first idea"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["Keep this"].exists)
        XCTAssertTrue(app.buttons["Change a piece"].exists)
    }

    @MainActor
    func testAnEmptyRequestGetsAUsefulPromptInsteadOfARecommendation() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Find an outfit"].tap()

        XCTAssertTrue(app.staticTexts["Give me one tiny clue."].waitForExistence(timeout: 2))
    }

    @MainActor
    func testKeepingARecommendationConfirmsItWasSavedToToday() {
        let app = XCUIApplication()
        app.launch()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Coffee date after class")
        app.buttons["Done"].tap()
        app.buttons["Find an outfit"].tap()
        XCTAssertTrue(app.buttons["Keep this"].waitForExistence(timeout: 2))

        app.buttons["Keep this"].tap()

        XCTAssertTrue(app.staticTexts["Saved to Today"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testChangingAPiecePreviewsAnAlternativeAndUndoRestoresTheLook() {
        let app = XCUIApplication()
        app.launch()
        app.textFields["Outfit request"].tap()
        app.textFields["Outfit request"].typeText("Dinner after class")
        app.buttons["Done"].tap()
        app.buttons["Find an outfit"].tap()
        XCTAssertTrue(app.buttons["Change a piece"].waitForExistence(timeout: 2))

        app.buttons["Change a piece"].tap()
        XCTAssertTrue(app.staticTexts["Preview: Soft pink fitted tee"].waitForExistence(timeout: 2))
        app.buttons["Undo preview"].tap()

        XCTAssertTrue(app.staticTexts["White scoop"].waitForExistence(timeout: 2))
    }
}
