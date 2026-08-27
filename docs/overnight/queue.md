# Overnight work queue

Status: `TODO` | `RUNNING` | `DONE` | `BLOCKED` | `PARKED`
The coordinator loop owns this file. Agents do not edit it.

Verification gate between every wave: `xcodebuild build`, full unit suite, full
UI suite, then a commit. A wave is not `DONE` until its gate passes.

---

## Wave 1 — foundations (parallel, disjoint directories)

| ID | Task | Directory | Status |
|---|---|---|---|
| W1-A | Warm-editorial design system: colour/type/spacing/motion/elevation tokens, light+dark+system, user accent colour, Dynamic Type, contrast-checked | `Lumii/DesignSystem/` | DONE |
| W1-B | Domain model: closet graph with roles/provenance/confidence, outfit dependency graph, style request with extracted editable constraints, feedback, reference, lookbook, availability | `Lumii/Domain/` | DONE |
| W1-C | Learning write-ups on CV, NLP and design as actually implemented here | `docs/learning/` | MOVED to Wave 5 (documents real code) |

## Wave 2 — intelligence (parallel, disjoint)

| ID | Task | Directory | Status |
|---|---|---|---|
| W2-A | `StyleIntelligence`: FoundationModels parser turning a compound request into editable constraints + a deterministic fallback parser. Never writes permanent preferences. | `Lumii/Intelligence/` | DONE |
| W2-B | Garment vision: subject segmentation, background cleanup, dominant-colour extraction, attribute proposals with confidence, capture-quality signals. Proposals only, never asserted fact. | `Lumii/Vision/` | DONE |
| W2-C | Recommendation engine v2: scored complete-outfit selection over the dependency graph, honouring availability, warmth/layering, constraints, session overrides; emits reasons and caveats | `Lumii/Domain/Recommendation/` | DONE |

## Wave 3 — the daily loop (UI)

| ID | Task | Directory | Status |
|---|---|---|---|
| W3-A | Today home + dressing session rebuilt on the design system, per `first-screen-flow.md` | `Lumii/Features/Today/` | DONE |
| W3-B | Request-led garment capture with photos, review card, editable derived fields, validation and error states | `Lumii/Features/Closet/` | DONE |
| W3-C | Quick strip → Swap tray → immediate preview → Keep/Undo state machine (closes the standing RED test) | `Lumii/Features/Today/` | DONE (folded into W3-A — same state machine) |
| W3-D | Lookbooks + reference-to-look clipboard: whole-formula and single-piece paste with source-aware mapping, Keep/Undo | `Lumii/Features/Lookbook/`, `Lumii/Features/Today/` | DONE — saved text references mirror into Today; paste is preview-only until the person chooses Keep, with Undo available. |
| W3-E | Universal search (literal filters + natural-language with visible editable constraints) and Settings (appearance, accent, data, export) | `Lumii/Features/Search/`, `Lumii/Features/Settings/` | DONE — Search, appearance, accent, sample data, and explicit local JSON export are wired. |

## Wave 4 — reality awareness

| ID | Task | Directory | Status |
|---|---|---|---|
| W4-A | Day-long weather reasoning behind `WeatherProviding` with a deterministic fixture provider; timeline logic, transitions, what-to-bring. Live provider parked. | `Lumii/Domain/`, `Lumii/Features/Today/` | TODO |
| W4-B | Wear feedback loop with explicit learning permission; contextual, scoped preference memory | `Lumii/Domain/`, `Lumii/Features/Today/` | TODO |
| W4-C | Editable personal style system: multiple active directions, priorities, occasion modes, style arc, session overrides | `Lumii/Domain/`, `Lumii/Features/Settings/` | TODO |
| W4-D | Outfit failure pre-mortem: sitting, movement, coverage, weather, support, duration checks with honest unknowns | `Lumii/Domain/` | TODO |

## Wave 5 — acceptance — DONE 2026-08-26

