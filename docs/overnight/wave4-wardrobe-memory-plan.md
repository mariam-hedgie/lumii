# Wave 4 plan — wardrobe memory

Base: `mariam/wave4-wardrobe-memory` at `ad2dd1e`.

## Boundaries

All records stay local. This wave excludes weather, calendar, location,
accounts, cloud/sync, retailers, body/face/pose data, intimate-fit data, and
virtual try-on.

## Remaining user journeys

1. A person can revisit saved looks in chronological order.
2. From a saved look, they can explicitly say worn or not worn and optionally
   add comfort, confidence, temperature, movement, support, coverage, a note,
   and permission to learn.
3. Only an explicit worn action increments item wear memory; feedback without
   permission stays available for reflection but is excluded from learning.

## TDD milestones

1. Add RED tests for saved-look feedback persistence and explicit wear-memory
   updates, then implement a local atomic snapshot store and migration.
2. Add RED tests for chronological history and feedback selection, then build
   the Memory screen and reachable navigation.
3. Run focused unit tests, UI tests, complete suite/coverage, accessibility
   checks, and `git diff --check`; record actual outcomes here.

## Commit plan

Keep RED and GREEN commits separately, push each validated milestone to
`origin/mariam/wave4-wardrobe-memory`, and do not merge into `main`.
