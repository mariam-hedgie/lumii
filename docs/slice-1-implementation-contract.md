# Slice 1 implementation contract: Living closet and daily stylist

## Purpose

This is the first testable Lumii build, not a substitute product. It proves the primary loop while establishing the data, privacy, and interaction boundaries needed for the complete roadmap:

> describe a day → use a closet → receive one strong outfit idea → edit it on a representation → save and learn.

## In scope

### Core user journeys

1. **Start with a request.** Home presents the single natural-language composer from `first-screen-flow.md`; a user can enter a day, vibe, activity, body-state/comfort constraint, or edit request.
2. **Get a usable closet.** The user can use clearly removable fictional sample data or add a real non-sensitive garment through a request-led front/back image capture and review card.
3. **Receive a complete starting look.** Lumii proposes a coherent outfit from clean/available items, includes a concise practical note, and keeps the user’s original request visible/editable.
4. **Edit on the representation.** The outfit is shown as a flat-lay or neutral body-double canvas. Tapping a worn item opens the quick strip; Swap previews ranked relevant alternatives with Undo/Keep.
5. **Use inspiration.** A sample lookbook/reference lets the user apply a full reference formula or one piece to the active look with source-aware mapping, preview, and Undo/Keep.
6. **Save and reflect.** The user saves the outfit to Today/lookbook and can record simple optional wear feedback.

### Essential data represented

- Closet item: id, original image references, display name, category/roles, colors, basic material/opacity/warmth values, availability, original user note, translated editable note, provenance/confidence, and user-confirmed comfort/fit notes.
- Outfit: ordered layers, selected representation, source/request, practical notes, status, save time, and reference source when present.
- Style request: original natural-language text, extracted editable constraints, time window, and temporary session context; it must not silently become permanent preference.
- Reference: source type, local/removable source image or structured fixture, extracted editable ingredients, and explicit source-to-closet mapping confidence.
- Feedback: worn/not worn, optional comfort/confidence/temperature/movement/support/coverage signals, note, and explicit learning permission.

The schema must preserve the original user wording and the provenance of all derived fields. An inference is never stored as user-confirmed fact without an explicit confirmation action.

## Recommendation contract

The Slice 1 recommendation engine can be deterministic and explainable while AI integrations are benchmarked. It must:

- Use only clean/available closet items, sample fixtures, and explicitly entered request context.
- Prefer one complete, context-credible idea over a random shuffle or shopping result.
- Respect category roles, availability, basic temperature/layer requirements, and user-confirmed notes.
- Give a short reason and a practical caveat where evidence supports one.
- Return unknown rather than inventing fit, material, body, or weather claims.
- Keep shopping separate; it must not inject external products into a daily owned-closet answer.

## Representation contract

- Start with editorial flat lay and a neutral configurable body double. These are styling canvases, not verified fit simulation.
- Use layered source assets or generated fixture assets only; no personal-photo model, nude/lingerie generation, or intimate-body inference belongs in Slice 1.
- Label any non-photographic generated representation as a visual preview.
- Keep the character central; initial editing is always tap item → quick strip → Swap → preview → Keep/Undo.

## Privacy and security boundary

### Allowed during early local testing

- Fictional/removable sample people, closets, references, and feedback.
- Real ordinary garment photos only when the user deliberately adds them locally.
- Local, non-networked request and item metadata needed for the current test flow.

### Explicitly excluded until a later verified slice

- Personal body/face/pose photos or video; measurements; weight/fluctuation data; intimate-fit/lingerie notes; calendar; location; retailer logins; email imports; payment data; or cloud synchronization.
- Any remote AI inference or image-generation call using user data.
- Authentication, sharing, external product scraping, push notifications, or checkout.

### Engineering controls required before any sensitive or remote feature

- Data classification and a documented consent/revocation/deletion path.
- Platform-provided secure storage/encryption for sensitive local records and media, with no sensitive content in logs, screenshots, crash reports, or error messages.
- Strict file validation (allowlisted image types, practical size/pixel limits, image decoding before use) and user-visible failure states.
- Validated input schemas at every persistence or network boundary; no rendering of user HTML.
- No hardcoded keys or retailer credentials. Any future secret remains outside the client source and out of version control.
- Auth, authorization, rate limiting, and per-user isolation before sync, sharing, or any remote expensive operation.

## Verification contract

Before Slice 1 is accepted, prove all of the following on the iPhone simulator:

- A new user can enter an ordinary request with no profile setup and reach either a credible sample recommendation or an exact next-item capture request.
- Captured and sample items remain editable; their original notes and derived fields are visibly distinct.
- The selected outfit remains coherent after at least one item swap, a whole-reference paste, and a single-piece reference paste; Undo restores the prior state.
- Save and feedback survive an app restart in the local test environment.
- The resting Home and active dressing session meet the documented minimal-screen hierarchy in light and dark appearance modes.
- Basic accessibility checks pass: screen-reader labels for controls, usable dynamic type, contrast, and minimum touch targets.
- No excluded sensitive fields or network secrets exist in fixtures, local logs, source control, or screenshots.

## Evidence to collect

- Automated unit tests for data mapping, availability filtering, recommendation constraints, swap/paste/Undo, and persistence.
- Integration tests for the request-to-outfit, capture-to-item, and save/feedback paths.
- iPhone simulator screenshots/video for resting Home, composer, first outfit, quick strip, swap preview, reference paste, capture review, save, and feedback.
- A security checklist result covering fixture inspection, input/file validation, and secret scanning.

## Known deferred work

The following are intentionally designed but not claimed as present in Slice 1: realistic personal try-on/movement, body-state visual adjustment, beauty/hair/nail Studio, sophisticated NLP/LLM, live weather/calendar, product ingestion/monitoring, shopping evidence, trip packing, sync, iPad/Mac layouts, Android, and release infrastructure. Each remains required by the full-product roadmap and gets its own benchmark and verification gate.
