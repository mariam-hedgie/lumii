# Platform foundation: accounts, data, trust, and operations

## Status

This is a researched foundation proposal. The user has approved a later Supabase-backed sync benchmark and optional encrypted cloud processing for sensitive try-on, but no production account, cloud sync, AI processing, retailer monitoring, payment integration, customer data, or secret is created by that approval alone. Each still requires its own security review, consent design, migration plan, and tests.

## Product stance

Lumii should be useful before login. A new person can use an on-device sample closet and local ordinary-garment capture without creating an account. An account becomes useful when she elects to sync across devices, preserve a backup, receive monitored shopping/return reminders, or use server-side features.

This protects the one-minute Today flow from signup friction and means we do not collect an email merely to demonstrate value. It does **not** remove the need for account infrastructure once sync or server work is introduced.

### Current local-prototype boundary

The current iOS slice persists only ordinary closet metadata to an app-scoped JSON file in Application Support using complete file protection at rest. It is deliberately not presented as the future encrypted vault: the current slice blocks sensitive profile, body, face, pose, measurement, intimate-fit, calendar, location, credential, payment, and cloud data. Before any such data class is accepted, Lumii must move to the proposed key-managed encrypted vault and complete its separate security/consent gate.

## Recommended free-first baseline to benchmark

| Concern | Proposed first benchmark | Why it fits Lumii | Non-negotiable guardrail |
| --- | --- | --- | --- |
| Client vault | Local encrypted SQLite/SwiftData-compatible repository with Apple Keychain-protected keys; platform equivalent on Android | Works offline and makes local-first real. | Sensitive profile/fit/representation data is encrypted before any optional cloud copy. |
| Auth and sync backend | Supabase Auth + Postgres + Storage + Edge Functions | One portable backend for Swift now and Flutter later; PostgreSQL supports exports/audits and RLS supports ownership enforcement. Its free plan is enough for prototypes, not a production security substitute. | Every exposed table, view, function, and storage bucket receives deny-by-default RLS before client access. Service-role secrets never ship in the app. |
| Sign-in methods | Apple: Sign in with Apple; Android/web: passkey/email magic link, then Google only if useful | Apple login is privacy-preserving and supports Apple/Android/web identity continuity. | Do not add a social login casually; Apple requires a privacy-preserving equivalent when third-party/social login is used for the primary account. |
| Images | On-device originals first; optional encrypted object storage for explicitly selected sync classes | Supports garments and later photo-model data without silently uploading a camera roll. | Early slice excludes personal body/face/pose and intimate-fit data from cloud entirely. |
| Notifications | Local notifications for local tasks; server job + APNs/FCM only for explicit account-backed monitoring | Keeps routine reminders offline by default and allows cross-platform monitored alerts later. | Store push token separately, allow per-notification-category opt-in, and never put sensitive outfit/body/product details in the notification payload. |
| Observability | Privacy-minimal crash/error reporting after explicit approval; aggregate product metrics only | Helps fix crashes without turning Lumii into surveillance. | Redact request text, images, notes, auth headers, identifiers, and sensitive attributes. No replay/session-recording SDK. |
| Billing | No payment system in early build; later use StoreKit / Google Play Billing for digital subscriptions | Avoids handling card data and keeps plans reversible. | No payment or retailer credential storage in Lumii. |

Supabase is a good **benchmark starting point**, not an automatic production decision. Its current free tier includes a small Postgres database, object storage, and Auth, but pauses inactive projects and lacks production features such as automated backups and longer logs. We must test its encryption/key-management plan, deletion behavior, exports, RLS policies, and expected image volume before adopting it.

## Architecture at a glance

```text
Lumii iPhone/iPad/Mac + future Android client
  ├─ Local encrypted vault (closet, outfits, preferences, local media index)
  ├─ Device key store + consent ledger
  ├─ Optional authenticated sync queue
  └─ Permissioned client adapters (camera, calendar, location/weather, notifications)
             │
             │ only after explicit sync/server consent
             ▼
API boundary / authenticated server functions
  ├─ Account identity and device sessions
  ├─ Postgres metadata + change/version log
  ├─ Encrypted object storage for approved media
  ├─ Background jobs: weather, product/return/stock checks, notification scheduling
  ├─ AI gateway: per-request consent, redaction, provider routing, audit event
  └─ Deletion/export worker
             │
             ▼
Approved external providers only (weather, retailer-permitted sources, APNs/FCM, optional AI)
```

