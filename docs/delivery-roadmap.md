# Full-product delivery roadmap

## Commitment

Lumii will retain the complete product vision in `product-vision.md`. Delivery slices are an order of construction and testing, not a decision to reduce Lumii to a static closet, generic outfit generator, or shopping feed.

**Where this is going (confirmed 2026-08-26).** Lumii becomes a social platform
where people can look at other people's outfits and closets. The individual
product stays **free**; **$0.99/year** buys sharing. The commercial target is a
million downloads plus subscriptions, which makes advertising Lumii a real
workstream alongside the product. Everything below is construction order toward
that end state — see `product-direction-social.md` for the decision, what it
collides with, and the boundary questions still open. Nothing social is built
until those are answered.

Each slice must be a real, usable increment on the iPhone simulator with deliberate UI review and relevant automated checks. A later capability may be shown as planned or unavailable, but never implied to work before it has been implemented and verified.

## Operating contract

- Prefer local/open-source or credible free-tier tools; benchmark material dependencies against a Lumii-specific workload before adopting them.
- Keep personal body photos, measurements, intimate-fit notes, and sensitive appearance data out of early test fixtures. Use fictional/removable sample data until the user explicitly approves a sensitive-data path.
- Do not deploy, merge, make purchases, create paid accounts, add paid infrastructure, or transmit personal sensitive data without the user’s explicit approval.
- After each material change: run the relevant checks, review the iPhone simulator interaction and screenshots, and update the product docs when a decision changes.
- Stop and surface a decision if a later slice would require a material privacy, safety, retailer, or financial commitment.

## Delivery sequence

### 0. Product contract and design system

Complete the information architecture, first-screen flow, capture/editing mechanics, content states, visual tokens, accessibility rules, privacy model, and acceptance criteria. This stage is complete when the product docs provide a non-contradictory implementation contract.

### 1. Living closet and daily stylist

Build the first full iPhone vertical slice:

- Request-led Home prompt and focused composer.
- Fictional configurable sample person/closet plus request-led real garment capture into editable item records.
- Closet availability, structured + original natural-language notes, essential categories, and accessory support.
- One credible outfit recommendation driven by available items and basic full-day weather context.
- Dressing canvas with representation, tappable worn pieces, quick strip, ranked swaps, immediate preview, Keep/Undo, and reference-to-look copy/paste.
- Save an outfit, basic lookbook path, and lightweight wear feedback.

Success condition: a user can describe a day, add only the next needed clothing item or use a sample closet, receive a complete editable outfit, make a targeted swap or paste an inspiration idea, save it, and return feedback in the iPhone simulator.

### 2. Personal intelligence and Studio foundations

Add the editable style system, optional profile/appearance setup, body-state/session overrides, complete foundation/beauty/hair/nail reasoning, richer outfit failure checks, contextual memory, search, and stronger visual Studio modes. The first Studio is honest about visual-preview uncertainty and remains safe for intimate-fit workflows.

Success condition: Lumii can explain and revise a complete look across comfort, coverage, movement, weather, and the user’s approved preferences while preserving control over sensitive inputs.

### 3. Realistic virtual try-on and movement

Benchmark and implement the privacy-approved visual generation path: personal-photo model and/or detailed body double, layered output, rotation, seated/movement/outer-layer scenarios, confidence labels, and smallest-next-step fit guidance. Do not call generated imagery verified fit.

Success condition: supported try-on scenarios render consistently on agreed test hardware, distinguish visual preview from known facts, and never cross the covered-representation safety boundary.

### 4. Shopping intelligence

Add URL/screenshot/receipt/order ingestion; retailer product extraction; evidence cards; reviews/material/fit analysis; returns/exchanges; budgets; carts/wishlists; monitoring; and personalized Buy/Wait/Skip decisions. Start only with explicitly selected region and retailers, and do not store retailer credentials or complete purchases.

Success condition: a supported product source produces a transparent, timestamped evaluation with an actionable verdict, relevant outfit impact, and correct user-controlled save/monitor actions.

### 4b. Accounts, sharing, and the social layer

The commercial goal, and the first stage that requires leaving the device.

Gated on the boundary questions in `product-direction-social.md`, in this
order: confirm that the free tier stays fully local and account-free; decide
what the $0.99 buys (publishing, viewing, or both); write the privacy and
moderation model **before** any schema; run the account/sync benchmark that
`product-decisions.md` approved in principle; then ship sharing of **one
outfit** with explicit per-item consent. Closet sharing is a later and much
larger consent decision. Payments, then the social surface, then moderation
tooling — in that order, because a shipped feed without moderation tooling
cannot be fixed in a hurry.

Hard floor, unchanged by any of it: body/face/pose imagery, measurements,
weight, and intimate-fit data have no path to the network — a type-level
guarantee, not a setting. No in-app ads or telemetry; advertising Lumii to
acquire users is marketing and is a separate thing entirely.

Success condition: a person who never pays still has a complete, entirely local
Lumii; a person who does can share one outfit deliberately, see what they
shared, and take it back.

### 5. Planning, packing, and multi-device access

Add calendar-aware planning, detailed lookbooks, trip packing, weather-aware schedules, controlled sync/export, iPad/Mac layouts, and Android delivery based on the selected client architecture. Preserve privacy and interface hierarchy rather than stretching the phone UI.

Success condition: an approved user can access the same controlled data across target devices, plan a trip or occasion, and understand weather/packing reasoning without duplicate or inconsistent state.

### 6. Release hardening

Complete accessibility, security/privacy review, export/deletion paths, test coverage, performance/thermal/battery testing, content safety checks, crash/error recovery, store metadata, and explicit App Store/Android release approvals.

## Immediate next gate

**Slice 1 is complete and accepted.** Reversible outfit editing, wear feedback,
lookbooks and references, safe ordinary-garment capture, local search, and the
acceptance evidence all landed across Waves 3-5. Wave 5 closed the accessibility
debts by observation: 429 unit tests, 8 UI tests, dark mode / AX5 / VoiceOver
reviewed with screenshots. See `current-build-status.md` for the measured
numbers and `docs/overnight/queue.md` for what is next.

The active next gate is **stage 2** — the editable style system, session
overrides, and outfit failure pre-mortem — plus the image-led closet and
lookbook navigation Mariam asked for, which is the first piece of groundwork
the social layer will need anyway: you cannot show someone else's closet until
your own closet is worth looking at.