Full record in `docs/overnight/handoff-2026-08-26-1800.md`.

| ID | Task | Status |
|---|---|---|
| W5-A | Full unit + UI suite green; coverage recorded | DONE — 429 unit / 8 UI, 0 failures; 60.37% app coverage |
| W5-B | Simulator screenshots, light and dark | DONE — 27 in `docs/overnight/review/wave5/` (light, dark, AX5) |
| W5-C | Accessibility pass: VoiceOver, Dynamic Type, contrast, touch targets | DONE — 8 defects found and fixed |
| W5-D | Privacy/security sweep | DONE — all clean, itemised in the handoff |
| W5-E | Refresh `current-build-status.md`, `delivery-roadmap.md`, `product-decisions.md` | DONE — rewritten with measured numbers |
| W5-F | Morning report | DONE — the 18:00 handoff |

Also closed inside Wave 5, having been proposed for Wave 6:

| Was | Task | Status |
|---|---|---|
| W6-B | AX5 dock coverage gap | DONE — the earlier "trait does not propagate" diagnosis was wrong; see the handoff |
| W6-C | Dark-mode closet search field | DONE — `LumiiSearchField`; it failed a Wave 5 acceptance criterion so it belonged here |

## Wave 6 — DONE 2026-08-26

Planned in `docs/overnight/wave6-plan.md`; full record in
`docs/overnight/handoff-2026-08-26-2300.md`.

| ID | Task | Status |
|---|---|---|
| W6-A | **Typeface: Fraunces + Nunito.** DONE — five static cuts in `Lumii/DesignSystem/Fonts/`, registered at launch with `CTFontManagerRegisterGraphicsFont`, `LumiiTypography` the only file that resolves a face, source lint holding it. `CLAUDE.md`, `ui-direction.md`, `product-decisions.md` updated. Screenshots in `docs/overnight/review/wave6/`. Two defects found and fixed: the AX5 quick strip at 751.7pt against a 714pt budget, and the nav bar still speaking San Francisco. `1468a18` |
| W6-B | **Image-led navigation.** DONE — and the premise needed correcting first: no piece in Lumii had ever carried a photograph. `LocalMediaStore` with separate garment and reference directories, capture files the photo, removal deletes it. `ClosetTileArt` + `ClosetGallery`, one column at AX5. Lookbooks rebuilt off the stock `List`. `defe85c` |
| W6-C | **Stage 2.** DONE — `OutfitPreMortem` (six concerns, honest unknowns) in `dbd7f2f`; `StyleSystemEditor` + `StyleSystemView` + persistence + session overrides in `29a93d0`. |
| W6-D | **Weather behind a fixture.** DONE — `WeatherProviding`, `FixtureWeatherProvider`, `DayWeatherReasoner`. Live weather still parked. `dbd7f2f` |
| W6-E | **Privacy sweep as a standing gate item.** DONE — `LumiiTests/PrivacyBoundaryTests.swift`, 13 tests, watched catching a planted violation. `dbd7f2f` |

### Superseded — the original Wave 6 proposal

| ID | Task | Status |
|---|---|---|
| W6-A | **Typeface: Fraunces (display) + Nunito (text).** Chosen by Mariam 2026-08-26 — SF Rounded reads anonymous. Both OFL. Register at runtime with `CTFontManagerRegisterGraphicsFont`: the project generates its Info.plist so `UIAppFonts` is not available, and `project.pbxproj` must not be hand-edited. Route everything through `LumiiTypography`; use `Font.custom(_:size:relativeTo:)` so Dynamic Type survives; fall back to `.system(design: .rounded)` if registration fails. Supersedes the "one rounded type family at every size" rule — update `CLAUDE.md` and `ui-direction.md` in the same change. Then screenshot it: she chose from a description, not from seeing it. | TODO |
| W6-B | **Image-led navigation for lookbooks and closet.** Requested by Mariam 2026-08-26. Browse by garment photograph rather than a row of text. Captured pieces already carry `images`; the fictional sample closet carries none, so the placeholder state is half the design, not an afterthought. Must not become a generic flat-card grid — see `ui-direction.md`. Also groundwork the social layer needs: you cannot show someone else's closet until your own is worth looking at. | TODO |
| W6-C | **Stage 2 of the roadmap:** editable personal style system (was W4-C), session overrides, and the outfit failure pre-mortem (was W4-D). | TODO |
| W6-D | **Weather** (was W4-A) behind `WeatherProviding` with a deterministic fixture provider. Live weather stays parked — WeatherKit needs a paid entitlement. | TODO |
| W6-E | Re-run the privacy sweep as a standing gate item each wave, not a one-off. | TODO |

