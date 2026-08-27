# Current build status and next steps

## Status as of 2026-08-25

Lumii is an early **local iPhone simulator prototype**. It is not yet an account-backed, cross-platform, cloud-AI, weather-aware, shopping, or virtual-try-on product. The full product vision remains authoritative in `product-vision.md`; this document separates what is verified now from the staged build plan.

## Implemented and verified

### Today and local closet

- Minimal Today Home with one natural-language prompt and accessible menu control.
- Deterministic complete-look recommendation from a fictional sample closet, respecting clean availability and required top/bottom/layer/shoes roles.
- Ordinary local closet-item capture for name, category, availability, warmth, and original user note.
- Original note preservation without silent translation or rewriting.
- Local protected persistence for ordinary closet metadata and ordinary saved outfit snapshots.
- Valid capture, visible personal-piece count, and local closet state surviving an app relaunch.
- A recommended outfit can be saved to Today and confirms that it was saved.
- Keyboard Done control and scrollable active-look screen so actions remain reachable on a phone.
- Rebuilt app shell: the warm-editorial Today session is now the running app, with a secondary menu route to Closet, Lookbooks, Search, and Settings.
- Reversible quick-strip outfit editing: ranked replacements preview before Keep, and Undo restores the prior look.
- Ordinary garment capture with local camera/library paths, byte/type/pixel validation for file intake, decoded camera-pixel limits, reviewable derived attributes, and explicit local-only handling.
- Local lookbooks with text references that preserve the original wording alongside editable derived ingredients; local search with visible filters; local appearance/accent Settings and an in-app design-system gallery.
- Local wardrobe memory for explicit favourites, wear count, last-worn date, and user-confirmed season tags. Existing local JSON migrates to unknown/no-record memory safely; Closet exposes local sort and filter controls without fabricating sample history.

### Current verification evidence

- The last complete regression/coverage run before the latest save-flow increment recorded **26 passing tests, 0 failures, 0 skips**, and **93.60% app line coverage** on iPhone 17 Pro / iOS Simulator 26.5.
- The focused Save-to-Today UI regression passed after the save and scrollability repairs.
- Focused Wave 3 unit/UI checks passed after wiring the new root. The full suite still needs an acceptance rerun; the current capture-quality fixture has five assertion failures to resolve or re-baseline before claiming a full green gate.

See `docs/testing/closet-item-draft.tdd.md` for exact commands and evidence.

## Explicitly not implemented

- A saved-outfit history view and feedback persistence UI. The feedback domain and learning-permission boundary exist, but those records are not yet stored/reopened through a user-facing history view.
- Live weather, calendar, notification, packing, beauty/hair/nails, Studio, body model, or personal virtual try-on.
- Accounts, sync, backend, cloud AI, retailer/product ingestion, price monitoring, carts/wishlists, or purchase/return evidence.
- iPad, Mac, Android, release, App Store, or Play Store delivery.

## Privacy boundary in force

Only ordinary garment metadata and fictional sample data belong in the current local slice. No personal body/face/pose photos, measurements, weight/fluctuation data, intimate-fit notes, calendar/location, retailer credentials, payment data, cloud synchronization, remote AI, or external retailer connection is accepted or transmitted.

The temporary test reset is available only when the UI-test launch environment explicitly sets `LUMII_UI_TESTING=1`; a normal user has no reset route.

## Immediate next implementation sequence

1. **Slice 1 acceptance gate.** Repair/re-baseline the capture-quality regression, run full unit/UI/coverage checks, collect light/dark screenshots, and complete the privacy/accessibility sweep.
2. **Feedback and saved-history loop.** Add optional wore/not-worn, comfort, confidence, temperature, movement, support, coverage, note, and explicit learning-permission fields. Persist and restore the saved outfit plus feedback locally.
3. **Reference paste in Today.** Connect the existing whole-formula/single-piece reference preview and Keep/Undo state machine to an active Today look.

## Steps after Slice 1

1. Benchmark Flutter against the verified SwiftUI flow on iPhone, iPad, Mac, and Android before adopting a shared-client architecture.
2. Add the encrypted sensitive local vault and consent/settings center before accepting personal photos, measurements, or intimate-fit data.
3. Benchmark Supabase with fictional data for RLS, offline sync, conflict resolution, export, and deletion before creating a production project or customer account.
4. Add permissioned weather/calendar plus structured AI interpretation with deterministic offline fallbacks.
5. Benchmark realistic covered virtual try-on and supported retailer connectors as independently consented, cost-bounded capabilities.
6. Complete release hardening, legal/store assets, accessibility, support/operations, and explicit App Store/Google Play approval gates.
