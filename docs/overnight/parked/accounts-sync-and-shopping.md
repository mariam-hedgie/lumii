# Parked: accounts, sync, and retailer ingestion

Three separate items that share one root: they all require the network, and the
build charter forbids network calls outright.

## Accounts, Supabase, sync

**Status:** approved in direction only. No project exists, no credentials
exist, and the charter forbids secrets of any kind in the repo.

Lumii today is genuinely local-first: there is no backend to compromise, no
account to breach, and no data in transit. That is a real product property, not
an interim state — it is most of what distinguishes Lumii from every wardrobe
app in `docs/competitive-audit.md`.

Sync would trade it for one benefit: a second device. Before paying that, it is
worth deciding whether the answer is a backend at all, or whether it is
**iCloud/CloudKit private database** — which syncs without Lumii ever holding
the data, and without an account system, at the cost of being Apple-only (see
the Android brief; the same tension applies).

**Decision needed:** is multi-device a Slice 2 requirement, and if so, is
CloudKit acceptable given it deepens the Apple lock-in?

## Retailer ingestion and shopping evidence

**Status:** blocked on a prior decision, not on engineering.

Before any of this can be built, someone has to choose **a region and specific
retailers**. Product parsing is retailer-specific; there is no generic path
that is not a scraper, and a scraper is both fragile and legally fraught.

There is also a product risk worth stating plainly: `CLAUDE.md` opens by saying
Lumii is *not* a shopping feed. Shopping is the single feature most likely to
quietly turn it into one. If it is built, the gap-to-purchase path should stay
subordinate to the gap-to-*wear* path — Lumii's honest answer to a missing
piece is currently "here is exactly what is missing", which is useful without
selling anything.

**Decision needed:** region, retailers, and whether shopping is in Slice 2 at
all.

## Calendar and location

Both are excluded by the Slice 1 privacy boundary and both need consent design
before code. Location is additionally coupled to the live-weather decision —
see `live-weather.md`. Calendar would let the resting home say "you have a
dinner at 7" instead of asking, which `first-screen-flow.md` anticipates as the
"sufficient approved routine evidence" state.

**Decision needed:** whether Lumii asks for any permission at all in Slice 1.
Today it asks for none, which is a defensible and unusual position.
