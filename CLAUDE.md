# CLAUDE.md — Lumii

Lumii is a private, local-first personal style app for iOS. It is **not** a digital
closet, an outfit generator, or a shopping feed. It models the relationship between
a person, their body, their clothes, their life, and their taste.

It is becoming a **social** one too — free to use alone, $0.99/year to share your
outfits and closet. See **Where Lumii is going** below. That thesis does not
change: a social layer is distribution and delight on top of it, never an endless
feed, a shopping surface, or a place where people are ranked.

This file is always in context, so it stays short. Deeper material lives in files you
load only when the task needs them — see **Where to look** at the bottom.

---

## Read before product work

There are a lot of docs. Read these six, and only these, unless the task needs more:

1. `AGENTS.md` — the standing instruction
2. `docs/product-vision.md` — the thesis and full capability model
3. `docs/product-decisions.md` — confirmed decisions vs. open questions
4. `docs/product-direction-social.md` — where Lumii is going, and what that collides with
5. `docs/overnight/build-charter.md` — locked decisions, hard boundaries, architecture
6. The newest `docs/overnight/handoff-*.md` — verified state and open threads

Then load only what the task actually needs — see **Where to look** at the bottom.

The docs are authoritative. If a decision changes scope or a principle, update the
relevant doc **in the same change**, and mark confirmed decisions separately from
assumptions.

---

## Session handoff protocol

Long build sessions run out of context or quota mid-work. Plan for it rather than
being surprised by it.

**Stop at a good boundary, before you are forced to.** A good boundary is: the tree
compiles, tests pass, and the work is committed. Never stop mid-wave with a broken
build. If context or quota is running low, finish the current unit of work, commit,
and stop — do not start something you cannot finish.

**If you are an agent** and running low: leave a **compiling tree with fewer
features** rather than a broken tree with more. Partial work that breaks the build
blocks everyone, because synchronized folders auto-include every file.

**When you stop, always produce:**

1. A **timestamped handoff** at `docs/overnight/handoff-YYYY-MM-DD-HHMM.md` covering:
   verified state (with numbers you actually observed), what was decided, what was
   completed, findings worth carrying forward, what remains, and what is parked
   awaiting Mariam's decision.
2. An updated `docs/overnight/queue.md`.
3. **A ready-to-paste prompt for the next session**, given to Mariam in the reply.
   It must name **exactly which docs to read first** — there are many, and a new
   session with no context will otherwise read too much or the wrong ones. It must
   also carry forward this handoff protocol so the next session does the same.

Report honestly in the handoff. A truthful partial result is worth far more than a
claim that something works when it has not been observed working.

---

## Where Lumii is going

**Confirmed 2026-08-26:** Lumii becomes a **social platform** — a place to look
at other people's outfits and closets. The individual product stays **free**;
**$0.99/year** buys sharing. The target is a million downloads plus
subscriptions, which also means advertising Lumii as a marketing workstream.

Build toward that. It does **not** license breaking anything below today: the
social layer needs accounts, a backend, and a network, all of which are still
hard "no"s in this file, and the seam between the free local product and the
paid social one has to be decided before it is built.

Read `docs/product-direction-social.md` before any work that touches sharing,
accounts, payments, or the network. It holds the decision, what it collides
with, and the open questions Mariam still has to answer. Do not resolve those
by editing the non-negotiables.

## Non-negotiables

**Privacy.** No network calls. No cloud AI. No accounts, sync, or backends. No
analytics or telemetry. No API keys anywhere. No personal body/face/pose imagery,
measurements, weight, or intimate-fit data. Ordinary garment photos only. Everything
on-device.

These still hold **today**, and they are what the free tier should keep holding
after the social layer exists. Changing one is Mariam's decision, never an
agent's, and never a side effect of building a feature.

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

The visual direction is **warm editorial**: ivory/bone grounds, deep warm ink, a soft
strawberry accent, and **two chosen faces**. Garments are real objects on paper —
soft shadow, restrained motion.

**The type is Fraunces and Nunito**, both OFL, both shipped in the bundle.
Fraunces — a soft serif with real `SOFT` and `WONK` axes — sets `display` and
`title` only; Nunito sets everything a person reads. This replaced
`Font.system(design: .rounded)`, which read anonymous because SF Rounded is
Apple's default friendly face and therefore the voice of every app that did not
choose one. `LumiiTypography.swift` is the **only** file that resolves a face:
views ask for `.lumiiFont(_:)` or, for an SF Symbol, `.lumiiSymbol(_:weight:)`,
and `TypefaceTests` fails the build if any view names a font itself. Faces are
registered at launch with `CTFontManagerRegisterGraphicsFont` — the project
generates its `Info.plist`, so there is no `UIAppFonts` to use — and if
registration fails every style falls back to `.system(design: .rounded)`.

**An accent is two tokens, not one.** `accentFill` is a surface (3:1, WCAG 1.4.11)
and never carries text; `accentInk` is text (4.5:1) and never becomes a background.
Text on a fill is espresso `onAccentFill`, not white. Holding one token to the text
rule is what made every accent a heavy dark colour — do not merge them back.

**Every word Lumii writes on screen is lowercase** — titles, sections, eyebrows,
buttons, chips, placeholders, errors, VoiceOver labels. The wordmark is **lumii**.
Only the person's own words and system-formatted values keep their capitalisation.
`LumiiTests/CopyStyleTests.swift` enforces this; see `docs/ui-direction.md`.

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
