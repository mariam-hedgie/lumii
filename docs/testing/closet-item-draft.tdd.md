# Closet item draft TDD evidence

## Scope

This increment establishes the local, non-sensitive capture contract for an ordinary closet item. It validates the required human-readable name, trims only accidental surrounding whitespace in that name, preserves the user's original note without rewriting it, and round-trips the ordinary item through the on-device local repository. It does not capture photos, personal body data, cloud data, or derived AI tags.

## RED -> GREEN record

| Stage | Command | Result | Evidence |
| --- | --- | --- | --- |
| RED | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` | Expected failure | The new test target compiled and failed specifically because `ClosetItemDraft` and `ClosetItemDraftError` did not exist. |
| GREEN | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` | PASS | Exit status 0 after the smallest validated local draft implementation. |
| Coverage | `xcodebuild test -quiet -enableCodeCoverage YES -resultBundlePath /private/tmp/lumii-closet-coverage.xcresult -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` then `xcrun xccov view --report /private/tmp/lumii-closet-coverage.xcresult` | Model PASS; UI follow-up added | `LumiiModels.swift` has 97.75% line coverage (87/89). The early snapshot predates the UI target, so app-wide line coverage remains a future threshold gate rather than a completed claim. |
| UI GREEN | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` | PASS | The complete unit + UI suite exits 0 after two UI tests exercise the sheet and invalid-name recovery. |
| Persistence RED | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LumiiTests/ClosetItemDraftTests` | Expected compile-time failure | The new persistence tests referenced `LocalClosetRepository`, which did not yet exist. |
| Persistence GREEN | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LumiiTests/ClosetItemDraftTests` | PASS | The repository creates its app/test directory, atomically writes ordinary item metadata with complete file protection, and decodes it without changing the note. |
| Relaunch UI GREEN | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LumiiUITests/ClosetCaptureUITests/testSavedPieceCountSurvivesARelaunch` | PASS | A valid capture is visible as one personal piece, the app terminates, and the same local state is visible after relaunch. |
| Save-to-Today RED -> GREEN | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LumiiUITests/ClosetCaptureUITests/testKeepingARecommendationConfirmsItWasSavedToToday` | PASS after two scoped UI repairs | The initial test proved that the empty Keep action did not confirm a save; a second run exposed an unreachable Keep action on the short phone screen. The repaired scrollable session lets the user keep a recommendation, writes a local outfit snapshot, and displays **Saved to Today**. |
| Full regression + coverage | `xcodebuild test -quiet -enableCodeCoverage YES -resultBundlePath /private/tmp/lumii-persistence-final-coverage.xcresult -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` then `xcrun xcresulttool get test-results summary --path /private/tmp/lumii-persistence-final-coverage.xcresult` | PASS | 26 tests passed, 0 failed, 0 skipped on iPhone 17 Pro / iOS Simulator 26.5. `xcrun xccov view --report` reports 93.60% app line coverage (805/860). |

## Guarantees

| What is guaranteed | Test | Type | Result |
| --- | --- | --- | --- |
| A valid captured item preserves stable fields and the original note. | `testValidatedItemPreservesOriginalUserNoteAndEditableFields` | Unit | PASS |
| Empty/whitespace-only item names produce a clear validation failure. | `testValidatedItemRejectsAnEmptyOrWhitespaceOnlyName` | Unit | PASS |
| A real user note is not silently translated or changed. | `testValidatedItemDoesNotSilentlyChangeTheUserNote` | Unit | PASS |
| An ordinary item round-trips through local storage without changing its metadata or original note. | `testLocalRepositoryRoundTripsAnOrdinaryClosetItemWithoutChangingItsNote` | Unit | PASS |
| A first launch with no saved local closet is safe and starts empty at the repository boundary. | `testLocalRepositoryReturnsAnEmptyClosetBeforeAnythingHasBeenSaved` | Unit | PASS |

## UI verification

`ClosetCaptureView` now provides a local review sheet for name, category, availability, warmth, and original note. It is compiled and included in the local simulator build. `LumiiUITests/ClosetCaptureUITests.swift` verifies that the menu opens the sheet with its required controls, an unnamed item presents a useful accessible alert, a valid item produces a visible personal-piece count, and that count survives an app relaunch. The test harness clears only its isolated app state through an explicit test environment flag; no user-facing reset route was added.
