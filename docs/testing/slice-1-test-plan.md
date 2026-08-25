# Slice 1 test plan: Living closet and daily stylist

## Purpose and release gate

This plan verifies the first Lumii vertical slice without claiming deferred capabilities. Its outcome is a trustworthy local iPhone experience:

> describe a day -> use a closet -> receive one strong outfit idea -> edit it on a representation -> save and learn.

Slice 1 is ready to accept only when every required automated check is green, the required simulator journeys pass, visual and accessibility review are recorded, and the privacy gate finds no excluded data or network use. A passing test cannot turn an estimate into a fit guarantee or promote temporary request context into permanent memory.

## Test data and environment

- Use deterministic, removable fictional fixtures for people, closets, references, feedback, and images. Fixture names and copy must make their fictional/sample status clear.
- A local tester may add an ordinary garment photo only through the deliberate capture path. Test fixtures must not contain personal body/face/pose imagery, measurements, weight/fluctuation context, intimate-fit notes, calendar/location data, retailer credentials, email, payment data, or production secrets.
- Run automated tests against a fresh isolated local store. The current UI harness uses an explicit test-only launch environment plus reset argument, so it clears only its own app-sandbox store before a scenario; a normal user launch has no reset route. Persistence tests may relaunch the app against that explicit test store, then must clean it up.
- Run simulator UI tests on the supported iPhone simulator in both light and dark appearance. Record the device/runtime in the evidence log.
- Keep network disabled or intercepted for Slice 1 tests. Any outbound request is a failure, not a reason to substitute remote AI, weather, shopping, sync, or analytics behavior.

## Automated test suite

### Unit: model and provenance rules

| Area | Required checks | Pass condition |
| --- | --- | --- |
| Closet-item mapping | Create, edit, and round-trip all Slice 1 fields: id, image references, name, category/roles, colors, material/opacity/warmth, availability, original note, translated note, provenance/confidence, and confirmed comfort/fit notes. | Original note is byte-for-byte preserved; derived fields remain editable and retain their own provenance. |
| Request mapping | Preserve original natural-language request; extract only editable constraints/time window/session context. | An extracted constraint never overwrites permanent preferences without an explicit confirmation path. |
| Reference mapping | Represent a local/removable reference, extracted ingredients, and each source-to-closet mapping confidence. | The reference source and mapping uncertainty remain visible in the model. |
| Feedback mapping | Store worn/not worn, optional signals, note, and learning permission. | Feedback without learning permission is available as a reflection but excluded from learning input. |
| Serialization/migration | Encode/decode all valid model records and reject malformed/unknown required fields without a crash. | No silent data loss, no fabricated defaults for unknown fit/material/body/weather facts. |

### Unit: deterministic recommendation rules

| Scenario | Required assertion |
| --- | --- |
| Availability | Laundry, unavailable, and otherwise non-available items never appear in a recommendation. Clean/available fixtures can appear. |
| Completeness | A result includes every required role for the active request; when a required role is missing, return an exact next-item capture need or an explicit no-result, never a partial outfit presented as complete. |
| Layer requirement | A request requiring a warm layer chooses a valid available layer or returns an explicit unresolved requirement. It does not invent weather, fabric, or warmth. |
| Confirmed notes | A user-confirmed relevant note can exclude or deprioritize an item; an unconfirmed inference cannot be asserted as fact. |
| Determinism | Identical fixtures and request produce the same ordered outfit, reason, caveat/unknown, and ranked replacements. |
| Closet-first | Daily recommendation output contains only owned/sample closet items. It never injects an external product or shopping link. |
| Explanation | Every result has a concise reason and only evidence-supported practical caveat; unknown facts remain labelled unknown. |
| Temporary context | A temporary body-state/comfort phrase changes this recommendation only; the next fresh request has no inherited constraint unless the test explicitly confirms it. |

### Unit: editing and state transitions

