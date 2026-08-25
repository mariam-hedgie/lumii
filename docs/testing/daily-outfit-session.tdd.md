# Daily outfit session TDD evidence

## Scope

This increment turns an outfit request into an explicit local session outcome. It preserves the user's original request and either returns a complete clean-closet outfit, names exactly one next capture category, or asks for a non-empty request. It deliberately does not infer weather, fit, or persistent preferences.

## RED -> GREEN record

| Stage | Command | Result | Evidence |
| --- | --- | --- | --- |
| RED | `xcodebuild test -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` | Expected failure | `DailyOutfitSessionOutcome` was undefined in the newly compiled test target. |
| GREEN | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` | PASS | Exit status 0; ten total unit tests completed in the simulator. |

## Guarantees

| What is guaranteed | Test | Type | Result |
| --- | --- | --- | --- |
| Whitespace-only requests receive an explicit recovery state. | `testSubmitRejectsAWhitespaceOnlyRequest` | Unit | PASS |
| A complete clean closet returns a complete outfit and preserves the exact original request. | `testSubmitReturnsACompleteOutfitAndPreservesTheOriginalRequest` | Unit | PASS |
| Missing capture needs are reported in user-useful priority: top, bottom, required layer, then required shoes. | `testSubmitRequestsTopCaptureBeforeAnyOtherMissingRole`, `testSubmitRequestsBottomCaptureAfterATopIsAvailable`, `testSubmitRequestsLayerCaptureWhenAWarmLayerIsRequired`, `testSubmitRequestsShoeCaptureAfterAllEarlierRequiredRolesAreAvailable` | Unit | PASS |
| Optional categories and unavailable/laundry items are handled correctly. | Remaining `DailyOutfitSessionTests` cases | Unit | PASS |

## UI handoff

`TodayHomeView` consumes these outcomes using fictional sample closet data only. A simulator visual review on iPhone 17 Pro confirmed the resting Home and local app launch. The iOS 26 simulator may show the scene in its resizable-window presentation; this is recorded as platform context, not a full-screen compatibility override. Dedicated UI automation, capture, editing, persistence, and privacy-gate work remain in the Slice 1 test plan.
