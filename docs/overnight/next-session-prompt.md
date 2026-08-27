# Ready-to-paste prompt for the next session (Wave 6)

Copy everything below the line.

---

You are continuing work on Lumii at `/Users/mariamhusain/Desktop/sidequests/lumii`,
branch `mariam/wave4-wardrobe-memory`.

Read these, in this order, and only these:

1. `AGENTS.md`
2. `CLAUDE.md`
3. `docs/overnight/handoff-2026-08-26-1800.md` — current verified state
4. `docs/overnight/queue.md` — the Wave 6 section is the work
5. `docs/product-direction-social.md` — where Lumii is going; tiers are now settled
6. `docs/product-decisions.md` — confirmed decisions vs. open questions
7. `docs/ui-direction.md` — lowercase language, the two accent tokens

Load anything else only if the task needs it. `docs/` is tracked in git now, so
all of it is in the repo.

## STATE

**Wave 5 (acceptance) is complete**, all six items closed. Verified on
iPhone 17 Pro / iOS Simulator, Xcode 26.6, parallel testing disabled:

- **429 unit tests, 0 failures, 0 skipped**
- **8 UI tests, 1 skipped, 0 failures** (the skip is the gated screenshot harness)
- **60.37% app line coverage**
- `git diff --check` clean, `project.pbxproj` unmodified
- Committed and pushed to personal `origin`. **Not merged into `main`.**

## TASK — execute Wave 6, start to finish

Write the plan into `docs/overnight/wave6-plan.md` **before any code**, per
`WAVE_WORKFLOW.md` and `AGENTS.md`: verified base commit, user journeys and
acceptance criteria, privacy and out-of-scope boundaries, TDD milestones with
their intended tests, and the commit plan. Then execute it.

### W6-A — the typeface (do this first; it is blocking Mariam's read of the app)

Lumii currently uses `Font.system(design: .rounded)` — SF Rounded. Mariam does
not like it; it reads anonymous because it is Apple's default friendly face.

**Chosen direction: Fraunces for display, Nunito for text.** Both are
open-source (OFL), which satisfies the engineering selection rule in
`product-decisions.md`. Fraunces is a soft serif with genuine `SOFT` and `WONK`
variable axes — cute without being childish. Nunito keeps body copy plain.

Implementation notes, already checked, so do not rediscover them:

- The project has **no `Info.plist` on disk** — `GENERATE_INFOPLIST_FILE = YES`
  with `INFOPLIST_KEY_*` build settings. So do **not** try to add `UIAppFonts`.
- **Register the fonts at runtime** with `CTFontManagerRegisterGraphicsFont`
  at app launch. Put the `.ttf`/variable font files in a new synchronized
  folder such as `Lumii/DesignSystem/Fonts/`; synchronized folders pick up
  non-source files as resources automatically. This avoids both the Info.plist
  problem and any need to touch `project.pbxproj`.
- `LumiiTypography.swift` is the only place that resolves a face. Route
  everything through it; no view should name a font.
- **Dynamic Type must keep working.** Use `Font.custom(_:size:relativeTo:)`,
  never a fixed `Font.custom(_:size:)`. `DynamicTypeLayoutTests` will catch you
  if AX5 stops scaling — run it.
- **Ship a fallback.** If a font fails to register, fall back to
  `.system(design: .rounded)` rather than crashing or rendering nothing. This
  is the deterministic-fallback rule applied to type.

This changes a stated decision: `CLAUDE.md` and `ui-direction.md` currently say
"one rounded type family at every size". A display/text pairing supersedes that.
**Update both documents in the same change**, per `AGENTS.md`.

Then **render it and show Mariam**: run the screenshot harness (below) over
Today resting, the dressing session, Closet and Memory, in light and dark, and
put the images in `docs/overnight/review/wave6/`. She chose from a description;
she has not seen it. If it looks wrong on screen, say so plainly — a chosen
direction that does not survive contact with the real screens is a finding, not
a failure.

### W6-B — image-led navigation for lookbooks and closet

