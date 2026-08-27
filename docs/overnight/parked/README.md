# Parked decisions

Each file here is a thing that was **not built**, because building it would
have crossed a boundary in `docs/overnight/build-charter.md` that only Mariam
can move.

Every brief states what is blocked, what it would cost, what has been built up
to the seam so the decision stays cheap, and a recommendation.

| Brief | Blocks | Urgency |
|---|---|---|
| [live-weather.md](live-weather.md) | **W4-A, next in the queue** | Decide soon |
| [personal-photos-and-body-model.md](personal-photos-and-body-model.md) | Try-on, body model | Not urgent; has a buildable narrower alternative |
| [android-and-flutter.md](android-and-flutter.md) | A required platform | Not urgent, but do not decide it by default |
| [accounts-sync-and-shopping.md](accounts-sync-and-shopping.md) | Sync, shopping, calendar, location | Slice 2 scoping |

Nothing in these briefs has been half-built. Where a seam exists — the
`WeatherProviding` protocol, the portable `Domain/` layer — it exists because
it was the cheapest way to keep the decision open, not because the parked work
was started.
