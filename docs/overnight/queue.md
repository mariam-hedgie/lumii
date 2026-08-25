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
| W3-A | Today home + dressing session rebuilt on the design system, per `first-screen-flow.md` | `Lumii/Features/Today/` | TODO |
| W3-B | Request-led garment capture with photos, review card, editable derived fields, validation and error states | `Lumii/Features/Closet/` | TODO |
| W3-C | Quick strip → Swap tray → immediate preview → Keep/Undo state machine (closes the standing RED test) | `Lumii/Features/Today/` | TODO |
| W3-D | Lookbooks + reference-to-look clipboard: whole-formula and single-piece paste with source-aware mapping, Keep/Undo | `Lumii/Features/Lookbook/` | TODO |
| W3-E | Universal search (literal filters + natural-language with visible editable constraints) and Settings (appearance, accent, data, export) | `Lumii/Features/Search/`, `Lumii/Features/Settings/` | TODO |

## Wave 4 — reality awareness

| ID | Task | Directory | Status |
|---|---|---|---|
| W4-A | Day-long weather reasoning behind `WeatherProviding` with a deterministic fixture provider; timeline logic, transitions, what-to-bring. Live provider parked. | `Lumii/Domain/`, `Lumii/Features/Today/` | TODO |
| W4-B | Wear feedback loop with explicit learning permission; contextual, scoped preference memory | `Lumii/Domain/`, `Lumii/Features/Today/` | TODO |
| W4-C | Editable personal style system: multiple active directions, priorities, occasion modes, style arc, session overrides | `Lumii/Domain/`, `Lumii/Features/Settings/` | TODO |
| W4-D | Outfit failure pre-mortem: sitting, movement, coverage, weather, support, duration checks with honest unknowns | `Lumii/Domain/` | TODO |

## Wave 5 — acceptance

| ID | Task | Status |
|---|---|---|
| W5-A | Full unit + UI suite green; coverage recorded | TODO |
| W5-B | Simulator screenshots: resting home, composer, first outfit, quick strip, swap preview, capture review, lookbook paste, save, feedback — light and dark | TODO |
| W5-C | Accessibility pass: VoiceOver labels, Dynamic Type, contrast, touch targets | TODO |
| W5-D | Privacy/security sweep: fixtures, logs, secrets, network symbols, sensitive fields | TODO |
| W5-E | Update `current-build-status.md`, `delivery-roadmap.md`, `product-decisions.md` with what is now real vs parked | TODO |
| W5-F | Morning report for the user | TODO |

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
| W1-A | W3-A | `LumiiApp.swift` must apply `.lumiiTheme(controller)` at the root. It currently hardcodes `.preferredColorScheme(nil)`, its own gradient, `Color.black` and `.white`, so the stored appearance/accent preference is **not** applied app-wide yet. |
| W1-A | W3-E | Route to `DesignSystemGallery()` from Settings so the system is reviewable in-app. |
| W1-A | W2-B / W3-B | `UncertaintyLabel` defines presentation-level `LumiiConfidence` / `LumiiClaimSource` separate from Domain's provenance types (deliberate, to avoid colliding with in-flight Domain work). Needs a small mapping at the view boundary once Domain settles. |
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
