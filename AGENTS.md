# Lumii agent instructions

Before proposing, designing, implementing, or reviewing product work, read:

1. `docs/README.md`
2. `docs/product-vision.md`
3. `docs/product-decisions.md`
4. `docs/competitive-audit.md` when the work concerns a feature already offered by another wardrobe, styling, shopping, or virtual try-on product.

5. `docs/product-direction-social.md` — **where Lumii is going.** Confirmed
   2026-08-26: Lumii becomes a social platform where people can look at other
   people's outfits and closets. The individual product stays free; **$0.99/year**
   buys sharing. Target: a million downloads plus subscriptions, plus advertising
   Lumii to get there. Tailor product work toward that end state.

   Read it before any work touching sharing, accounts, payments, or the network.
   It also records what the decision collides with — Lumii is currently offline
   and account-free by construction — and the boundary questions Mariam has not
   yet answered. Do not resolve those by softening the privacy non-negotiables;
   that is her call, not an agent's.

These documents define the product intent and are authoritative unless the user explicitly changes them. Keep the product grounded in real-life dressing, user control, privacy, and explainable recommendations. Do not quietly reduce the product to a static closet catalog, generic outfit generator, or shopping feed.

When a new decision changes scope, principles, or a planned capability, update the relevant document in the same change. Distinguish confirmed decisions from open questions and assumptions.

## Wave planning and handoff

Before starting every new Lumii wave or other substantial product increment,
create a written plan in `docs/overnight/` (or update the active handoff) that
states: the verified base branch/commit, user journeys and acceptance criteria,
privacy and out-of-scope boundaries, TDD milestones with their intended tests,
and the commit/push plan. At the end of the wave, update that same note with
the exact commits, validation commands/results, unresolved gaps, and the next
safe step. Never begin a subsequent wave from an undocumented or unverified
state.
