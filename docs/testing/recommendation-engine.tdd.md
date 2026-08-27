# Recommendation engine TDD evidence

## Scope

This run implements the first small, local recommendation rule for Slice 1: a request receives an ordered outfit only when its required roles can be filled with clean closet items. Journeys and acceptance boundaries were derived from [the Slice 1 implementation contract](../slice-1-implementation-contract.md) and [the Slice 1 test plan](slice-1-test-plan.md).

## RED -> GREEN record

| Stage | Command | Result | Evidence |
| --- | --- | --- | --- |
| RED | `xcodebuild test -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` | Expected failure | The test target compiled to the new behavior and failed because `OutfitRecommendationEngine` was not in scope. This was the intended missing-implementation signal. |
| GREEN | `xcodebuild test -quiet -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` | PASS | Exit status 0 after adding the minimal engine. |
| Coverage | `xcodebuild test -quiet -enableCodeCoverage YES -resultBundlePath /private/tmp/lumii-slice1-coverage.xcresult -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` then `xcrun xccov view --report /private/tmp/lumii-slice1-coverage.xcresult` | PASS | `Lumii.app` line coverage: 97.56% (40/41); `LumiiModels.swift`: 96.97% (32/33). |

## Guarantees

| # | What is guaranteed | Test | Type | Result |
| --- | --- | --- | --- | --- |
| 1 | A role-complete request returns top, bottom, required layer, and required shoes in stable order. | `testRecommendationUsesOnlyCleanItemsAndAddsRequiredWarmLayer` | Unit | PASS |
| 2 | An outfit is not presented as complete when required roles are missing. | `testRecommendationReturnsNilWhenTheRequestCannotBeCompleted` | Unit | PASS |
| 3 | Laundry and unavailable items are never selected. | `testRecommendationExcludesLaundryAndUnavailableItems` | Unit | PASS |
| 4 | A required role available only as unavailable results in no recommendation. | `testRecommendationReturnsNilWhenOnlyAnUnavailableRequiredCategoryExists` | Unit | PASS |
| 5 | Optional layer and shoes are omitted when not requested. | `testRecommendationOmitsOptionalLayerAndShoesWhenNotRequested` | Unit | PASS |
| 6 | Equivalent eligible fixtures resolve deterministically to the first clean item for each role. | `testRecommendationChoosesTheFirstCleanEligibleItemForEachRequiredRole` | Unit | PASS |

## Known limits

This engine intentionally does not yet interpret natural language, rank by actual fit/style/weather, persist outfits, access network services, or handle sensitive personal data. Those behaviors remain subject to their own test-first Slice 1 increments. No checkpoint commit was made: the repository was untracked at the start of this work and the user has not asked to create commits.
