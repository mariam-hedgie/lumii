# Current build status and next steps

## Status as of 2026-08-24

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

### Current verification evidence

- The last complete regression/coverage run before the latest save-flow increment recorded **26 passing tests, 0 failures, 0 skips**, and **93.60% app line coverage** on iPhone 17 Pro / iOS Simulator 26.5.
- The focused Save-to-Today UI regression passed after the save and scrollability repairs.
- The next reversible-outfit-edit test was added as a RED acceptance test; its implementation and final full-suite rerun are still pending.

See `docs/testing/closet-item-draft.tdd.md` for exact commands and evidence.

## Explicitly not implemented

- Garment photo intake, background cleanup, image validation, or automatic CV tagging.
- Outfit-item quick strip, ranked swaps, preview/Keep/Undo state machine, or inspiration copy/paste.
- Wear feedback, contextual learning permission, saved-outfit history view, lookbooks, or search.
- Live weather, calendar, notification, packing, beauty/hair/nails, Studio, body model, or personal virtual try-on.
- Accounts, sync, backend, cloud AI, retailer/product ingestion, price monitoring, carts/wishlists, or purchase/return evidence.
- iPad, Mac, Android, release, App Store, or Play Store delivery.

## Privacy boundary in force

Only ordinary garment metadata and fictional sample data belong in the current local slice. No personal body/face/pose photos, measurements, weight/fluctuation data, intimate-fit notes, calendar/location, retailer credentials, payment data, cloud synchronization, remote AI, or external retailer connection is accepted or transmitted.

The temporary test reset is available only when the UI-test launch environment explicitly sets `LUMII_UI_TESTING=1`; a normal user has no reset route.

## Immediate next implementation sequence

1. **Reversible outfit editing.** Implement a portable edit state machine: select an outfit role, preview a compatible clean replacement, Keep it, or Undo exactly back to the original ordered look. Complete the active RED test and add unit coverage for state transitions.
2. **Feedback and saved-history loop.** Add optional wore/not-worn, comfort, confidence, temperature, movement, support, coverage, note, and explicit learning-permission fields. Persist and restore the saved outfit plus feedback locally.
3. **Lookbooks and reference clipboard.** Add a local lookbook entry and structured fixture/reference path. Support applying a whole formula or one piece to an active look as a preview, then Keep/Undo with source-aware uncertainty.
4. **Closet capture hardening.** Add deliberate ordinary-garment image intake with allowlisted type, size/pixel limits, decoding, error recovery, and separate original/derived editable fields. Keep photo/body-sensitive paths out.
5. **Local search and Home polish.** Add literal + natural-language-ready local search, menu destinations, appearance preferences, light/dark checks, Dynamic Type, VoiceOver, and rendered simulator review.
6. **Slice 1 acceptance gate.** Run full unit/UI/coverage suite; collect light/dark screenshots; inspect source, fixtures, and artifacts for sensitive data, secrets, and network use; update evidence docs.

## Steps after Slice 1

1. Benchmark Flutter against the verified SwiftUI flow on iPhone, iPad, Mac, and Android before adopting a shared-client architecture.
2. Add the encrypted sensitive local vault and consent/settings center before accepting personal photos, measurements, or intimate-fit data.
3. Benchmark Supabase with fictional data for RLS, offline sync, conflict resolution, export, and deletion before creating a production project or customer account.
4. Add permissioned weather/calendar plus structured AI interpretation with deterministic offline fallbacks.
5. Benchmark realistic covered virtual try-on and supported retailer connectors as independently consented, cost-bounded capabilities.
6. Complete release hardening, legal/store assets, accessibility, support/operations, and explicit App Store/Google Play approval gates.