## Parked (needs a user gate)

Live weather · calendar · location · accounts/Supabase/sync · retailer ingestion
and shopping evidence · personal-photo try-on and body model · Android/Flutter ·
iPad/Mac layouts · release infrastructure.

Each gets a decision brief in `docs/overnight/parked/`.

---

## Integration debts

Raised by a completed agent, owed by a later wave. Do not drop these.

| From | Owed by | Debt |
|---|---|---|
| W1-A | W3-A | `LumiiApp.swift` must apply `.lumiiTheme(controller)` at the root. **Coordinator owns this** — the root is rewired at the Wave 3 gate, against `LumiiAppModel.theme`. |
| W1-A | W3-E | Route to `DesignSystemGallery()` from Settings so the system is reviewable in-app. |
| W1-A | W2-B / W3-B | `UncertaintyLabel` defines presentation-level `LumiiConfidence` / `LumiiClaimSource` separate from Domain's provenance types. Assigned to W3-B: map at the view boundary. Domain has settled and now includes `AttributeProvenance.textInferred`. |
| W1-A | W5-C | Unverified by observation: AX5 Dynamic Type sizes, VoiceOver pass, Reduce Motion visual check. Written and unit-tested, not seen. |
| W1-A | W5-A | Only 4 test classes were run by the agent, not the full suite. The wave gate must run everything. |

---

## Run interruption — 2026-08-24 23:25

All three Wave 2 agents were terminated mid-write by a session usage limit
that resets at **03:10 America/Los_Angeles**. They had finished reading and
had begun writing.

**State left behind, deliberately:**

- `main` builds clean and its full unit suite passes. Wave 1 is committed.
- The partial Wave 2 work is preserved on branch **`wip/wave-2-partial`**
  (7 files: colour science, colour clustering, colour naming, garment
  construction, and four Intelligence files). That branch **does not build** —
  `StyleIntelligence.swift` references `FollowUpUnderstanding` and
  `LookContext`, which were never written.
- The partial work was kept OFF `main` because synchronized folders
  auto-include every file in the target, so a half-written file breaks the
  whole build.

**On resume:** relaunch W2-A, W2-B and W2-C, pointing each at its files on
`wip/wave-2-partial` as a starting point rather than restarting from nothing.
Cherry-pick or merge the finished result back to `main` only once it builds.

---

## Session end — 2026-08-25 14:48

Waves 1 and 2 are **DONE** and committed. `main` is green: 336 unit tests, 0 failures.
The 2 UI failures remain the standing RED test that W3-C closes.

Next session starts at **Wave 3 (W3-A)**. Full context, findings, and the parked list
are in `docs/overnight/handoff-2026-08-25-1448.md`.


---

## Wave 3 dispatch — 2026-08-25 15:10

Coordinator-owned groundwork landed first, so the four agents could run in
parallel without fighting over the root:

- `c54b9c2` — `DerivedProvenance.textInferred`. Constraints read out of a typed
  sentence were pinned to `.unknown`, whose explanation reads "not known yet"
  about something Lumii had just read. Closes the open question the Wave 2
  handoff raised. 338 unit tests, 0 failures.