| Scenario | Required assertion |
| --- | --- |
| Item swap | Replacing one role preserves the other ordered outfit layers and applies only a compatible available replacement. |
| Preview/Keep | Preview does not persist or replace the committed look; Keep commits exactly the previewed state. |
| Undo | Undo after a swap restores the exact prior outfit, request, source attribution, and status. |
| Whole-reference paste | Map a reference formula to credible owned equivalents with mapping confidence; retain the pre-paste outfit until Keep. |
| Single-piece paste | Change only the targeted role when a source piece is used; do not silently replace unrelated layers. |
| No equivalent | Explicitly return closest owned substitute, targeted search state, or separately labelled shopping candidate—not an unrelated hidden substitution. |
| Repeated edits | Undo/Keep sequences remain deterministic and do not corrupt the saved source look. |

### Integration: local journey and persistence

Automate these flows through the real feature boundaries (request parsing/controller, local store, recommendation, session state), without reaching a network service:

1. New sample user enters an ordinary request, receives a complete sample-closet outfit, and sees the original request plus editable extracted constraints.
2. User with no relevant closet item receives a single exact capture request plus both sample-closet and save-for-later routes.
3. User captures an allowed ordinary garment fixture, reviews/edits the item, and can use it in a subsequent local recommendation.
4. User swaps an item, previews it, keeps it, then undoes it; the prior outfit is exactly restored.
5. User applies both a whole reference and a single reference piece; each retains source-aware mapping and a working Undo path.
6. User saves an outfit, records optional feedback with and without learning permission, terminates/recreates the app session, and verifies saved outfit/reflection behavior according to permission.
7. Corrupt local record/image metadata produces a safe, user-visible error/retry state and leaves existing valid data intact.

## Simulator UI acceptance suite

Run these as stable UI tests where practical. Where visual judgement cannot be automated, capture the specified evidence and perform the manual check below.

| Journey | UI assertions |
| --- | --- |
| Resting Home | Shows the single main composer and discreet reachable menu/escape control; contains no default dashboard cards, avatar, feed, streak, or persistent navigation bar. |
| Composer to session | User can type/dictate-equivalent fixture text, submit, and see the same screen become an editable dressing session rather than a chat transcript. The original request remains editable. |
| No-closet recovery | A missing role asks for the one useful next capture, explains why, and exposes both **Try the sample closet** and **Save for later**. |
| Capture review | Front/back fixture capture reaches review; editable original and translated notes are visibly distinct; cancellation/error has an understandable recovery action. |
| Dressing canvas | Chosen flat lay or neutral body double is central and labelled as a visual preview where non-photographic. No personal-photo, nude, lingerie, or intimate-body workflow is present. |
| Quick strip and swap | Tapping a worn item leaves the canvas visible, opens a low quick strip with item, one useful note, and Swap; a replacement previews immediately with Keep and Undo. |
| Reference paste | Whole-look and single-piece **Use in this look** actions display source-aware mapping, preview before commit, Keep, and Undo. |
| Save and reflection | Save confirms the local outfit; optional feedback can be skipped; after relaunch, the saved state is restored. |
| Appearance | Repeat Resting Home and active session in light and dark mode. System mode follows simulator appearance; accent color stays legible and consistent if exposed in Slice 1. |

## Accessibility verification

Automate accessibility identifiers and labels for critical controls, then complete the following simulator checks:

- VoiceOver can identify and activate menu/escape, composer, attachment, submit, each tappable worn item, Swap, Keep, Undo, save, and feedback controls; labels explain state rather than relying on color alone.
- At the largest supported Dynamic Type size, the Home composer, quick strip, replacement tray, and persistence actions remain usable without clipped essential text or unreachable actions.
- All interactive targets meet the project’s minimum touch target; quick-strip actions remain separately operable.
- Contrast passes for both light/dark appearance and the selectable accent color. Verify error, preview, disabled, and focus states as well as normal text.
- Focus order follows the visual journey: recommendation/context -> canvas item -> quick strip/tray -> prompt dock, without trapping the user in an overlay.
- Reduce Motion does not remove essential state changes; transitions retain a non-animated understandable equivalent.

## Privacy and security gate

