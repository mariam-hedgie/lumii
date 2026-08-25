# Wave 4 handoff — closet memory and feedback

## Starting point

- **Repository:** `mariam-hedgie/lumii`
- **Branch:** `mariam/wave3-closet-polish`
- **Published commit:** `8f2cb12 feat: complete wave 3 closet and today flow`
- **Remote:** `origin/mariam/wave3-closet-polish` matches local `HEAD`.
- **Do not merge to `main` without an explicit user request.**

The working tree was clean immediately after that push. Begin by checking it again; do not overwrite any new user changes.

## What is actually in the app

- A local, SwiftUI iPhone prototype with no account, sync, calendar, location, shopping, or remote AI.
- Today: natural-language request, one recommendation, prompt echoed back verbatim, compact change-piece preview, Undo/Keep, and repeatable local saves.
- Closet: ordinary item capture and edit, clear separation of personal versus fictional sample pieces, name/note search, wearable-now, and category filtering.
- Lookbooks: local text references can be tried on Today as a non-destructive preview, then kept or undone.
- Search: literal/natural-language parsing and editable search facets exist, but reader/provenance copy is deliberately not prominent in the main UI.
- Settings: appearance changes are immediate; the in-app design-system gallery is removed; export is optional under `privacy → advanced`.

## Verified and not-yet-green boundaries

- Recent focused build/tests passed for prompt visibility, repeated saves, settings/export, and contrast; `git diff --check` passed before commit.
- Do **not** claim the full test suite is green. Five existing capture-quality fixture assertions need repair or an evidence-backed re-baseline.
- Simulator UI runs emitted Xcode debugger-version-store warnings. They are environment noise, not a product verdict; repeat the UI gate before publishing Wave 4.

## The next wave: wardrobe memory first

The user asked for shopping-style closet filters: favourites, most worn, not worn recently, season, and nested facets such as tops → short sleeve → colour. Do not fake these from sample data. Build the records that make them truthful, then add the UI.

### Scope

1. **Acceptance repair first**
   - Investigate the five capture-quality assertions. Repair the fixture or code only with a documented reason; do not silently weaken thresholds.
   - Run the full unit/UI suite and record exact results.

2. **Local wardrobe-memory data model**
   - Add explicit, local-only fields/records for `isFavourite`, `wearCount`, `lastWornAt`, and user-confirmed season tags.
   - Preserve the privacy boundary: ordinary garment/wear data only; no sensitive body, calendar, location, retailer, or cloud fields.
   - Make migration/default behavior safe for existing local JSON.

3. **Saved-look history and feedback**
   - Add a chronological saved-look view.
   - Let a person explicitly record worn/not worn, comfort, confidence, temperature, movement, support, coverage, optional note, and learning permission.
   - Update wardrobe-memory fields only from explicit user action. No silent learning.

4. **Closet browse controls**
   - Add sort: recently worn, least recently worn, most worn, and favourites.
   - Add facets: category, subcategory/sleeve where data exists, colour, season, availability, favourite.
   - Unknown data stays visible and labelled; it must not disappear or be assumed.

5. **Finish with UI and accessibility checks**
   - Verify the current lowercase rounded style, immediate light/dark/system switching, Dynamic Type, VoiceOver labels, touch targets, empty states, and filter-reset behavior.

## Do not do in this wave

- No live weather/calendar/location.
- No accounts, Supabase, sync, retailer integrations, or shopping purchase data.
- No body/photo/fit-sensitive capture or virtual try-on.
- No made-up usage metrics, seasons, favourites, or AI-derived user preferences.

## Suggested branch and commit plan

1. Create `mariam/wave4-wardrobe-memory` from `origin/mariam/wave3-closet-polish` after fetching and verifying it.
2. Commit the capture-quality acceptance repair separately once its full evidence is green.
3. Commit the local data model + migration + unit tests separately.
4. Commit feedback/history + closet sort/facet UI with focused UI tests.
5. Push each meaningful, validated milestone to the personal `origin`; do not merge.

## Required reading before edits

1. `AGENTS.md`
2. `docs/README.md`
3. `docs/product-vision.md`
4. `docs/product-decisions.md`
5. `docs/current-build-status.md`
6. `README.md`

Use the project’s TDD workflow: write and run a focused RED test before production changes, then rerun it green. Keep the handoff/status docs current when a decision or implementation boundary changes.
