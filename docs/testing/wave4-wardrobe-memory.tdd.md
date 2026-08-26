# Wave 4 TDD evidence — wardrobe memory

## Behaviour proven

- Default closet memory is unknown until a person explicitly changes it; legacy
  closets decode safely without fabricated favourites, wears, dates, or seasons.
- Favourites, confirmed seasons, and wear actions persist locally and have
  explicit app-model entry points.
- Wear feedback is local, protected, atomic, and learnable only when a person
  grants permission. Only an explicit `wasWorn` reflection increments item wear
  history.
- Saved looks are ordered newest first; Memory is reachable in the app.
- An indeterminate capture frame is not usable and cannot yield colour or name
  guesses, even if a numerical exposure multiplier would otherwise be nonzero.

## RED and GREEN mapping

| Behaviour | RED evidence | GREEN evidence |
| --- | --- | --- |
| Local wardrobe defaults/persistence | `a166650` | `8cf30cc` focused `ClosetItemDraftTests` (8 passed) |
| Explicit local controls | `3953032` | `ad2dd1e` focused tests |
| Feedback persistence/consent | `b20c01c` | `0193593` focused `FeedbackLearningPermissionTests` (12 passed) |
| Saved-look history | `ac80dfe` | `1d9a0d9` focused `SavedLookHistoryTests` (1 passed) and Memory route UI test |
| Capture fixture quality | Pre-fix targeted `ClosetCaptureModelTests` failed the five stated assertions | 17 targeted capture tests passed after the repair |

## Final validation

On 2026-08-26, iPhone 17 Pro / iOS Simulator 26.5:

- `xcodebuild test ... -only-testing:LumiiTests` with parallel testing disabled:
  390 passed, 0 failed, 0 skipped.
- `xcodebuild test ... -only-testing:LumiiUITests` with parallel testing
  disabled: 5 passed, 0 failed, 0 skipped.
- `git diff --check` passed.

UI tests launch with `-resetLumiiLocalClosetForTesting`; the app responds only
to that test-only launch argument by using an in-memory preview model. It does
not delete or reset a person's local data.

The final repair and test-isolation checkpoint is `c394ef8`.