Mariam asked for this directly. Browse by garment photograph rather than a row
of text.

- Captured pieces already carry `images`; the **fictional sample closet carries
  none**. Most first runs are the sample closet, so the placeholder state is
  half the design, not an afterthought.
- It must **not** become a generic flat-card grid — read `ui-direction.md`.
  Garments are real objects on paper: soft shadow, restrained motion.
- This is also groundwork the social layer needs. You cannot show someone
  else's closet until your own is worth looking at.

### W6-C — stage 2 of the roadmap

The editable personal style system (was W4-C), session overrides, and the
outfit failure pre-mortem (was W4-D). See `docs/delivery-roadmap.md` stage 2.

### W6-D — weather behind a fixture provider

Was W4-A. Day-long reasoning behind `WeatherProviding` with a deterministic
fixture provider. **Live weather stays parked** — WeatherKit needs a paid
entitlement, and paid dependencies need an explicit decision from Mariam.

### W6-E — re-run the privacy sweep

Make it a standing gate item, not a one-off. The Wave 5 sweep and its exact
greps are itemised in `handoff-2026-08-26-1800.md`; repeat them and record the
result.

## HARD RULES

- **Never weaken or delete a test assertion to get green.** If one looks flaky,
  find out why — a previous session deleted a correct assertion instead of
  fixing a timing bug and it hid a real problem. *Strengthening* a weak
  assertion is encouraged; Wave 5 did it to the Reduce Motion test, which had
  been comparing two `String(describing:)` values and asserting only that they
  differed.
- **Never report a test as passing unless you ran it and watched it pass.**
  Record the actual numbers, not "tests pass".
- **Watch every new regression guard fail before you trust it.** Revert the fix,
  see the test fail with the real number, restore. A guard nobody has seen fail
  is not a guard.
- **Check your own test before blaming the framework.** Wave 5 wrongly concluded
  a SwiftUI trait "does not propagate"; the real cause was four views capturing
  the same object by reference and all rendering the same state.
- **Do not write a guess into a handoff as if it were a finding.** Wave 5 did it
  twice and had to correct both. If you are inferring rather than observing, say
  "not checked" or go and check.
- **Screenshots find what tests cannot.** The worst Wave 5 defect — a swap tray
  where every garment truncated to an ellipsis and rows drew on top of each
  other — was invisible to a green suite. Look at the app.
- Every word Lumii writes on screen is lowercase, **including VoiceOver labels**.
  `CopyStyleTests` and `AccessibilityLabelTests` enforce the checkable part. The
  person's own words and system-formatted dates keep their capitalisation;
  accessibility *identifiers* are test hooks and keep theirs.
- An accent is two tokens: `accentFill` (a surface, 3:1) and `accentInk` (text,
  4.5:1). Do not merge them back.
- **Privacy boundary for this wave is unchanged:** no network, analytics,
  accounts, sync, calendar, location, retailer, or body/face/pose data. The
  confirmed social direction does **not** license breaking it, and the tier
  decision does not either — nothing social is built until its remaining
  boundary questions are answered. Do not resolve them by editing the
  non-negotiables; that is Mariam's decision.
- `Domain/` imports only Foundation. A file there that imports SwiftUI is a bug.
- Never hand-edit `project.pbxproj`. Xcode reformats it on build — revert it
  before finishing.
- Stop at a good boundary — tree compiles, tests pass, work committed — before
  you are forced to. Never stop mid-wave with a broken build. A compiling tree
  with fewer features beats a broken tree with more.

## VALIDATION

```
xcodebuild -project Lumii.xcodeproj -scheme Lumii \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:LumiiTests -parallel-testing-enabled NO test
xcodebuild ... -only-testing:LumiiUITests -parallel-testing-enabled NO test
git diff --check
```

Screenshot review — the harness walks all nine screens and attaches each:

```
xcrun simctl ui booted appearance dark
xcrun simctl ui booted content_size accessibility-extra-extra-extra-large
TEST_RUNNER_LUMII_REVIEW=1 xcodebuild ... \
  -only-testing:LumiiUITests/AppearanceReviewTests \
  -resultBundlePath /tmp/review.xcresult test
xcrun xcresulttool export attachments --path /tmp/review.xcresult --output-path /tmp/shots
```

