import XCTest

/// The first magic moment, driven the way a VoiceOver user reaches it.
///
/// Wave 5, milestone 4. Every other UI test in this suite reaches its controls
/// through accessibility *identifiers* — deliberate test handles that a person
/// never hears. That proves the flow works; it proves nothing about whether the
/// flow is usable by someone who cannot see it.
///
/// This test uses **only the words VoiceOver reads aloud**. If a control has no
/// label, has an empty one, or is only reachable through its identifier, the
/// query below finds nothing and the test fails. That is the point: it is the
/// runtime half of `LumiiTests/AccessibilityLabelTests`, which can only read
/// string literals in the source.
///
/// The journey is the one in the acceptance plan: submit a request, hear the
/// look, open a piece, swap it, keep it, and record a reflection.
final class VoiceOverJourneyTests: XCTestCase {

    private func launchFreshApp() -> XCUIApplication {
        let app = XCUIApplication()
        // In-memory store: it does not read, write, or delete a person's files.
        app.launchArguments = ["-lumiiUseInMemoryStore"]
        app.launch()
        return app
    }

    /// Fails with the element's own name rather than a bare "no such element",
    /// so a broken step says which label could not be heard.
    @discardableResult
    private func tap(
        _ element: XCUIElement,
        _ heard: String,
        timeout: TimeInterval = 6,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        XCTAssertTrue(
            element.waitForExistence(timeout: timeout),
            "VoiceOver has nothing to announce for \u{201C}\(heard)\u{201D}",
            file: file, line: line
        )
        // Existence is not reachability: an element is in the tree while a
        // sheet is still animating in, and a tap synthesized then is swallowed.
        let hittable = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"), object: element
        )
        XCTAssertEqual(
            XCTWaiter().wait(for: [hittable], timeout: timeout), .completed,
            "\u{201C}\(heard)\u{201D} is announced but cannot be activated",
            file: file, line: line
        )
        element.tap()
        return element
    }

    @MainActor
    func testTheWholeFirstMomentIsReachableByTheWordsVoiceOverReadsAloud() {
        let app = launchFreshApp()

        // 1. Submit a request, in the person's own words.
        let composer = app.textFields["outfit request"]
        XCTAssertTrue(composer.waitForExistence(timeout: 6), "the composer has no spoken label")
        composer.tap()
        composer.typeText("dinner after class")
        tap(app.buttons["find an outfit"], "find an outfit")

        // 2. Hear the look. Both dock actions must be announced by their words.
        let keep = app.buttons["keep this"]
        XCTAssertTrue(keep.waitForExistence(timeout: 8), "the look never arrived, or \u{201C}keep this\u{201D} is unlabelled")
        XCTAssertTrue(app.buttons["change a piece"].exists, "\u{201C}change a piece\u{201D} is unlabelled")

        // 3. Open a piece. Tapping a worn garment is the designed first tap —
        // "change a piece" is the hurried shortcut and goes straight to a
        // preview, so it is not the route that exercises the inspector.
        // Each garment announces itself as its name and the job it is doing.
        let base = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'the base'")).firstMatch
        XCTAssertTrue(base.waitForExistence(timeout: 6), "no worn garment announces the job it is doing")
        let baseHeard = base.label
        base.tap()

        // 4. Swap it. The quick strip is low and non-blocking, so the look is
        // still on screen behind it.
        tap(app.buttons["swap"], "swap")

        // A swap option announces itself as the garment plus why it is offered,
        // never as a bare "button".
        let option = app.buttons
            .matching(NSPredicate(format: "label CONTAINS 'a different read on the same job'"))
            .firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 6), "no swap option announces what it is or why")
        let optionHeard = option.label
        XCTAssertNotEqual(optionHeard, baseHeard, "the swap tray is offering the piece already being worn")
        option.tap()

        // 5. Keep the change. The tray stays open afterwards so another
        // adjustment is one tap away, and the piece just replaced is offered
        // back by name — so leaving the tray is its own announced step.
        tap(app.buttons["keep the change"], "keep the change")
        tap(app.buttons["back to the look"], "back to the look")
        tap(app.buttons["keep this"], "keep this")

        // 6. Record a reflection, through the menu, by its spoken words.
        tap(app.buttons["open menu"], "open menu")
        tap(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'memory'")).firstMatch,
            "memory"
        )
        tap(
            app.buttons["record what happened with this saved look"],
            "record what happened with this saved look"
        )

        // The one question that is never optional, and the answer that is not
        // a default: both choices must be announced.
        XCTAssertTrue(app.buttons["i wore it"].waitForExistence(timeout: 6), "\u{201C}i wore it\u{201D} is unlabelled")
        XCTAssertTrue(app.buttons["i did not"].exists, "\u{201C}i did not\u{201D} is unlabelled")
        tap(app.buttons["i wore it"], "i wore it")

        // The optional detail is reachable and says it is optional.
        tap(
            app.buttons["add more detail about how it went"],
            "add more detail about how it went"
        )
        tap(app.buttons["save"], "save")

        // 7. The reflection is on the record, in words rather than a symbol.
        let recorded = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS 'you recorded this as worn'")
        ).firstMatch
        XCTAssertTrue(
            recorded.waitForExistence(timeout: 6),
            "memory does not say out loud what was recorded"
        )
    }

    /// Nothing on the resting screen announces itself as an unlabelled control.
    ///
    /// A button whose label is empty is read as a bare "button", and a button
    /// whose label is its identifier reads the test harness aloud.
    @MainActor
    func testNoControlOnTheFirstScreenIsAnnouncedAsABareButton() {
        let app = launchFreshApp()
        XCTAssertTrue(app.textFields["outfit request"].waitForExistence(timeout: 6))

        for control in app.buttons.allElementsBoundByIndex where control.exists {
            XCTAssertFalse(
                control.label.trimmingCharacters(in: .whitespaces).isEmpty,
                "a control on the first screen is announced as a bare \u{201C}button\u{201D}"
            )
        }
    }
}
