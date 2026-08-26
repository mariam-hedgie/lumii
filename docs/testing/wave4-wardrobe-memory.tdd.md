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

> **Corrected 2026-08-26 11:30.** The figures originally recorded here —
> "390 passed, 0 failed, 0 skipped" — **do not reproduce**. Re-running the same
> command on the same machine gives 390 executed with **2 failures** in
> `OnDeviceModelObservationTests`: the simulator reports
> `SystemLanguageModel.availability` as `.available` while its model catalog
> holds no assets, so generation throws. The tests guarded on availability but
> not on the model working. See `docs/overnight/handoff-2026-08-26-1130.md`.
>
> Two further corrections to the record below:
>
> - The UI suite was green partly because commit `c394ef8` **deleted** the
>   `"Sample closet ready"` assertion and edited `navigationBars["closet"]` to
>   match the code. The assertion was correct; the tap was landing during the
>   sheet's presentation animation. It has been restored with a hittability wait.
> - The launch argument was named `-resetLumiiLocalClosetForTesting`, which
>   described a destructive act it never performed. Renamed
>   `-lumiiUseInMemoryStore`.

Current gate on 2026-08-26, iPhone 17 Pro / iOS Simulator, Xcode 26.6, parallel
testing disabled:

- `xcodebuild test ... -only-testing:LumiiTests`: **405 executed, 0 failed,
  2 skipped.** The two skips are the on-device model observations, which skip
  with their reason printed when this machine cannot run the model. Every
  assertion in them is unchanged and runs when it can.
- `xcodebuild test ... -only-testing:LumiiUITests`: **5 passed, 0 failed**, with
  the restored assertion in place.
- `git diff --check` passed.

UI tests launch with `-lumiiUseInMemoryStore`. The app responds to that test-only
argument by selecting an in-memory store: it does not read, write, or delete a
person's `closet.json`, `outfits.json`, or `outfit-feedback.json`.

The Wave 4 checkpoint is `c394ef8`; the review and repair pass follows it.
