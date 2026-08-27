# Product direction — Lumii as a social platform

**Status: confirmed direction, 2026-08-26, from Mariam. Not built. Not started.**

This document is the single place the social direction is written down. Every
other doc points here rather than restating it, so there is one version of it.

---

## The decision

Lumii becomes a place where people can look at **other people's outfits and
closets**, not only their own.

**Tiers — settled 2026-08-26, second pass:**

- **Free, with an account.** Everyone signs up. They get their own closet,
  their own looks and lookbooks, dressing sessions — the whole personal product.
  An account is how they use it, not an upsell.
- **$0.99 / year — the social tier.** It buys **both halves** of social:
  **publishing** your outfits and closet, **and viewing** other people's.
  Without it a person has a complete personal Lumii and no feed at all.
  Deliberately "super super cheap".

**Also confirmed as part of the social product:**

- **"shop this look" / "find a similar look"** — from an outfit you are looking
  at, whether yours or someone else's.
- **Search by general size, gender, and age** — so what you see is relevant to
  a body like yours. This is the honest problem it solves: clothes look
  different on different people, and a feed that ignores that is decorative
  rather than useful.

**The goal it is tailored to:** one million downloads plus subscriptions.

**Consequence Mariam named:** reaching that means **advertising Lumii**, which
is a marketing workstream, not only a product one.

### What the tier decision settles, and what it costs

Choosing accounts-for-everyone answers open question #1 below and closes off the
"free tier stays fully local" option. Say the consequence plainly rather than
discovering it later: **Lumii stops being local-first at that point.** A signed-in
free user has a server-side identity, so there is a backend, a network call on
launch, and a password-reset path, for every single user rather than for the
paying minority.

That is a legitimate product choice and it is Mariam's to make. What should
survive it, and what the build should be held to:

- **The closet still works offline.** Getting dressed at 7am on bad hotel wifi
  is the core use case. An account may gate sync; it must not gate dressing.
- **Data stays the person's.** Export and hard delete remain requirements, not
  support tickets, and they become more important once a server holds a copy.
- **The body-data floor does not move.** Body/face/pose imagery, measurements,
  weight and intimate-fit data still have no path to the network, account or no
  account.
- **Free users are not the product.** No in-app ads, no telemetry, no selling
  anything derived from a free account. The $0.99 is the business model; that
  was the point of making it cheap.

### The search-by-age question needs care before it is built

Size and gender search are straightforwardly good: they make the feed relevant
instead of decorative, and they are about clothes rather than about people.

**Age is different**, because Lumii would then let adults search a photo feed of
people by age. That is a child-safety surface, not a styling one, and it needs
settling before any schema:

- Coarse **ranges**, never a birthday or an exact age.
- A **minors policy first**: whether under-18s can publish at all, and if so
  whether they are excluded from search entirely.
- Search filters what a person *sees*; it must never expose who *searched*.

Flagging this rather than blocking it — it is a normal filter in a normal
product, and it is also the one filter where getting it wrong is not a design
bug. It belongs in the moderation model, written before the schema.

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

1. ~~**Is "local-first" still a promise for the free tier?**~~ **Answered
   2026-08-26: no.** Everyone gets an account. See "What the tier decision
   settles, and what it costs" above for the consequences and the four things
   that should survive it.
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
6. ~~**What does the $0.99 actually buy?**~~ **Answered 2026-08-26: both
   publishing and viewing.** Worth naming the risk that comes with it, because
   it shapes the launch rather than blocking it: if viewing is paid, nobody sees
   the feed before they pay, so the app has to be worth $0.99 on description
   alone. The usual answers are a free trial window, a sampler of a few public
   looks, or shareable links that open outside the app. Needs a decision before
   the paywall is built, not after the conversion rate comes in.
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
