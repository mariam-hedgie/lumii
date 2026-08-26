# Wave 4 handoff — wardrobe memory

## Verified base and boundaries

This branch, `mariam/wave4-wardrobe-memory`, was created from published Wave 3
commit `8f2cb12` on `mariam/wave3-closet-polish`. It is pushed to the personal
`origin` remote and has not been merged into `main`.

All Wave 4 data stays local. This wave excludes weather, calendar, location,
accounts, cloud/sync, retailer connections, personal body/face/pose data,
intimate-fit data, and virtual try-on.

## Delivered journeys

1. A person can deliberately mark a closet item as a favourite, record a wear,
   and confirm seasons. Missing legacy data remains false, zero, nil, and empty
   rather than inferred.
2. A person can sort or filter the actual closet by favourites, confirmed
   season, most/least/recently worn, without invented colour or subcategory
   fields.
3. A person can see saved looks newest first and explicitly record whether a
   saved look was worn, optional outcome detail, and whether Lumii may learn.
   A saved look alone is never assumed worn.
4. The user can reach Memory from the navigation menu. Feedback and local
   wardrobe state use protected, atomic local JSON; only an explicit worn
   reflection increments wear memory.

## TDD milestones and commits

| Milestone | RED checkpoint | GREEN checkpoint |
| --- | --- | --- |
| Truthful local closet memory | `a166650` | `8cf30cc` |
| Explicit memory controls | `3953032` | `ad2dd1e` |
| Local feedback persistence | `b20c01c` | `0193593` |
| Saved-look history and Memory navigation | `ac80dfe` | `1d9a0d9` |
| Indeterminate capture refusal and final gate repair | Existing failing capture fixture run on 2026-08-26 | pending final commit |

## Validation completed on 2026-08-26

- Targeted capture repair: 17 tests passed, 0 failed (`CaptureQualityTests` and
  the two previously failing `ClosetCaptureModelTests`).
- Full unit target: 390 tests passed, 0 failed, 0 skipped on iPhone 17 Pro / iOS
  Simulator 26.5.
- Full UI target: 5 tests passed, 0 failed, 0 skipped on the same Simulator.
- `git diff --check` passed.

The all-scheme invocation did not leave a valid result bundle before the
separate target runs; do not cite it as a green aggregate gate. The complete
unit and UI targets above are the valid final gate.

## Next safe step

Commit and push the final capture-quality/test-isolation checkpoint, then begin
the next substantial wave only with a new written plan under `docs/overnight/`.