Run before every Slice 1 acceptance candidate and preserve the results with the build evidence:

1. Inspect fixtures, source, test artifacts, local test store, application logs, crash/error output, and screenshots for excluded sensitive fields, personal images, credentials, tokens, or payment/retailer data.
2. Scan source and configuration for hardcoded secrets and network client usage. Confirm the Slice 1 app makes no remote request during automated or simulator journeys.
3. Verify image intake is allowlisted, bounded by practical size/pixel limits, decodes before use, rejects bad input safely, and exposes an actionable failure state.
4. Verify user text is treated as data: malformed input cannot crash persistence, render as executable HTML, or become silently confirmed profile data.
5. Confirm no screenshot, log, or error message exposes ordinary garment images/notes beyond the local test context.
6. Confirm representation paths offer only flat lay/neutral body double and fixture assets. Any route for face/body/pose photos, measurements, body-state profile, intimate notes, calendar, location, retailer login, sync, sharing, push, checkout, remote AI, or image generation is absent or explicitly blocked as deferred.

Any finding in this gate blocks acceptance until it is removed or a later approved consent/security slice owns it.

## Manual visual review

On the iPhone simulator, collect screenshots (and a short interaction recording when possible) for: resting Home, focused composer, first outfit, quick strip, swap preview, whole-reference paste, single-piece paste, capture review, save, and feedback. Review each against `docs/ui-direction.md` and `docs/first-screen-flow.md`:

- The resting screen is calm and minimal; it reads as an assistant, not a dashboard or generic chat app.
- In-session, the representation is visually central; panels/controls never obscure it by default.
- Garment color/detail is sufficiently distinguishable for the fixture set; the layout is editorial and alive rather than card-heavy, toy-like, or game-like.
- Motion clarifies a layer, preview, Keep, or Undo; it does not delay a rushed choice or create celebratory noise.
- Empty, loading, unavailable-item, invalid-capture, and persistence-error states remain calm, legible, and recoverable.
- Light/dark/system appearance and accent color preserve hierarchy and accessibility rather than imposing a presumed feminine theme.

Record reviewer, device/runtime, build identifier, date, evidence paths, and each pass/fail finding. Visual failures are defects even when UI tests pass.

## Acceptance mapping and evidence ledger

| Slice 1 contract acceptance | Automated proof | Simulator/manual proof |
| --- | --- | --- |
| New user reaches credible recommendation or exact next capture with no profile setup | Recommendation + no-closet integration tests | Resting Home, submit, and no-closet UI journeys |
| Captured/sample items are editable and original/derived notes are distinct | Model mapping + capture integration tests | Capture-review screenshot and VoiceOver check |
| Outfit stays coherent through swap, whole-reference paste, single-piece paste, and Undo | Editing state unit tests + reference integration test | Quick strip, swap, both paste, and Undo recording |
| Save and feedback survive restart locally | Persistence integration test | Save/reflection/relaunch UI journey |
| Minimal hierarchy works in light/dark | UI structure assertions | Light/dark screenshot review |
| Accessibility baseline passes | Identifiers/labels and layout assertions | VoiceOver, Dynamic Type, contrast, targets, focus, Reduce Motion review |
| No excluded sensitive data/secrets/network behavior | Fixture/source/log/network/security checks | Artifact and screenshot inspection |

## Self-healing test loop

For each implementation increment, run the smallest affected unit/integration/UI suite first, then the full Slice 1 automated suite. If a check fails:

1. Preserve the failing test, screenshot, log, or reproducible simulator steps.
2. Classify it as contract, model/state, UI/accessibility, persistence, or privacy/security.
3. Make one scoped repair that addresses the failure without broadening Slice 1 or weakening the assertion.
4. Re-run the failing check, then the relevant regression suite.
5. After three failed scoped repairs, or if fixing it requires sensitive/remote/deferred capability, stop and request a product or security decision rather than bypassing the boundary.

The final evidence ledger must link the green automated run, simulator artifacts, and privacy gate result. Deferred capabilities remain marked deferred; they are never faked to satisfy this plan.
