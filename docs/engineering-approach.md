# Engineering approach

## Purpose

Lumii should move quickly without hard-coding a product-shaped demo into a fragile app. Engineering choices must preserve the product’s privacy, cross-platform, visual, and AI ambitions while starting with free, testable options.

## Free-first selection rule

Prefer, in this order:

1. A local platform capability or open-source library that meets the requirement.
2. A credible free tier that can be swapped out cleanly.
3. A paid service only after its need, cost, privacy impact, and exit path are documented and explicitly approved.

Free does not mean unexamined. A tool must be evaluated against a concrete Lumii workload before it becomes a dependency.

## Benchmark gate

For each material decision—client framework, storage/sync, image processing, vision model, LLM, search, weather, product ingestion, or notification system—record:

- The exact user flow and success criterion being tested.
- Realistic candidate options and why each is plausible.
- Test hardware/platforms and reproducible setup.
- Quality/accuracy, latency, offline behavior, battery/thermal impact where relevant, privacy/data path, maintenance burden, accessibility/platform fit, and free-tier or licensing limits.
- A measured result, known limitations, and a reversible recommendation.

Benchmarks must not claim that generated imagery guarantees garment fit or that an AI output is a verified body measurement. Product-specific acceptance tests matter more than generic benchmark leaderboards.

## Build strategy

Build one complete, demonstrable vertical slice before broad feature expansion:

1. A polished request-led real closet-capture flow that turns a user’s actual photo into an editable item card and asks only for the next role needed for the user’s first outfit request, alongside a fictional sample person/closet and configurable appearance setting.
2. Taste discovery, optional personal setup, and the editable profile/avatar reveal.
3. Today recommendation with weather explanation, followed by a visually satisfying dressing session.
4. Saving the outfit, a lightweight feedback loop, and basic lookbook/search paths.

Everything else remains designed in the product docs but is introduced after the slice works. Shopping, advanced try-on, and trip packing can be added as independently testable slices rather than bolted onto an unverified core.

## Current client-foundation decision

Lumii's first executable slice is a native SwiftUI iPhone/iPad app, because the local Xcode/iOS Simulator toolchain is available and gives the project an immediate, testable phone canvas. This is an implementation bridge, not a final cross-platform choice: it does **not** satisfy Android on its own.

The business rules and test fixtures for the early slice must remain framework-neutral and portable. Flutter is still the leading cross-platform candidate to benchmark for iPhone, iPad, Mac, and Android; its local installation is presently blocked by a network/DNS failure while resolving Homebrew's Flutter download. When network access is available, benchmark Flutter against the same first-slice behavior and visual requirements before committing to the long-term client architecture. No personal or sensitive user data is involved in this bridge.

The current iOS 26 Simulator can present an iPhone scene as a resizable floating window. Lumii must adapt its layouts to the scene size rather than depend on the deprecated `UIRequiresFullScreen` compatibility key. Visual verification records the simulator scene context alongside phone, iPad, and Mac checks.

## UI quality is a first-slice requirement

The first real capture-to-styling flow must be visually polished, not merely functional. Its acceptance criteria include a coherent type, spacing, color, and motion system; high-quality capture/review states; intentional empty/loading/error states; accessible contrast and touch targets; light/dark/system and accent-color behavior; and a calm, responsive feel at phone size. UI quality should be assessed with rendered simulator screenshots and interaction testing alongside functional checks, before the slice is accepted.

## Verified agent delivery

Once the user approves a build scope, work should be broken into bounded agent-sized tasks with explicit acceptance criteria, automated checks, and visible artifacts. Agents may diagnose and repair failures within their assigned scope, but they must not silently broaden the product, introduce paid services, change privacy boundaries, deploy, merge, or make external purchases without user approval. A failed check should produce evidence and a constrained retry/fallback plan rather than indefinite autonomous changes.

## Next engineering decisions

1. First vertical-slice UX and screen inventory for an iPhone simulator.
2. Run the cross-platform client framework benchmark, preserving later iPad, Mac, and Android support, when Flutter can be installed locally.
4. Local data model, encrypted storage, sync boundary, and export design.
5. Free-first weather/calendar/search/AI prototype benchmark.
6. Privacy and threat-model review before handling personal photos or intimate-fit data.
