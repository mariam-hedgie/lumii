# Product direction — Lumii as a social platform

**Status: confirmed direction, 2026-08-26, from Mariam. Not built. Not started.**

This document is the single place the social direction is written down. Every
other doc points here rather than restating it, so there is one version of it.

---

## The decision

Lumii becomes a place where people can look at **other people's outfits and
closets**, not only their own.

**Pricing:**

- **Free** for the individual product — your closet, your looks, your dressing
  sessions, everything Lumii does today.
- **$0.99 / year** to share: to publish your outfits or closet, and to be part
  of the social side. Deliberately "super super cheap".

**The goal it is tailored to:** one million downloads plus subscriptions.

**Consequence Mariam named:** reaching that means **advertising Lumii**, which
is a marketing workstream, not only a product one.

---

## What this changes, stated plainly

This is a genuine change of product category, not an added screen. Lumii today
is defined — in `CLAUDE.md`, `AGENTS.md`, and `docs/product-decisions.md` — as
**private, local-first, and offline by construction**:

> No network calls. No cloud AI. No accounts, sync, or backends. No analytics or
> telemetry. Everything on-device.

A social platform needs, at minimum: accounts, a backend, a network, a content
store, a moderation path, and a payments integration. **Every one of those is
currently a hard "no" in the non-negotiables.**

That contradiction is recorded here rather than resolved unilaterally. The
non-negotiables have **not** been softened in `CLAUDE.md` — softening a stated
privacy guarantee is not a change an agent should make on its own, and doing it
quietly is exactly how a privacy promise dies. See "The boundary question"
below: it needs Mariam's answer before any of this is built.

---

## The boundary question — needs Mariam's decision

The local product and the social product can coexist, but only if the seam
between them is decided *before* it is built, not discovered afterwards.

1. **Is "local-first" still a promise for the free tier?** The strongest version:
   a person who never pays the $0.99 never has an account, never has data leave
   the device, and Lumii still works completely. That keeps today's guarantee
   intact and makes the paid tier a genuine, separate opt-in. Recommended, and
   it is also the honest reading of "free for individual".
2. **What can be shared, exactly?** An outfit is a set of garments with names,
   notes, and photographs. A closet is the whole wardrobe. Sharing a closet
   shares far more about a person than sharing one look. These should be
   separate consent decisions, not one switch.
3. **What can never be shared?** The current privacy floor names body/face/pose
   imagery, measurements, weight, and intimate-fit data. The strong default is
   that these remain unshareable **by construction** — not a setting that can be
   toggled on, but a type that has no path to the network.
4. **Whose data trains what?** `DerivedProvenance` has no `userConfirmed` case
   and `LearnableFeedback.init?` structurally enforces consent. Shared content
   must not become a back door around either.
5. **Moderation and safety.** A feed of people's bodies and clothes attracts
   harassment, unwanted sexualisation, and scraping. This needs a reporting
   path, a blocking model, and a policy on minors **before** launch, not after.
   `docs/product-decisions.md` already commits Lumii to never sexualising the
   user; a social surface makes that a moderation obligation as well as a
   generation one.
6. **What does the $0.99 actually buy?** Publishing? Viewing others? Both? If
   viewing is free and publishing is paid, the feed is fed by 1% of users. If
   viewing is paid, growth to a million downloads is much harder. This is the
   central business-model question and it changes the product design.
7. **Backend choice.** `product-decisions.md` already records Supabase as the
   approved *direction* for accounts and sync, gated on "no production project,
   real customer data, or secret until the setup step is explicitly available".
   The social platform is what would trigger that gate.
8. **Ads.** Mariam named advertising as necessary for reach. Note the distinction
   the docs already draw: *advertising Lumii to acquire users* is marketing and
   is unrelated to the standing ban on **in-app** analytics/telemetry and on
   shopping content inserted without notice. Those bans should survive. If ads
   were ever to run *inside* Lumii, that is a separate decision and a much
   bigger one.

---

## What it does not change

The product thesis is unchanged and should stay unchanged: Lumii models the
relationship between a person, their body, their clothes, their life, and their
taste. A social layer is a **distribution and delight** mechanism on top of
that. It must not turn Lumii into an endless feed, a shopping surface, or a
place where people are ranked. The existing prohibitions still apply:

- no points, streaks, confetti, or collectible mechanics;
- no beauty scores, body judgements, or ranking of people;
- no manufactured familiarity;
- no generated nudity or erotic posing, and no sharing default that could
  produce one.

A feed makes each of these *easier* to violate, so they matter more, not less.

---

## Sequencing — the honest version

Nothing here is buildable on the current architecture without the backend gate
opening first. The order that keeps the product safe:

1. Mariam answers the boundary questions above, especially #1 and #6.
2. A written privacy and moderation model, before any schema.
3. The account/sync benchmark that `product-decisions.md` already approved in
   principle (Supabase vs. alternatives), against a defined Lumii task.
4. Sharing one **outfit**, with explicit per-item consent, as the first slice.
   Closet sharing is a later, larger consent decision.
5. Payments, then the social surface, then moderation tooling — in that order,
   because a shipped feed without moderation tooling is unfixable in a hurry.

`Domain/` stays portable and imports only Foundation. Android is still a
required platform, and a social product makes that more pressing, not less.
