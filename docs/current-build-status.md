# Current build status and next steps

## Status as of 2026-08-26 (end of Wave 5)

Lumii is a **local iPhone prototype**, running in the iOS Simulator. It is not
an account-backed, cross-platform, cloud-AI, weather-aware, shopping, or
virtual-try-on product. The full vision remains authoritative in
`product-vision.md`, and the confirmed social direction is in
`product-direction-social.md`; this document separates what is verified now
from what is planned.

Branch `mariam/wave4-wardrobe-memory`, not merged into `main`.

## Verification evidence — observed, not asserted

iPhone 17 Pro / iOS Simulator, Xcode 26.6, parallel testing disabled.

| Check | Result |
| --- | --- |
| `LumiiTests` | **429 executed, 0 failures, 0 skipped** |
| `LumiiUITests` | **8 executed, 1 skipped, 0 failures** |
| App line coverage | **60.37%** (12089/20025) |
| `LumiiTests` coverage | 96.44% |
| `git diff --check` | clean |

The one UI skip is `AppearanceReviewTests`, the screenshot review harness,
gated behind `TEST_RUNNER_LUMII_REVIEW=1`. It is a review tool, not a gate —
run it deliberately under a chosen appearance and content size.

### Coverage by layer, and why the number is what it is

| Layer | Coverage |
| --- | --- |
| `Vision/` | 89.7% |
| `Intelligence/` | 89.6% |
| `DesignSystem/` | 85.7% |
| `Persistence/` | 77.3% |
| `Domain/` | 75.2% |
| `Features/` | **36.1%** |
| root (`LumiiApp.swift`) | 19.0% |

The reasoning layers — the parts that decide what to recommend and what a photo
does or does not show — are well covered. `Features/` is SwiftUI view code that
unit tests do not execute; it is exercised by the UI suite, which does not
contribute line coverage. **Do not read 60.37% as "40% of the logic is
untested."** Read it as: the logic is tested, the views are driven by 8 UI
tests, and the gap between those two facts is where snapshot-free layout and
accessibility tests now live (`DynamicTypeLayoutTests`, `AccessibilityLabelTests`).

A previous version of this document recorded "26 passing tests and 93.60%
coverage". Both figures were real when written and are now long out of date;
the app has grown roughly tenfold since.

## Implemented and verified

**Today and the dressing session.** Resting home with one natural-language
prompt and a single menu control. Deterministic complete-look recommendation
over the dependency graph, honouring availability and required roles. Quick
strip → swap tray → immediate preview → Keep/Undo. Reference paste from a
saved idea, preview-only until Keep.

**Closet.** Request-led garment capture from camera or library with byte, type
and pixel validation; capture-quality scoring that caps downstream confidence;
reviewable derived attributes with provenance; original note preserved
verbatim. Local sort and filter that never fabricate history.

**Memory.** Saved looks, and one reflection per look — the person's latest
word, correctable. Wear counts follow corrections rather than accumulating.
Explicit learning permission, structurally enforced.

**Search.** Literal filters plus natural-language retrieval with visible,
editable constraints.

**Settings.** Light/dark/system, eight accents, a `your data` section with
explicit local JSON export, and sample-closet control.

**Persistence.** Local, atomic, `.completeFileProtection` on every write.
Deleting every piece stays deleted — the sample closet does not grow back.

**Accessibility (Wave 5).** Dark mode, AX5 Dynamic Type and VoiceOver all
observed rather than asserted, with screenshots. See
`docs/overnight/handoff-2026-08-26-1800.md` for what that found.

## Explicitly not implemented

- Live weather, calendar, notifications, packing, beauty/hair/nails, Studio,
  body model, personal virtual try-on.
- Accounts, sync, backend, cloud AI, retailer ingestion, price monitoring,
  carts, purchase or return evidence.
- **Anything social.** The direction is confirmed; nothing is built. See
  `product-direction-social.md`.
- iPad, Mac, Android, release or store delivery.

## Privacy boundary in force — swept 2026-08-26

Verified by grep across `Lumii/` this wave, all clean:

- **No network.** No `URLSession`, `URLRequest`, `NWConnection`, `WKWebView`,
  or `dataTask`. No `http(s)` literal outside documentation comments.
- **No secrets.** No API key, token, bearer, or credential identifier.
- **No analytics or telemetry.** No Firebase, Sentry, Crashlytics, os_log.
- **No face, body, pose or person detection.** `Vision` is imported in exactly
  one file and uses `GenerateForegroundInstanceMaskRequest` — foreground
  subject segmentation, never a person request.
- **No sensitive body fields.** No weight, measurement, or intimate-fit
  property anywhere in `Domain/`.
- **`Domain/` imports only Foundation**, across all 27 files, so it stays
  portable for Android.
- **No `print()`** left in shipping code.

The UI-test launch argument is `-lumiiUseInMemoryStore`. It selects an
in-memory store; it does not read, write, or delete a person's local files, and
there is no reset route for a normal user.

## Immediate next sequence

Wave 6, planned in `docs/overnight/queue.md`. In order: image-led navigation
for lookbooks and closet, then the privacy re-sweep as a standing gate item,
then whichever of the parked briefs Mariam opens.