The app never connects directly to a retailer using a user's credentials. Retailer-facing jobs use only approved public/official sources, retain source/timestamp evidence, respect terms/rate limits, and cannot purchase.

## Data domains and ownership

| Domain | Examples | Default home | Cloud rule |
| --- | --- | --- | --- |
| Account and devices | opaque account ID, auth provider ID, device/push token, consent revisions | Server only when account exists | Minimal metadata; token rotation and revocation supported. |
| Closet and looks | items, photos, notes, availability, outfits, lookbooks, feedback | Local vault | Sync only after account opt-in; original notes retained; server records have per-user ownership. |
| Sensitive style model | measurements, body-state, face/body/pose images, intimate-fit notes, underwear/foundation detail | Local encrypted vault | Separate consent gates per field/class; no cloud sync in early releases; later client-side encryption and user-recoverable export/deletion design required. |
| Commerce memory | product URLs, wishlist/cart records, chosen size, price evidence, receipt/import status, return dates | Local then optional sync | Never retailer passwords, email passwords, payment instruments, checkout tokens, or browser cookies. |
| Derived intelligence | editable tags, recommendation reasons, confidence, non-sensitive aggregate models | Local first | Provenance, source version, and “do not learn” status persist; never silently become a fact about the user. |
| Operations | audit events, job status, rate-limit counters, redacted crash diagnostics | Server | Strict retention and access controls; no raw user content in logs. |

## Required services beyond auth and a database

1. **Consent and privacy center.** A versioned ledger for every data category and provider: collection, local use, sync, AI processing, notifications, calendar/location, and learning. It needs revoke, export, and delete paths, not a one-time onboarding switch.
2. **Key, session, and device management.** Keychain/Keystore storage, session refresh/revocation, device list, lost-device sign-out, recovery design, and a decision about whether a support person can ever help restore encrypted media.
3. **Media pipeline.** Client-side file type/size/pixel validation, thumbnail generation, malware/invalid-image handling where applicable, private object access, upload resume, deletion cascade, and storage quotas. Avoid background-removal/image-AI uploads until consented.
4. **Sync and conflict resolution.** Offline mutation queue, item/outfit versioning, field-level conflict UI, idempotency keys, retries, migration/rollback, and cross-device delete semantics. Local persistence must keep working when the server is unavailable.
5. **Recommendation and AI gateway.** A provider-neutral server boundary for approved cloud models; prompt/data minimization, input/output validation, rate/budget limits, request consent, source/uncertainty evidence, caching rules, safety filtering, and a no-model fallback. On-device rules remain available.
6. **External-integration workers.** Weather refresh, calendar adapters, retailer-permitted product parsing, reviews/returns evidence, price/stock checks, and notification scheduling. Each needs per-user scope, source terms, a job queue, retry/dead-letter handling, idempotency, quotas, and audit logs.
7. **Notification preference system.** Categories such as daily plan, rain/layer change, return deadline, price/stock, and quiet hours; aggregate alerts so Lumii never becomes noisy. APNs/FCM delivery is best-effort, so the app must also show an in-app notification history.
8. **Export/deletion subsystem.** A portable download of originals, metadata, outfits, notes, preferences, and history; account deletion that removes associated data, cancels jobs/tokens, and reports any legally required retention clearly.
9. **Support and operations.** A narrow support console with no default access to user content, break-glass audit trail if ever approved, incident runbook, status page, backups/restore drills, abuse reporting, feature flags, and migrations.
10. **Release and quality systems.** CI, signed builds, TestFlight/internal tracks, database migration checks, security/dependency scans, accessibility/UI regression tests, privacy-manifest and store-metadata review, crash monitoring, and rollback capability.
11. **Legal and store assets.** Privacy policy, terms, age/content rating, support URL, deletion web page, App Store privacy answers, Google Play Data Safety declaration, and notification/camera/photos/calendar/location purpose text. Legal counsel must review jurisdiction-specific obligations before launch.

