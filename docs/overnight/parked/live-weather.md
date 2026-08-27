# Parked: live weather

**Blocks:** W4-A, which is next in the queue.
**Decision needed from Mariam.** Nothing has been built past the seam.

## Why it is parked

WeatherKit requires a **paid Apple Developer Program membership** ($99/yr) to
issue the service entitlement. There is no free tier, no local simulator stub
that returns real conditions, and no way to test the live path without the
entitlement provisioned against a real bundle ID. The build charter forbids
paid services and new paid dependencies without a gate, so the live provider
stops here.

## What is being built anyway

W4-A builds the whole of the reasoning behind a protocol:

```swift
protocol WeatherProviding: Sendable {
    func forecast(for window: TimeWindow) async throws -> DayForecast
}
```

with a **deterministic fixture provider**. Every part of the product that
matters — the day-long timeline, the transition at 6pm, "bring the cardigan",
the honest "Lumii does not know what the weather is doing" state — is real,
tested, and works. Swapping in a live provider is one type conforming to one
protocol.

This is deliberate: it means the parked decision costs a day of integration
later, not a rewrite.

## The options

| Option | Cost | What it buys |
|---|---|---|
| **A. Stay on fixtures** (recommended for now) | £0 | Everything except real conditions. The weather reasoning is fully exercised and demoable with a fixture picker. |
| **B. Pay for the Developer Program** | $99/yr | Real forecasts, and also unlocks TestFlight, device deployment, and the eventual App Store route — which are needed regardless if Lumii ever ships. |
| **C. Ask the user for the forecast** | £0 | Honest and private, but it is a form on the first screen, which `first-screen-flow.md` explicitly refuses. Not recommended. |
| **D. A third-party weather API** | Varies | Violates the no-network and no-third-party-dependency boundaries outright. Not recommended. |

## Privacy note, either way

WeatherKit needs a **location**, and location access is separately parked. A
real forecast therefore also costs a location permission and the consent design
that goes with it. Option B is not just a payment — it is the first time Lumii
would ask for a permission at all. That is a product decision, not a billing
one, and it should be made deliberately.

**Recommendation:** stay on A until the daily loop is proven end to end. Revisit
B and the location question together, once, rather than separately.
