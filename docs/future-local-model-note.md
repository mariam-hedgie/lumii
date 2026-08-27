# Future note: local language-model fallback benchmark

## Current behavior

`ComposedStyleIntelligence.onDevice()` first tries Apple's on-device
Foundation Models path and gives it eight seconds. It then falls back to the
deterministic local parser, recording the fallback reason rather than claiming
that a model answered.

This makes the app usable today, but eight seconds is a ceiling, not a promise
that Apple's model will answer within it on every device or simulator.

## Future benchmark, not an installation task

If real-device measurement repeatedly shows that Foundation Models misses this
budget, benchmark a downloadable local model behind the existing
`StyleIntelligence` protocol. Candidate paths may include MLX-compatible
models where Apple-platform support, license, device storage, thermal impact,
and offline latency are acceptable.

Do not download a model, add a model dependency, or send user text to a remote
service without a separate decision and benchmark. The benchmark must use
fictional requests and compare accuracy, first-token/complete-response latency,
memory/storage use, battery/thermal effects, offline behavior, privacy path,
and fallback clarity against the current deterministic parser.
