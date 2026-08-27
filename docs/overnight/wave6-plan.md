# Wave 6 plan — typeface, image-led browsing, stage 2, weather, privacy

Written **before** any code, per `WAVE_WORKFLOW.md` and `AGENTS.md`.

## Verified base

| Thing | Value |
| --- | --- |
| Branch | `mariam/wave4-wardrobe-memory` (not merged to `main`) |
| Base commit | `3abb7f4` — *docs: add the typeface change to Wave 6, and carry the protocol forward* |
| Working tree | clean at plan time |
| `LumiiTests` | **429 executed, 0 failures, 0 skipped** — re-run and observed 2026-08-26 19:05 on iPhone 17 Pro, parallel testing off |
| `LumiiUITests` | 8 executed, 1 skipped, 0 failures (carried from the 18:00 handoff; re-verified at this wave's gate) |
| App line coverage | 60.37% (carried; re-measured at the gate) |

Every number in the handoff at the end of this wave must be re-observed, not
copied from this table.

---

## Privacy and out-of-scope boundary for Wave 6

Unchanged from Wave 5, and the confirmed social direction does **not** license
relaxing it. In this wave Lumii still has:

- no network call of any kind, no `URLSession`, no remote URL;
- no accounts, no sync, no backend, no payments;
- no analytics or telemetry;
- no calendar, no location, no live weather;
- no face, body, pose or person detection, and no body measurements.

Two specific traps this wave walks near:

1. **Fonts.** Font files are downloaded **at development time** by the person
   building, committed as bundle resources, and registered from the bundle at
   launch. The app never fetches a font. No font CDN, no `fonts.googleapis.com`
   at runtime. Both faces are OFL and their licences ship in the bundle.
2. **Weather (W6-D).** Only `WeatherProviding` plus a deterministic fixture.
   No WeatherKit, no `CLLocation`, no entitlement. Live weather stays parked.

Out of scope: anything social, `project.pbxproj` edits, Android, iPad.

---

## W6-A — the typeface

### The decision being implemented

Mariam chose **Fraunces** (display) + **Nunito** (text) on 2026-08-26.
`Font.system(design: .rounded)` reads anonymous because it is Apple's default
friendly face. This **supersedes** the "one rounded type family at every size"
rule in `CLAUDE.md` and `docs/ui-direction.md`, both of which are updated in the
same commit.

### Journey

A person opens Lumii and the writing has a voice: an editorial soft serif on the
one big line and on titles, a plain humanist sans everywhere text is read.
Nothing about size, spacing, or reachability changes.

### How, given the constraints already checked

- No `Info.plist` on disk (`GENERATE_INFOPLIST_FILE = YES`), so **no `UIAppFonts`**.
  Register at launch with `CTFontManagerRegisterGraphicsFont`.
- Font files go in a new synchronized folder `Lumii/DesignSystem/Fonts/`.
  Synchronized folders add non-source files as bundle resources, so
  `project.pbxproj` is never touched.
- The variable fonts are **instanced to static cuts** with `fontTools` at
  development time, then Latin-subset. A static cut is what lets
  `Font.custom(_:size:relativeTo:)` resolve a face by name; SwiftUI cannot set
  variable axes. The cuts, and the axis values baked into each:

  | File | Axes | Used by |
  | --- | --- | --- |
  | `LumiiFraunces-Display.ttf` | `wght 500, opsz 72, SOFT 80, WONK 1` | `display` (40pt) |
  | `LumiiFraunces-Title.ttf` | `wght 600, opsz 24, SOFT 80, WONK 1` | `title` (27pt) |
  | `LumiiNunito-Regular.ttf` | `wght 400` | `body`, `callout` |
  | `LumiiNunito-Medium.ttf` | `wght 500` | `caption` |
  | `LumiiNunito-SemiBold.ttf` | `wght 600` | `headline`, `eyebrow` |

  Two Fraunces cuts rather than one because that is what the optical-size axis
  is *for*: 40pt display wants the delicate high-contrast cut, a 27pt title
  wants the sturdier one. Glyph coverage was checked against every string
  literal under `Lumii/` before instancing: zero missing glyphs.
- `LumiiTypography.swift` stays the **only** place that resolves a face. The
  seventeen views that currently name `.font(.caption)` and friends directly are
  routed through `lumiiFont`.
- Dynamic Type: `Font.custom(_:size:relativeTo:)`, never a fixed-size custom
  font. `@ScaledMetric` survives only to derive the ratio that scales tracking
  and leading.
- **Deterministic fallback:** `LumiiFontRegistry` reads each registered file's
  real PostScript name back from `CGFont` rather than trusting a hard-coded
  string. If a file is missing or registration fails, the style falls back to
  `.system(design: .rounded)` at the same scaled size. The app is never
  fontless and never crashes on a bad resource.

### TDD milestones

| # | RED test | GREEN |
| --- | --- | --- |
| A1 | `TypefaceTests` — every face registers, and each resolves to a non-empty PostScript name distinct from the others | ship the files, `LumiiFontRegistry` |
| A2 | `TypefaceTests` — every `LumiiTypeStyle` maps to a registered face; `display`/`title` are Fraunces, the rest Nunito | the face map in `LumiiTypeStyle` |
| A3 | `TypefaceTests` — with the registry forced unavailable, every style still yields a font and reports the rounded-system fallback | the fallback branch |
| A4 | `TypefaceTests` — a `lumiiFont` style renders taller at AX5 than at `.large` for **each** style, measured in a real `UIWindow` | `relativeTo:` wiring |
| A5 | `TypefaceTests` — no view file under `Lumii/Features/` or `Lumii/DesignSystem/Components/` contains a bare `.font(` call | route the 17 sites through `lumiiFont` |
| A6 | existing `DynamicTypeLayoutTests` still green at AX5 with the new faces | fix whatever the new metrics break |

A5 is a source-scanning test. It is the only kind that can hold "no view names a
font" as a rule rather than as a habit.

### Then look at it

Run the review harness over Today resting, the dressing session, Closet and
Memory, light and dark, into `docs/overnight/review/wave6/`. Mariam chose from a
description. If Fraunces does not survive the real screens, that is a **finding**
reported plainly, not a failure to hide.

---

## W6-B — image-led navigation for lookbooks and closet

### Journey

Someone opens their closet and sees their clothes, not a list of their clothes'
names. They can still read the availability sentence, and the sample closet —
which has **no photographs at all** — still looks deliberate rather than broken.

### Design constraints, from `ui-direction.md`

- Not a generic flat-card grid. Garments are real objects on paper: soft shadow,
  restrained motion, the ground showing through.
- The placeholder is **half the design**, because most first runs are the sample
  closet. A piece with no photograph shows its own colour swatches as the image
  — the closet already extracts `GarmentColor`s — so an unphotographed piece is
  a coloured paper chip with its name, never a grey box with a camera glyph.
- A sample piece must still say it is not yours. That constraint does not
  weaken because the row became a tile.
- The person chooses: a `pieces`/`photos` toggle, remembered per screen. A text
  row is better when you are scanning availability; a photograph is better when
  you are choosing. Neither is a downgrade of the other.

### TDD milestones

| # | RED test | GREEN |
| --- | --- | --- |
| B1 | `ClosetBrowsingTests` — a piece with no image resolves to a swatch placeholder carrying its colours; a piece with images resolves to its front image | `ClosetTileArt` in `Features/Closet/` |
| B2 | `ClosetBrowsingTests` — every tile's accessibility sentence still names the piece, its category, its availability, and (for a sample) that it is not yours | tile accessibility |
| B3 | `DynamicTypeLayoutTests` — the gallery layout fits 402pt at AX5 and grows taller, not wider | adaptive column count |
| B4 | `CopyStyleTests` — the new toggle's words are lowercase | copy |
| B5 | Lookbook: a lookbook with no references shows an honest empty state, not an empty `List` section | `LookbookView` rebuild onto Lumii components |

### Honest scope note

`LookbookView` is still a stock SwiftUI `List` with `.font(.caption)` — the last
screen that never got the Wave 3 design-system pass. W6-B is where it gets one,
because "image-led lookbooks" on top of a stock list would be building on sand.

---

## W6-C — stage 2 of the roadmap

Two halves. `PersonalStyleSystem` and `SessionContext` **already exist** in
`Domain/` from Wave 1 and are already read by the recommendation engine; what is
missing is that nobody can edit them and nothing surfaces them.

1. **Editable personal style system** — directions with priorities, occasion
   modes, fit rules, palette, formulas — in Settings, persisted, with the user's
   own wording preserved verbatim.
2. **Session overrides** — "not today", "nothing tight", for this session only,
   expiring on their own, promotable to a preference *only* with explicit
   confirmation (`PromotedPreference` already has no public initialiser; do not
   route around it).
3. **Outfit failure pre-mortem** — sitting, movement, coverage, weather,
   support, duration, each with an honest `unknown`. Pure `Domain/`.

### TDD milestones

| # | RED test | GREEN |
| --- | --- | --- |
| C1 | `OutfitPreMortemTests` — each check returns `unknown` rather than inventing a claim when the closet does not carry the fact | `OutfitPreMortem` in `Domain/` |
| C2 | `OutfitPreMortemTests` — a known risk is phrased as a risk with its reason, never as a certainty | phrasing |
| C3 | `StyleSystemEditingTests` — editing a direction preserves the user's wording verbatim and never writes a derived tag over it | the editor model |
| C4 | `StyleSystemEditingTests` — an override expires on its own and is never promoted without an explicit confirmation | override plumbing |
| C5 | persistence round-trip for the style system | repository |

---

## W6-D — weather behind a fixture provider

`WeatherProviding` protocol in `Domain/` + `FixtureWeatherProvider`. Day-long
reasoning: a timeline, the transitions that matter (it turns cold at 6pm), and
what to bring. Live provider **parked** — WeatherKit needs a paid entitlement,
and a paid dependency is Mariam's decision.

| # | RED test | GREEN |
| --- | --- | --- |
| D1 | `WeatherReasoningTests` — a day that changes produces a transition and a what-to-bring line; a flat day produces neither | the reasoner |
| D2 | `WeatherReasoningTests` — with no provider, every dressing feature still works and says the weather is unknown | the deterministic fallback |

---

## W6-E — privacy sweep as a standing gate item

Repeat the exact Wave 5 greps, record the output, and write them down as a
checklist so the next wave repeats them rather than re-deriving them.

---

## Commit plan

One commit per milestone group, each with a green suite behind it:

1. `feat(type): register Fraunces and Nunito, and route every face through LumiiTypography`
2. `docs: replace the one-rounded-family rule with the two-face system`
3. `feat(closet): browse the closet by photograph, with an honest placeholder`
4. `feat(lookbook): rebuild lookbooks on the Lumii design system`
5. `feat(domain): outfit failure pre-mortem with honest unknowns`
6. `feat(style): make the personal style system editable, with session overrides`
7. `feat(weather): day-long reasoning behind a fixture provider`
8. `docs: close Wave 6 — handoff, queue, and the next-session prompt`

Push to the personal origin. **Do not merge to `main`.**

## Stopping rule

If context or quota runs short, stop at the last commit whose gate passed. A
compiling tree with fewer features beats a broken tree with more. Whatever is
not reached is reported as not reached, with the reason.
