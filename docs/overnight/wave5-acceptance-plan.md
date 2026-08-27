# Wave 5 plan — acceptance: seeing what has only been asserted

**Status: proposed, not started.** Written before implementation per
`WAVE_WORKFLOW.md` and `AGENTS.md`.

## Verified base

Branch `mariam/wave4-wardrobe-memory`, at the state recorded in
`docs/overnight/handoff-2026-08-26-1500.md`: 413 unit tests and 5 UI tests
green, `git diff --check` clean, published to personal `origin`, not merged into
`main`. Wave 5 must begin from a committed version of that state — record the
commit SHA here before writing any code.

## Why this wave

Waves 1–4 built the daily loop and proved it with tests. Three things are
asserted in code and have **never been observed**, and they have been carried as
debts in `queue.md` since Wave 1:

- Dark mode has been authored by hand and contrast-audited, but never looked at.
- Dynamic Type scales through `@ScaledMetric`, but no one has seen AX5.
- VoiceOver labels exist on every control, but no one has heard the app.

A contrast ratio computed in a test is not the same claim as a screen a person
can read. This wave closes the gap between the two. It adds no features.

## User journeys and acceptance criteria

1. **A person who uses their phone in dark mode gets the same app.**
   Every screen reviewed in dark: Today resting, dressing session, Closet,
   piece detail, capture, review card, Search, Lookbook, Memory, reflection,
   Settings. Acceptance: no unreadable pairing, no screen borrowing iOS system
   chrome instead of the Lumii ground, no accent that disappears into charcoal.

2. **A person who needs large type can still get dressed.**
   Every screen at AX5. Acceptance: nothing clipped, nothing overlapping, no
   button below 44pt, no horizontal scrolling of body text, and the primary
   action still reachable in the thumb arc. The Today dock and the Closet filter
   row are the two most likely to break and get checked first.

3. **A person using VoiceOver can complete the first magic moment.**
   Acceptance: submit a request, hear the look, open a piece, swap it, keep it,
   and record a reflection — end to end, without a control that announces as a
   bare "button" or reads out an accessibility identifier.

4. **A person with Reduce Motion on loses nothing.**
   Acceptance: every `LumiiMotion` token degrades to a ≤0.2s cross-fade, and no
   state change becomes invisible because its animation was removed.

## Privacy boundary — unchanged

Still excluded, and this wave adds none of them: weather, calendar, location,
accounts, cloud, sync, retailer connections, personal body/face/pose data,
intimate-fit data, virtual try-on, analytics, any network call.

Screenshots captured in this wave are simulator output of the fictional sample
closet. No real personal data is captured, committed, or attached.

## Out of scope

No new features. Specifically not: weather (W4-A), the pre-mortem (W4-D), the
editable style system UI (W4-C), iPad/Mac layouts, or the design-system gallery
route into Settings — `docs/product-decisions.md` explicitly keeps Settings free
of an in-app design-system surface.

## TDD milestones

| # | RED | GREEN |
| --- | --- | --- |
| 1 | A snapshot-free layout test asserting no Lumii screen sets a fixed frame height that AX5 would clip | Fix the offenders |
| 2 | A test asserting every interactive control exposes a non-empty accessibility label distinct from its identifier | Fix the offenders |
| 3 | A test asserting every `LumiiMotion` token has a Reduce Motion fallback ≤0.2s | Already passing; extend to transitions |
| 4 | A UI test driving request → look → swap → keep → reflect purely through accessibility labels | Fix what it cannot reach |

Observation work (dark mode, AX5, VoiceOver) produces a written review with
screenshots, not a test. It is reported honestly: what was looked at, what was
found, what was not checked.

## Validation

```
xcodebuild -project Lumii.xcodeproj -scheme Lumii \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:LumiiTests -parallel-testing-enabled NO test
xcodebuild ... -only-testing:LumiiUITests -parallel-testing-enabled NO test
git diff --check
```

Both targets must be green with the numbers recorded, not asserted.
`project.pbxproj` must be unmodified at the end — Xcode reformats it on build.

## Commit plan

One commit per milestone, RED before GREEN, plus one commit for the observation
review and its screenshots. Push to personal `origin`. Do not merge into `main`.

## Handoff

Update this file with the exact commits, the observed test numbers, what was
seen in each of the four reviews, unresolved gaps, and the next safe step. Carry
the handoff protocol forward so the session after this one does the same.
