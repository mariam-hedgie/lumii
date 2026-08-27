# Parked: Android / Flutter

**Decision needed from Mariam.** This one has a real technical tension in it
and should not be decided by default.

## The tension

`docs/product-decisions.md` records Android as a **required platform**. The
build charter records the client as **native SwiftUI**, with domain logic kept
framework-neutral so a port stays possible.

Both are being honoured — `Lumii/Domain/` imports only `Foundation` and is
genuinely portable — but the intelligence is not, and cannot be:

| Capability | Framework | Portable? |
|---|---|---|
| Language understanding | `FoundationModels` (`SystemLanguageModel`) | **No.** Apple-only. |
| Garment segmentation, colour | `Vision`, `CoreImage` | **No.** Apple-only. |
| Outfit engine, closet graph, provenance | Pure Swift | Yes |
| Design system, all UI | SwiftUI | No |

So a port is not "recompile the domain". Android needs its own language model
and its own vision pipeline, and they will behave differently — which means the
*recommendations will differ between platforms*, and the honesty guarantees
(confidence, provenance, "unknown" as a valid answer) have to be re-earned on a
different model with different failure modes.

## What was observed this session that matters here

The on-device Apple model **invents constraints** — it claimed a user was
"running hot" and that the weather was "hot" from a sentence mentioning rain.
Lumii now gates every model claim against the user's actual words
(`ModelClaimCorroboration`). That gate is pure Swift and portable; the model
behind it is not. Whatever Android uses will need the same gate, and will
likely need it *more*.

The deterministic lexicon parser is fully portable and is currently carrying
the product. That is the strongest argument that a port is feasible: the
floor is portable even though the ceiling is not.

## The options

| Option | What it means |
|---|---|
| **A. iOS-first, port later** (recommended) | Finish and prove the product on one platform. The Domain layer stays clean. Revisit once the daily loop is real. |
| **B. Flutter now** | One UI codebase, but the intelligence still needs two native implementations behind platform channels, *and* the warm-editorial design system is rebuilt from scratch. Highest cost, lowest current payoff. |
| **C. Kotlin Multiplatform for Domain** | The honest middle: share the outfit engine and provenance rules, write two UIs and two intelligence layers. Requires the Domain layer be rewritten in Kotlin or exposed through a bridge. |

**Recommendation:** A. Nothing being built now forecloses B or C — that is what
the one-way dependency rule is for — and the product question ("is the daily
loop actually good?") has to be answered before the platform question is worth
paying for.
