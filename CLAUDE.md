# CLAUDE.md — Lumii

Lumii is a private, local-first personal style app for iOS. It is **not** a digital
closet, an outfit generator, or a shopping feed. It models the relationship between
a person, their body, their clothes, their life, and their taste.

This file is always in context, so it stays short. Deeper material lives in files you
load only when the task needs them — see **Where to look** at the bottom.

---

## Read before product work

1. `AGENTS.md` — the standing instruction
2. `docs/product-vision.md` — the thesis and full capability model
3. `docs/product-decisions.md` — confirmed decisions vs. open questions
4. `docs/overnight/build-charter.md` — locked decisions, hard boundaries, architecture
5. `docs/current-build-status.md` — what is verified now

The docs are authoritative. If a decision changes scope or a principle, update the
relevant doc **in the same change**, and mark confirmed decisions separately from
assumptions.

---

## Non-negotiables

**Privacy.** No network calls. No cloud AI. No accounts, sync, or backends. No
analytics or telemetry. No API keys anywhere. No personal body/face/pose imagery,
measurements, weight, or intimate-fit data. Ordinary garment photos only. Everything
on-device.

**Integrity of user input.** The user's original wording is preserved verbatim and
never overwritten by a tidier derived tag. Every inferred attribute carries its
provenance and confidence. An inference is *never* stored as user-confirmed fact —
this is enforced in the type system (`DerivedProvenance` has no `userConfirmed`
case), so do not route around it. Feedback without explicit learning permission
must remain structurally impossible to learn from.

**Honesty.** State uncertainty; `unknown` is a valid and often correct output. Never
invent fit, material, body, or weather claims. Generated imagery is a preview, never
a fit guarantee. Every recommendation explains itself in plain language, traceable
to a rule or a user-approved input.

**No slop.** No lorem ipsum, no `TODO: implement`, no dead buttons wired to `{}`.
If it is on screen, it works — or it is visibly and honestly marked unavailable.
Never weaken a test assertion to get green. Never report a test as passing unless
you ran it and watched it pass.

**Deterministic fallback everywhere.** Intelligence is an enhancement, never a
dependency. If the on-device model is unavailable, slow, or returns nonsense, the
feature still works.

---

## Architecture

```
Features/      SwiftUI only here. Today, Closet, Lookbook, Search, Settings.
Intelligence/  Language understanding. Foundation + FoundationModels.
Vision/        Garment image processing. Proposals only, never facts.
Persistence/   Local repositories, file protection, migration.
DesignSystem/  Tokens and components. No feature code.
Domain/        Pure Swift. Imports ONLY Foundation.
```

Dependencies flow one way:
`Features → Intelligence / Vision / Persistence / DesignSystem → Domain`

A file in `Domain/` that imports SwiftUI is a bug. `Domain/` stays portable because
Android is still a required platform.

**Verify:**
```
xcodebuild -project Lumii.xcodeproj -scheme Lumii \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```
The project uses synchronized folders — new files are picked up automatically.
**Never hand-edit `project.pbxproj`.** A half-written file breaks the whole target,
so always leave the tree compiling.

---

## UX is science and empathy, not magic

Apply these deliberately. Cite the law when a design decision rests on it.

- **Fitts's Law** — time to hit a target scales with distance and inverse size.
  Primary actions get large, close targets. Respect the thumb arc of a hand holding
  a phone; the bottom third is reachable, the top corners are not. 44pt minimum,
  always.
- **Hick's Law** — decision time grows logarithmically with the number of choices.
  Fewer options. The swap tray shows a few ranked credible replacements, never the
  whole closet.
- **Miller's Law** — working memory holds roughly seven items, fewer under stress.
  Someone late for work has less. Chunk; never present a wall.
- **Jakob's Law** — people expect your app to work like the other apps they use.
  Follow iOS convention. Novelty in interaction is a cost paid by the user; spend
  it only where it buys something real.
- **Postel's Law** — accept messy input liberally, act conservatively. Free text,
  typos, and half-sentences are normal.
- **Peak–end rule** — people remember the peak and the ending. The outfit reveal and
  the save confirmation carry disproportionate weight.
- **Doherty threshold** — keep response under ~400ms or show honest progress.

**Consistency rules:** buttons in a series look alike and live in the same place on
every screen. Primary action in the same position every time. One idea per screen.
Destructive actions are never adjacent to routine ones.

**The time promise:** put together in about one minute when rushed. Every added tap,
question, or field is measured against that.

---

## Frontend must not look AI-generated

The visual direction is **warm editorial**: ivory/bone grounds, deep warm ink, dusty
terracotta accent, serif display against a geometric sans. Garments are real objects
on paper — soft shadow, restrained motion.

**Avoid the generated-design tells:** purple-to-blue gradient heroes; a lone acid
accent on near-black; `rounded-lg` on everything; emoji as section markers;
everything centered; Inter/Space Grotesk as the default face; accent bars on rounded
cards; generic flat-card grids; dashboard chrome.

**Take broad inspiration** — if your only references are Dribbble and Awwwards you
are looking at what everyone else looks at. Go to real products, print, editorial
layout, packaging, and pattern-drafting before you go to app galleries.

Never: blocky or Roblox-style avatars, points, streaks, confetti, progress bars as a
substitute for usefulness, or a one-size-fits-all pink skin.

Accessibility is part of done: VoiceOver labels, Dynamic Type, WCAG AA contrast in
both themes, 44pt targets, Reduce Motion respected.

---

## AI, CV, and NLP

On-device only. `FoundationModels` for language, `Vision` + `CoreImage` for garments.

- **Guided generation over parsing.** Use `@Generable` types with `@Guide`
  descriptions so output is constrained during decoding. Never ask for JSON and
  string-parse the reply.
- **Gate on availability, race a timeout.** Note: the iOS Simulator and the host Mac
  can report *different* `SystemLanguageModel.availability`. Check the one you
  actually ship on.
- **Vision proposes, never asserts.** Score capture quality first and let it cap
  downstream confidence. Cluster colour over masked pixels only — never the mean.
  Compare colour in CIELAB with ΔE, because RGB distance is not perceptual distance.
- **Do not infer what a photo cannot show** — fabric, stretch, warmth, size, fit.
- **No face, body, pose, or person detection.** Not even incidentally.

---

## Where to look

`docs/reference-sources.md` holds the curated external reading for design, UX,
frontend craft, on-device AI/CV/NLP, backend, and 3D. Load it when researching, not
by default.

Per-task detail lives in: `docs/ui-direction.md`, `docs/first-screen-flow.md`,
`docs/reference-architecture.md`, `docs/engineering-approach.md`,
`docs/platform-foundation.md`, `docs/competitive-audit.md`, and `docs/testing/`.

---

## Parked — needs a decision from Mariam, do not build

Live weather (WeatherKit needs a paid entitlement) · calendar · location · accounts,
Supabase, sync · retailer ingestion and shopping evidence · personal-photo try-on and
body model · Android/Flutter · iPad/Mac layouts · release infrastructure.

Write a decision brief into `docs/overnight/parked/` instead of building these.