The `TEST_RUNNER_` prefix is required — a plain env var does not reach the
runner in the simulator. **Reset `content_size large` and `appearance light`
afterwards**, or the next gate run measures a different app. The harness is
excluded from normal runs deliberately: run back-to-back with the rest of the
suite it timed the test runner out twice.

Coverage:
```
xcodebuild ... -enableCodeCoverage YES -resultBundlePath /tmp/cov.xcresult test
xcrun xccov view --report --only-targets /tmp/cov.xcresult
```

## WHEN YOU STOP — produce all three

### 1. The handoff: `docs/overnight/handoff-YYYY-MM-DD-HHMM.md`

Name the file with the real date and time. State at the top which handoff it
supersedes. **If it corrects an earlier handoff, say so in the first paragraph**
— the next session reads the newest one as truth.

It must contain:

- **Verified state** — a table of the checks you actually ran, with the numbers
  you actually saw. Unit count, UI count, skips, coverage, `git diff --check`,
  `project.pbxproj`. Never a number you did not observe this session.
- **The commits**, as a table of SHA and what each one did.
- **What you found** — the defects, with the specific numbers that make them
  real ("714.7pt on a 402pt phone", not "a layout problem"). Include the ones
  you found and did not fix.
- **What you got wrong**, if anything, and why. This is not optional and not
  self-flagellation: an uncorrected wrong claim in a handoff becomes the next
  session's starting assumption.
- **Honest limits** — what a test proves and what it does not. Wave 5's
  VoiceOver suite proves every control is labelled and reachable; it does not
  prove the app *sounds* right.
- **Privacy** — re-checked, with what you actually grepped for.
- **Decisions taken**, and **what is parked awaiting Mariam**.
- **Next safe step.**

Report truthfully. A truthful partial result is worth far more than a claim
that something works when it has not been observed working.

### 2. An updated `docs/overnight/queue.md`

Mark Wave 6 items DONE with the evidence inline, add a dated section at the
bottom summarising the wave, and propose Wave 7 with concrete items — each one
specific enough that a cold session could start it.

### 3. The prompt for the session after yours

Write it to `docs/overnight/next-session-prompt.md`, **replacing** this file,
**and paste the full text into your reply to Mariam.** She wants it in chat
every time, not just on disk.

It must:

- Name **exactly which docs to read first**, in order. There are many; a cold
  session will otherwise read the wrong ones or too many.
- State the verified numbers from your gate.
- Describe the whole of the next wave through to completion, not just its first
  task, with enough detail that the next session does not have to re-derive
  decisions you already made. Carry forward implementation constraints you
  discovered so they are not rediscovered.
- Carry forward the **hard rules** above, plus any new one your wave earned.
- Carry forward **these instructions for writing the handoff and the next
  prompt**, so the protocol survives another hop.
- List what is **awaiting Mariam**, so the next session does not build against
  a guess.

## AWAITING MARIAM — do not build against a guess

Settled already: everyone gets a free account and the full personal product;
$0.99/year buys the social tier, both publishing and viewing; "shop this look"
and "find a similar look"; search by general size, gender and age.

Still open, all in `docs/product-direction-social.md`:

1. **Search by age needs a minors policy first.** Coarse ranges, never exact
   ages; whether under-18s can publish at all; whether they are excluded from
   search entirely. Size and gender search raise none of this — they are about
   clothes. Age lets adults search a photo feed of people by age, which is a
   child-safety surface, and it belongs in the moderation model written before
   any schema.
2. **If viewing is paid, how does anyone know the feed is worth $0.99?** Nobody
   sees it before paying. Free trial, a sampler of public looks, or shareable
   links that open outside the app. Decide before building the paywall.
3. **What is shareable** — one outfit and a whole closet are different consent
   decisions.
4. **Backend choice** — Supabase is approved in principle, gated on no
   production project or real data until Mariam opens it.
