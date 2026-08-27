# Lumii reference architecture

## Decision

Lumii is a **local-first personal styling system** with three distinct intelligence paths: deterministic on-device styling, optional cloud intelligence, and later privacy-gated visual try-on. The app remains useful without an account or network. Flutter is the long-term client benchmark; the current SwiftUI iPhone app is the executable bridge and source of product-learning tests.

## Layer map

```text
Phone / iPad / Mac / Android
  Presentation: Today, Closet, Lookbooks, Studio, Shop, Planning, Settings
  Application: outfit session, capture review, feedback, permission/consent, sync queue
  Domain: closet graph, style memory, body-state/session overrides, outfit dependency graph
  Local vault: encrypted sensitive records/media; protected ordinary records; search index
                         |
               explicit account + feature consent only
                         v
Backend gateway / jobs
  Auth + device/session management | sync/change log | AI gateway | integration workers
                         |
Postgres metadata + object storage + audit/consent records + notification/event queue
```

## Client and UI

- **Now:** SwiftUI iPhone prototype, keeping domain models and fixtures portable.
- **Target:** benchmark Flutter for one shared iPhone/iPad/Mac/Android product surface. Keep native platform adapters for Keychain/Keystore, camera/photos, notifications, calendar, weather location, and on-device ML.
- **UI architecture:** feature modules (`today`, `closet`, `lookbooks`, `studio`, `shop`, `planning`, `settings`) consume a shared design system and a framework-neutral domain package. Today owns the primary prompt and active dressing session; navigation is present but secondary.
- **State:** unidirectional state/actions; drafts and previews are reversible; writes go through repositories; network state never blocks local styling.

## Data and backend

- **Local vault:** ordinary closet/outfit records persist locally; sensitive body, fit, photo, and intimate-fit records require a separate encrypted vault with device-held keys. Original user wording, source, confidence, and confirmation state are stored independently from derived tags.
- **Account/sync benchmark:** Supabase Auth, Postgres, Storage, and Edge Functions behind an application API boundary. Every cloud record has user ownership, version, tombstone/delete state, and conflict metadata; RLS is deny-by-default.
- **Core domains:** identity/devices/consent; closet/media/availability; outfits/lookbooks/feedback; style preferences/session overrides/derived insights; shopping evidence/monitoring; notifications; export/deletion/audit.
- **Sync:** append-only local mutation log with idempotency keys, optimistic local writes, server versions, field-aware conflict UI, and explicit delete propagation. It must work offline and never silently replace the user's original note.

## AI, CV, and recommendation architecture

1. **Rules first:** deterministic complete-outfit and dependency graph selects clean owned items, respects availability, layers, weather inputs, support/coverage constraints, and session overrides. It always has an offline fallback.
2. **AI interpreter:** a structured extraction service turns natural language into editable candidate constraints. It does not write permanent preferences without explicit confirmation.
3. **Retrieval/ranking:** local hybrid search (literal filters + embeddings where approved) retrieves closet items, prior outfits, lookbooks, fit history, and product evidence. A ranking service returns one decisive answer plus reasons, alternatives only when material, and uncertainty.
4. **Vision:** garment-image processing extracts proposed attributes and capture quality signals locally where feasible. Store the original images and provenance; review uncertain tags. Never infer sensitive body traits as fact.
5. **Try-on:** isolated later service with on-device/body-double/covered-personal-photo modes, consent per request, input minimization, job IDs, encrypted media, safety filters, expiry/deletion, and a reality-confidence panel. Generated images are previews, never fit proof.

Cloud AI is provider-neutral behind a gateway with routing by task, prompt/data minimization, schema validation, safety checks, per-user consent, cost limits, redacted audit events, retries, and a no-model fallback. Raw sensitive prompts/media never enter analytics or error logs.

## External integrations

- Weather and calendar adapters are permissioned and cache only the minimum schedule/location context needed for an active plan.
- Retailer work runs as supported-source connectors only: official/public catalog data, rate limits, evidence timestamps, job queue, and no passwords, cookies, checkout, or purchases.
- Notifications are category opt-in, quiet-hour aware, aggregated, and have an in-app history. APNs/FCM are delivery channels, not the source of truth.

## Security and operations

- Versioned consent ledger; granular revoke, export, and deletion paths.
- Keychain/Keystore-protected keys; encrypted sensitive media before optional sync; no secrets in the client.
- Upload validation, content bounds, decode-before-use, generic user errors, and redacted diagnostics.
- API authorization at every record boundary, RLS policy tests, rate/budget limits for expensive AI/integration work, and audit trails for exceptional support access.
- CI gates: unit/domain tests, simulator/UI tests, migration tests, API/RLS tests, accessibility snapshots, dependency/security scans, and release smoke tests. Production deploys require a separate user approval.

## Build order and gates

1. Finish the local Today/Closet/Save/feedback/lookbook slice with tests and export-ready schemas.
2. Benchmark Flutter versus the SwiftUI reference using the same phone session, iPad/Mac layout, Android build, performance, accessibility, and offline tests.
3. Add encrypted local vault and consent center before accepting sensitive inputs.
4. Benchmark Supabase sync using fictional data, RLS, conflict, deletion, and offline recovery tests before creating a production project.
5. Add weather/calendar and structured AI interpretation behind consent and fallback tests.
6. Benchmark visual try-on and retailer connectors independently; admit only a path that meets privacy, quality, latency, and cost gates.

## Architecture decisions still requiring a benchmark or user approval

- Long-term Flutter adoption after the shared-client benchmark.
- Exact on-device versus encrypted-cloud try-on split.
- Supabase production adoption and account setup.
- First launch region and supported retailers.
- AI provider/model mix and user-visible pricing/credit model.