## Access-control model

| Actor | May do | Must never do |
| --- | --- | --- |
| Anonymous local user | Use sample/local non-sensitive flow | Receive cloud sync, server jobs, or cross-device restore without consent. |
| Authenticated user | Read/write only her own records; manage devices, export, revoke, delete | Read another user's records or administrative logs. |
| Scoped server job | Handle one authorized task with narrow inputs/outputs | Use a broad database role, retain raw sensitive prompts/media in logs, or purchase. |
| Support/admin | Diagnose aggregate operational state; access user content only through a rare, user-approved, audited break-glass procedure if one is ever introduced | Browse closets/photos/body/fit notes by default. |

## Minimum schema families (not final DDL)

- `profiles` and `consent_records`
- `devices`, `sessions`, `push_tokens`
- `closet_items`, `item_media`, `item_notes`, `availability_events`
- `outfits`, `outfit_items`, `lookbooks`, `lookbook_entries`, `wear_feedback`
- `style_preferences`, `session_overrides`, `derived_insights` (all provenance-bearing)
- `shopping_candidates`, `price_observations`, `return_terms`, `monitoring_jobs`
- `integration_connections`, `source_evidence`, `notification_preferences`, `notification_events`
- `sync_changes`, `deletion_requests`, `export_requests`, `security_audit_events`

Sensitive-model tables/media stay physically and logically separate from ordinary closet records so a user can export, sync, or delete them independently.

## Delivery order

| Phase | Add | Do not add yet |
| --- | --- | --- |
| 1: local product proof | Local store, schema migrations, local image validation, export-from-device, consent placeholders, test fixtures | Account, remote AI, cloud photos, calendar/location, push, retailer jobs. |
| 2: private account and backup | Optional Sign in with Apple/passkey/email, account settings, RLS-backed non-sensitive metadata sync, encrypted media experiment, device management, in-app account deletion | Sensitive body/photo model sync, purchases, universal retailer scraping. |
| 3: trusted integrations | Weather, calendar, APNs/FCM, job queue, permitted retailer sources, notification controls, evidence cards | Automatic buying, retailer credential storage, opaque AI learning. |
| 4: advanced personal AI/try-on | Explicit per-request cloud/on-device processing, covered representation, fit-confidence controls, encrypted sensitive-data design, strict redaction/audit | Any feature that treats generated imagery as fit proof. |
| 5: commercial scale | Billing, customer support controls, production backups/monitoring, abuse/incident response, regional compliance review | Unbounded monitoring, ads based on sensitive data, staff browsing private content. |

## Store and policy gates

- If Lumii supports account creation, both Apple and Google Play require an in-app account-deletion path; Google also requires a public deletion/request link in its Data Safety flow.
- If Lumii offers Google or another third-party/social sign-in as the primary account option on Apple platforms, it must offer the privacy-preserving equivalent required by App Review Guideline 4.8; Sign in with Apple is the cleanest choice.
- App Store submission requires a public privacy-policy URL and accurate App Privacy disclosures. Apple also requires privacy manifests for required-reason APIs used by the app or linked SDKs.
- Treat user-entered free text, images, and dedicated body/photo inputs as separate data classes in both consent and store disclosures. On-device-only use has a meaningfully different disclosure posture from server retention, but user-facing privacy language should still be candid.

## Sources checked on 2026-08-24

- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Apple App Privacy details](https://developer.apple.com/app-store/app-privacy-details/)
- [Apple account deletion guidance](https://developer.apple.com/support/offering-account-deletion-in-your-app/)
- [Apple required-reason API guidance](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
- [Google Play account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111)
- [Supabase Auth and RLS](https://supabase.com/docs/guides/auth), [Swift integration](https://supabase.com/docs/reference/swift/installing), and [current pricing](https://supabase.com/pricing)
- [Apple APNs provider-server guidance](https://developer.apple.com/documentation/usernotifications/setting-up-a-remote-notification-server) and [Firebase Cloud Messaging](https://firebase.google.com/docs/cloud-messaging)