- `00af619` — `Lumii/Features/AppShell/`: `LumiiAppModel` (one writer for the
  closet, the theme controller, the storage and language seams),
  `LumiiDestination`, and `LumiiSampleCloset` with stable IDs so a sample piece
  is always distinguishable from a personal one.

Four agents dispatched on disjoint directories. W3-C was folded into W3-A
because both own `Lumii/Features/Today/` and both are the same state machine;
splitting them would have had two agents design the same thing twice.

The coordinator rewires `LumiiApp.swift` at the gate — no agent touches the
root, so the four can land independently.

---

## Wave 4 review — 2026-08-26 11:30

Independent review of `8a69c9f` plus the repairs it turned up. Full record in
`docs/overnight/handoff-2026-08-26-1130.md`.

**The Wave 4 gate did not reproduce.** The handoff claims 390 unit tests, 0
failures; re-running the same command gave 390 executed with **2 failures** in
`OnDeviceModelObservationTests` (the simulator reports the on-device model
available while its model catalog is empty). Those two now skip honestly.

**A Wave 3 assertion had been deleted rather than fixed** — `c394ef8` removed the
"Sample closet ready" check and edited `navigationBars["closet"]` to match the
code. The assertion was right; the tap was landing during the sheet's
presentation animation. Restored, with a hittability wait.

Also repaired: inflating wear counts, a fabricated `comfortAtStart`, favourite
and season taps discarded on Close, an arbitrary reflection shown in Memory,
five closet writes per recorded wear, a non-deterministic closet sort that
treated "never worn" as "worn long ago", a misleading `-resetLumii...` launch
argument, and raw colours bypassing the design tokens in Settings.

**Lowercase interface language confirmed and enforced** across ~600 literals in 55
files under `Lumii/`, with `LumiiTests/CopyStyleTests.swift` as the guard.

Current gate on iPhone 17 Pro: **405 unit tests, 0 failures, 2 skipped;
5 UI tests, 0 failures; `git diff --check` clean.**

Eight open items are listed at the end of the handoff. None are started.

---

## Open items closed + accent palette — 2026-08-26 15:00

Full record in `docs/overnight/handoff-2026-08-26-1500.md`, which supersedes the
11:30 handoff.

All eight open items from that handoff are closed: dead `ClosetCaptureView`
deleted, Settings moved onto the Lumii ground, Memory given one name, export
surfaced out of `privacy → advanced` into its own `your data` section, the
reflection form rebuilt on Lumii components with the detail folded away, the
"you're all set" filler removed, the sample closet no longer resurrected after a
person empties their closet, and an indeterminate capture frame now scores zero
instead of looking healthy.

**Accent palette warmed.** The single accent token was held to the *text* rule
(4.5:1) against every ground, which forced every accent to luminance 0.08–0.14 —
a "strawberry" that was really a dark crimson. Split into `accentFill` (a
surface, 3:1 per WCAG 1.4.11) and `accentInk` (text, 4.5:1), with espresso rather
than white on the fill. Fills are now ~2–3× lighter. No requirement was relaxed;
the audit gained a check. Six accents renamed with a `rawValue` migration.

Gate: **413 unit tests, 0 failures; 5 UI tests, 0 failures; `git diff --check`
clean.** Nothing committed — the working tree holds it all.

Standing Wave 5 debts are **unchanged and still open**: dark mode, AX5 Dynamic
Type, VoiceOver, and Reduce Motion have never been observed. A written plan for
that wave is in `docs/overnight/wave5-acceptance-plan.md`.


---

## Wave 5 complete — 2026-08-26 17:00

Full record in `docs/overnight/handoff-2026-08-26-1700.md`.

Wave 4's uncommitted tree was reviewed and committed first (`d82ebb1`,
`5ba12e8`) after reproducing its numbers exactly. Then four TDD milestones, RED
before GREEN, one commit each.

**The three standing debts from Wave 1 are closed.** Dark mode, AX5 Dynamic
Type, and VoiceOver had all been written, contrast-audited, and unit-tested, and
none had ever been looked at. Looking found real defects that four waves of
green tests did not:

- `LumiiChip` could not wrap at any type size, so at AX5 the closet screen asked
  for **714.7pt of width on a 402pt phone** and laid its search field out from
  x=-137. `LumiiFlowLayout` placed subviews at their unconstrained size, so
  anything too wide simply hung off the edge — in the component whose own doc
  comment says it exists to survive Dynamic Type.
- Four VoiceOver labels were capitalised beside lowercase visible copy, and the
  capture name field read its own test identifier aloud.
- The Reduce Motion test compared two `String(describing:)` values and asserted
  only that they differed. The contract is now inspectable and actually checked.
- **The swap tray was unusable at AX5** — every garment truncated to an ellipsis
  and rows drawn on top of one another — found only by screenshot, not by any
  test. Root cause: a bottom `safeAreaInset` compresses rather than clips.

Gate: **426 unit tests, 0 failures, 0 skipped; `git diff --check` clean;
`project.pbxproj` unmodified.**

**Open, deliberately:** the dark-mode search field (W6-C) and the AX5 dock test
gap (W6-B).

---

## Product direction change — 2026-08-26

**Lumii becomes a social platform.** People can look at other people's outfits
and closets. Individual use stays **free**; **$0.99/year** buys sharing. Target
is a million downloads plus subscriptions, plus advertising Lumii to get there.

Recorded in `docs/product-direction-social.md`, `CLAUDE.md`, `AGENTS.md`, and
`docs/product-decisions.md`. **Nothing is built.** It needs accounts, a backend,
and a network — all currently hard "no"s in the non-negotiables — so the seam
between the free local product and the paid social one has to be decided first.
The privacy non-negotiables were **not** softened to accommodate it; that is
Mariam's call. The open boundary questions are listed in the direction doc.


---

## Wave 5 complete — 2026-08-26 18:00

Full record in `docs/overnight/handoff-2026-08-26-1800.md`, which supersedes the
17:00 note and corrects two things it got wrong.

**The three debts standing since Wave 1 are closed.** Dark mode, AX5 Dynamic
Type and VoiceOver had all been written, contrast-audited and unit-tested, and
none had ever been looked at. Looking found eight defects that four waves of
green tests did not — the worst being a swap tray that at AX5 showed every
garment truncated to an ellipsis with its rows drawn on top of one another, in
the one place Lumii asks someone to choose between garments by name.

Also this session: `DesignSystemGallery` deleted as 710 lines of unreachable
code (coverage 55.46% → 60.37%), and **`docs/` and `CLAUDE.md` brought under
version control** — 34 documents that had existed on one laptop only while the
code sat safely in git.

Gate: **429 unit tests, 0 failures, 0 skipped; 8 UI tests, 1 skipped, 0
failures; 60.37% app coverage; `git diff --check` clean; `project.pbxproj`
unmodified.**

## Product direction — 2026-08-26

**Lumii becomes a social platform.** People can look at other people's outfits
and closets. Individual use stays **free**; **$0.99/year** buys sharing. Target
is a million downloads plus subscriptions, plus advertising Lumii to get there.

Recorded in `docs/product-direction-social.md`, `CLAUDE.md`, `AGENTS.md`,
`product-decisions.md`, and `delivery-roadmap.md` (new stage 4b, in a safe build
order). **Nothing is built.** It needs accounts, a backend and a network — all
hard "no"s in the current non-negotiables, which were deliberately *not*
softened. The two answers that change what gets built first: whether the free
tier stays fully local and account-free, and whether the $0.99 buys publishing,
viewing, or both.

---

## Wave 6 complete — 2026-08-26 23:00

Full record in `docs/overnight/handoff-2026-08-26-2300.md`. Planned first in
`docs/overnight/wave6-plan.md`, per `WAVE_WORKFLOW.md`.

