# Overnight build charter

Every Lumii agent reads this file **and** `AGENTS.md` before touching code.
It is binding. Where it conflicts with a task prompt, this file wins.

## User decisions locked in for this run (2026-08-24)

| Decision | Choice |
|---|---|
| Language + vision intelligence | **All on-device Apple.** `FoundationModels` (`SystemLanguageModel`) for language; `Vision`/`CoreImage` for garments. Verified available on this machine. |
| Visual direction | **Warm editorial.** Ivory/bone grounds, deep ink text, dusty-terracotta accent, serif display + geometric sans. |
| Client framework | **Native SwiftUI.** No Flutter port this run. Domain logic stays framework-neutral and portable. |
| Scope | **Go as far as is genuinely buildable and verifiable locally**, in roadmap order. Park anything that needs a gate (below). |

## Hard boundaries — never cross without the user

These come from `product-decisions.md` and `slice-1-implementation-contract.md`.
Crossing one is a failed task, not a bonus.

1. **No network calls.** No cloud AI, no retailer requests, no analytics, no telemetry.
   On-device inference only. If a task seems to need the network, park it.
2. **No personal body/face/pose imagery, measurements, weight, or intimate-fit data**
   in code, fixtures, tests, or screenshots. Ordinary garment photos only.
3. **No accounts, auth, sync, backend, Supabase, or secrets.** No API keys anywhere.
4. **No paid services, no new paid dependencies, no purchases.**
5. **No third-party packages at all** without parking it as a decision first.
   Everything this run uses Apple frameworks and the standard library.
6. **No deploying, merging to a remote, or pushing.** Local commits only.
7. **No generated nudity or intimate anatomy.** Not applicable this run; the
   covered-representation boundary stays intact regardless.
8. **Never delete or rewrite the user's product docs' intent.** Update docs when a
   decision changes, and mark it as such.

## Quality bar — non-negotiable

- **The user's original wording is preserved.** Derived/inferred fields are stored
  separately from what the user typed, always with provenance and confidence.
  An inference is *never* written as user-confirmed fact.
- **Explainability.** Every recommendation carries the reason it was made, in
  plain language, traceable to a rule or a user-approved input.
- **Uncertainty is stated, not hidden.** "Unknown" is a valid, expected output.
- **Deterministic fallback everywhere.** If the on-device model is unavailable,
  slow, or returns something unparseable, the feature must still work through a
  deterministic path. The model is an enhancement, never a dependency.
- **Tests accompany code.** Domain logic gets unit tests. User journeys get UI tests.
  Do not lower an existing assertion to make a suite green.
- **Accessibility is part of done.** Screen-reader labels, Dynamic Type, 44pt touch
  targets, contrast in light and dark.
- **No placeholder slop.** No lorem ipsum, no "TODO: implement", no dead buttons
  wired to `{}`. If it is on screen, it works — or it is visibly and honestly
  marked as not yet available.

## Architecture

```text
Lumii/
  Domain/          Pure Swift. No SwiftUI, no UIKit, no Apple-only frameworks.
                   Closet graph, outfit dependency graph, style request,
                   preferences, feedback, references. This is the portable core
                   the docs require for a future Flutter/Android benchmark.
  Intelligence/    Language understanding. StyleIntelligence protocol with a
                   FoundationModels implementation AND a deterministic
                   implementation. Domain never imports this; this imports Domain.
  Vision/          Garment image processing: segmentation, background cleanup,
                   dominant-colour extraction, attribute proposals. Proposals only.
  Persistence/     Local repositories, file protection, migration.
  DesignSystem/    Tokens, type scale, spacing, motion, components. No feature code.
  Features/        Today, Closet, Lookbook, Search, Settings. SwiftUI only here.
```

Dependency rule, strictly one-directional:
`Features → Intelligence/Vision/Persistence/DesignSystem → Domain`.
`Domain` imports **only** `Foundation`. A domain file that imports SwiftUI is a bug.

## Working rules for agents

- **Stay inside your assigned directories.** If you need a change in someone
  else's directory, report it rather than editing it.
- **Build with your own DerivedData** to avoid clobbering a sibling agent:
  `xcodebuild -project Lumii.xcodeproj -scheme Lumii \
   -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
   -derivedDataPath /tmp/lumii-dd-<your-agent-name> build`
- **Do not run the full UI test suite** — it takes the shared simulator. The
  coordinator runs it between waves. Unit tests are fine.
- **Do not commit.** The coordinator commits after verifying a wave.
- **New files are picked up automatically** (the project uses synchronized
  folders). Never hand-edit `project.pbxproj`. If you think you need to, stop
  and report why.
- **Report honestly.** If you could not finish something, say so plainly and say
  what remains. A truthful partial result is worth far more than a claim that
  something works when it does not. Do not report a test as passing unless you
  ran it and saw it pass.

## Parked — needs a user gate, do not build

Write a short decision brief into `docs/overnight/parked/` instead of building:

- Live weather (WeatherKit needs a paid Apple Developer entitlement) — build
  against a `WeatherProviding` protocol with a deterministic fixture provider so
  the reasoning is real and testable, and park the live provider.
- Calendar and location access.
- Accounts, Supabase, sync, cross-device.
- Retailer ingestion, product parsing, price monitoring, shopping evidence.
- Personal-photo try-on, body model, measurements.
- Android / Flutter port, iPad and Mac layouts beyond size-class correctness.
- App Store / release infrastructure.