**Lumii has a face.** Fraunces on display and title, Nunito on everything read,
five static cuts registered at launch, and `LumiiTypography` as the only file in
the app that resolves a face — held by a source lint, not by habit. It survived
the real screens; 22 screenshots in `docs/overnight/review/wave6/`.

**The closet can be browsed by photograph** — which first required noticing that
no piece in Lumii had ever *had* a photograph. `ClosetItemDraft.images` was never
written to, so capture read the colour off a photo and let the photo go. There is
now a garment media store, capture files the picture, and deleting a piece
deletes its files.

**Stage 2 landed**: the outfit failure pre-mortem, and an editable personal style
system with session overrides that expire by themselves. **Weather** reasons over
a whole day behind a fixture provider, with live weather still parked.

**The privacy sweep stopped being a ritual.** Wave 5 ran it as greps pasted into
a handoff; it is now 13 tests on every gate, watched catching a planted violation.

Gate: **529 unit tests, 0 failures, 0 skipped; 8 UI tests, 1 skipped, 0 failures;
59.06% app coverage; `git diff --check` clean; `project.pbxproj` unmodified.**

Coverage fell 1.3 points while gaining 100 tests — ~2,700 new lines, the largest
being a SwiftUI screen unit tests do not execute. Every reasoning layer held or
improved.

---

## Wave 7 — proposed

Needs a written plan in `docs/overnight/wave7-plan.md` before any code, per
`WAVE_WORKFLOW.md`.

The through-line: **Wave 6 built two complete reasoning features nobody can
see.** Wave 5's lesson was that written, tested, and unseen is not done.

| ID | Task | Status |
|---|---|---|
| W7-A | **Surface the pre-mortem in the dressing session.** `OutfitPreMortem` is complete and tested in `Domain/` with no view. Put `headline(_:)` on the look — one line, only when there is something worth knowing, never a warning on every outfit — with the full six concerns behind a tap. Unknowns must read as context, not as failures, and each must show its `whatWouldSettleIt`. Peak–end rule: this lands right beside the outfit reveal, so it must not turn the peak into a scolding. | TODO |
| W7-B | **Surface the day's weather.** `DayWeatherReasoner` produces a transition line and one thing to bring. Today at rest is deliberately almost empty (`ui-direction.md`), so this appears **only when material** — a day that does not change says nothing. Feed `DayPlan.withWeather(from:)` into the pre-mortem so the two agree. Needs a way for a person to say what the day is doing, since there is no live forecast and there must not be. | TODO |
| W7-C | **An AX5 and VoiceOver pass over everything Wave 6 added.** Four new screens' worth of surface — the closet gallery, the style system editor, the rebuilt lookbooks, the pre-mortem and weather from W7-A/B — none of it observed at an accessibility size. Wave 6 captured at `content_size large` only. Run the harness at AX5 in both appearances and look. Wave 5 found its worst defect this way and no test saw it. | TODO |
| W7-D | **Photograph a real garment end to end.** The media store, the capture wiring, and the gallery's photograph path are unit-tested but no actual photo has been through them on a device or simulator. Add one via the library picker, confirm it appears in the gallery, confirm deleting the piece removes the file. `GarmentImageIntake.fileExtension(for:)` is at 0% coverage for exactly this reason. | TODO |
| W7-E | **Decide and apply the wordmark's face.** Mariam's call: **lumii** currently sets in Nunito because the serif is confined to display and title. It is the one word that is the brand. One-line change either way; it needs the decision, not the work. | TODO |
| W7-F | **Close the `@AppStorage` leak in UI tests.** `-lumiiUseInMemoryStore` swaps the closet store but not `UserDefaults`, so `closet.browsing` persists between runs and the review harness is not reproducible from cold. A launch argument that promises a clean start should deliver one. | TODO |
| W7-G | Re-run the privacy sweep (now automatic) and record it; refresh `current-build-status.md` and `delivery-roadmap.md` with measured numbers. | TODO |
