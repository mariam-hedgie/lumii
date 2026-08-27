You are continuing work on Lumii at /Users/mariamhusain/Desktop/sidequests/lumii,
branch mariam/wave4-wardrobe-memory.

Read these, in this order, and only these:

1. AGENTS.md
2. CLAUDE.md
3. docs/overnight/handoff-2026-08-26-2300.md — current verified state
4. docs/overnight/queue.md — the Wave 7 section is the work
5. docs/ui-direction.md — the two faces, the two accent tokens, lowercase
6. docs/product-direction-social.md — where Lumii is going; tiers are settled,
   four questions are not
7. docs/first-screen-flow.md — only if you touch Today (W7-A, W7-B do)

Load anything else only if the task needs it. docs/ is tracked in git.

## STATE

Wave 6 is complete, all five items closed. Verified on iPhone 17 Pro / iOS
Simulator, Xcode 26.6, parallel testing disabled:

- 529 unit tests, 0 failures, 0 skipped
- 8 UI tests, 1 skipped, 0 failures (the skip is the gated screenshot harness)
- 59.06% app line coverage (down 1.3 points on 100 more tests — ~2,700 new
  lines, largest being a SwiftUI screen unit tests do not execute)
- git diff --check clean, project.pbxproj unmodified
- Committed to the personal origin. NOT merged into main.

What Wave 6 shipped, so you do not re-derive it:

- **Fraunces + Nunito.** Five static cuts in Lumii/DesignSystem/Fonts/,
  registered at launch with CTFontManagerRegisterGraphicsFont.
  LumiiTypography.swift is the ONLY file allowed to resolve a face; a source
  lint in TypefaceTests enforces it. Views use .lumiiFont(_:) or, for an SF
  Symbol, .lumiiSymbol(_:weight:) — symbols deliberately stay on the system
  face and take only the size.
- **A garment media store.** LocalMediaStore.garments() and .references(),
  separate directories. Capture files the photo; removing a piece deletes it.
- **A closet gallery** (ClosetTileArt + ClosetGallery), one column at AX5.
- **Lookbooks rebuilt** off the stock List onto Lumii components.
- **OutfitPreMortem** — six concerns, every one answered every time, unknown a
  first-class answer with whatWouldSettleIt attached.
- **WeatherProviding + FixtureWeatherProvider + DayWeatherReasoner** — day-long
  reasoning. Live weather still parked.
- **StyleSystemEditor + StyleSystemView** — editable directions and fit rules,
  persisted, with session overrides that expire by themselves.
- **PrivacyBoundaryTests** — 13 tests, the Wave 5 greps, on every gate.

## TASK — execute Wave 7, start to finish

Write the plan into docs/overnight/wave7-plan.md BEFORE any code, per
WAVE_WORKFLOW.md and AGENTS.md: verified base commit, user journeys and
acceptance criteria, privacy and out-of-scope boundaries, TDD milestones with
their intended tests, and the commit plan. Then execute it.

The through-line: **Wave 6 built two complete reasoning features nobody can
see.** Wave 5's lesson was that written, tested, and unseen is not done.

### W7-A — surface the pre-mortem (first; it is the biggest gap)

`OutfitPreMortem` in Lumii/Domain/OutfitPreMortem.swift is complete and tested
and has no view at all. Put it on the dressing session.

- `headline(_:)` returns the one line worth saying, or nil. It returns nil
  deliberately — a warning on every outfit trains people to skip it. Honour
  that: no line when there is nothing.
- The full six concerns behind a tap, ordered by `PreMortemVerdict.readingOrder`
  (worth knowing, then unknown, then fine).
- An unknown must read as context, never as a failure, and must show its
  `whatWouldSettleIt`.
- **Peak–end rule:** this lands beside the outfit reveal, which is the peak.
  Do not turn the peak into a scolding.
- `DayPlan` is how it is fed. Today has no notion of how long someone is
  sitting or walking; decide the smallest honest way to ask, or default to
  unknown and let the pre-mortem say so.

### W7-B — surface the day's weather

`DayWeatherReasoner.read(_:)` gives a coldest temperature, a transition line,
and one thing to bring. All three can be absent, and absent is common.

- Today at rest is deliberately almost empty (ui-direction.md: "one main prompt
  and one tiny persistent control"). Weather appears **only when material** — a
  steady day says nothing.
- Feed `DayPlan.withWeather(from:)` into the pre-mortem so the two agree rather
  than contradicting each other on the same screen.
- There is no live forecast and there must not be, so a person needs some way to
  say what the day is doing. Keep it to one tap if you can — the time promise is
  about one minute when rushed.

### W7-C — AX5 and VoiceOver over everything Wave 6 added

Four screens' worth of new surface, none of it observed at an accessibility
size. Wave 6 captured at `content_size large` only. Run the harness at AX5 in
both appearances and **look at the images**. Wave 5's worst defect — a swap tray
where every garment truncated to an ellipsis and rows drew on top of each other
— was invisible to a green suite.

### W7-D — photograph a real garment, end to end

The media store, the capture wiring, and the gallery's photograph path are
unit-tested; no actual photo has been through them. Add one via the library
picker, confirm it appears in the gallery, confirm deleting the piece removes
the file. `GarmentImageIntake.fileExtension(for:)` sits at 0% coverage for
exactly this reason.

### W7-E — the wordmark's face

Awaiting Mariam. **lumii** currently sets in Nunito, because the serif is
confined to `display` and `title` and the wordmark sits at headline size. There
is a real argument it should be Fraunces — it is the one word that is the brand.
One line either way. Do not decide it yourself.

### W7-F — close the @AppStorage leak in UI tests

`-lumiiUseInMemoryStore` swaps the closet store but not `UserDefaults`, so
`closet.browsing` persists between runs and the review harness is not
reproducible from cold. A launch argument promising a clean start should deliver
one — without growing into anything that touches a person's real data.

### W7-G — the standing gate items

Re-run the privacy sweep (now automatic, PrivacyBoundaryTests) and record it.
Refresh current-build-status.md and delivery-roadmap.md with measured numbers.

## HARD RULES

- Never weaken or delete a test assertion to get green. STRENGTHENING a weak
  assertion is encouraged. Reaching a control that legitimately moved is not
  weakening; lowering a bound to fit a regression is.
- Never report a test as passing unless you ran it and watched it pass. Record
  the actual numbers, not "tests pass".
- **Watch every new regression guard fail before you trust it, and check that it
  fails for the reason you think.** Wave 6 wrote a Dynamic Type guard that
  stayed green when `relativeTo:` was removed — because `Font.custom(_:size:)`
  is not fixed, it scales, just on the wrong ramp. A guard that passes when you
  break the thing is worse than no guard, because you now believe something.
- **Check your own test before blaming the framework — and check the framework
  before trusting your test.** Wave 6 asserted a file-protection class the
  simulator does not implement: it reports the same value for a protected write,
  an unprotected one, and a plain one. Probe first.
- **Set a threshold from measured numbers on both sides.** Wave 6 set a
  gallery-column bound 0.03 above the broken value and it passed with the defect
  in place. Measure the good case and the bad case, then put the line between
  them.
- Do not write a guess into a handoff as if it were a finding. If you are
  inferring rather than observing, say "not checked" or go and check.
- Screenshots find what tests cannot. Wave 6's nav bar was still San Francisco
  and only a screenshot showed it. Look at the app.
- **Beware wait loops that match themselves.** A `pgrep -f` on a pattern
  contained in your own command line never exits; Wave 6 lost time to a UI suite
  that had finished in 92 seconds looking like a 20-minute hang.
- Every word Lumii writes on screen is lowercase, INCLUDING VoiceOver labels.
  The person's own words and system-formatted dates keep their capitalisation;
  accessibility IDENTIFIERS are test hooks and keep theirs.
- An accent is two tokens: accentFill (a surface, 3:1) and accentInk (text,
  4.5:1). Do not merge them back.
- **No view may name a font.** LumiiTypography.swift and LumiiFontRegistry.swift
  are the only files allowed to resolve a face; TypefaceTests fails the build
  otherwise. Use .lumiiFont(_:) for text and .lumiiSymbol(_:weight:) for SF
  Symbols.
- Privacy boundary is unchanged: no network, analytics, accounts, sync,
  calendar, location, retailer, or body/face/pose data. The confirmed social
  direction does NOT license breaking it, and neither does the tier decision.
  Do not resolve the open questions by editing the non-negotiables; that is
  Mariam's decision. PrivacyBoundaryTests now fails the build if you try.
- Garment photographs are now stored on device, in Application Support under
  media/garments/, with complete file protection, and deleted with their piece.
  That is within the floor. Do not widen it.
- Domain/ imports only Foundation. A file there importing SwiftUI is a bug.
- Never hand-edit project.pbxproj. Xcode reformats it on build — revert before
  finishing.
- Stop at a good boundary — tree compiles, tests pass, work committed — before
  you are forced to. A compiling tree with fewer features beats a broken tree
  with more.

## VALIDATION

xcodebuild -project Lumii.xcodeproj -scheme Lumii \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:LumiiTests -parallel-testing-enabled NO test
xcodebuild ... -only-testing:LumiiUITests -parallel-testing-enabled NO test
git diff --check

Screenshot review — the harness walks eleven screens and attaches each:

xcrun simctl ui booted appearance dark
xcrun simctl ui booted content_size accessibility-extra-extra-extra-large
TEST_RUNNER_LUMII_REVIEW=1 xcodebuild ... \
  -only-testing:LumiiUITests/AppearanceReviewTests \
  -resultBundlePath /tmp/review.xcresult test
xcrun xcresulttool export attachments --path /tmp/review.xcresult --output-path /tmp/shots

The TEST_RUNNER_ prefix is required — a plain env var does not reach the runner
in the simulator. Reset content_size large and appearance light afterwards, or
the next gate run measures a different app. The harness is excluded from normal
runs deliberately: run back-to-back with the suite it timed the runner out twice.
It takes ~60 seconds; the whole UI suite takes ~90.

Coverage:
xcodebuild ... -enableCodeCoverage YES -resultBundlePath /tmp/cov.xcresult test
xcrun xccov view --report --only-targets /tmp/cov.xcresult

Per-layer coverage needs --files-for-target Lumii.app and grouping by directory;
--only-targets gives the app total only.

Fonts, if you ever need to regenerate them:
python3 Tools/make-fonts.py   (needs fonttools; downloads from Google Fonts at
development time only — the app never fetches a font)

## WHEN YOU STOP — produce all three

### 1. The handoff: docs/overnight/handoff-YYYY-MM-DD-HHMM.md

Real date and time in the filename. State at the top which handoff it
supersedes. If it corrects an earlier handoff, say so in the FIRST paragraph —
the next session reads the newest one as truth.

It must contain:

- Verified state — a table of checks you actually ran, with numbers you actually
  saw. Unit count, UI count, skips, coverage, git diff --check, project.pbxproj.
  Never a number you did not observe this session.
- The commits, as a table of SHA and what each did.
- What you found — defects with the specific numbers that make them real
  ("751.7pt against a 714pt budget", not "a layout problem"). Include the ones
  you found and did NOT fix.
- What you got wrong, if anything, and why. Not optional, not
  self-flagellation: an uncorrected wrong claim becomes the next session's
  starting assumption.
- Honest limits — what a test proves and what it does not.
- Privacy — re-checked, with what you actually checked for.
- Decisions taken, and what is parked awaiting Mariam.
- Next safe step.

A truthful partial result is worth far more than a claim that something works
when it has not been observed working.

### 2. An updated docs/overnight/queue.md

Mark Wave 7 items DONE with the evidence inline, add a dated section at the
bottom summarising the wave, and propose Wave 8 with concrete items — each
specific enough that a cold session could start it.

### 3. The prompt for the session after yours

Write it to docs/overnight/next-session-prompt.md, REPLACING that file, AND
paste the full text into your reply to Mariam. She wants it in chat every time,
not just on disk.

It must:
- Name exactly which docs to read first, in order.
- State the verified numbers from your gate.
- Describe the whole of the next wave through to completion, not just its first
  task, with enough detail that the next session does not re-derive decisions
  you already made. Carry forward implementation constraints you discovered.
- Carry forward the HARD RULES above, plus any new one your wave earned.
- Carry forward THESE instructions for writing the handoff and the next prompt,
  so the protocol survives another hop.
- List what is awaiting Mariam, so the next session does not build on a guess.

## AWAITING MARIAM — do not build against a guess

Settled: everyone gets a free account and the full personal product; $0.99/year
buys the social tier, both publishing and viewing; "shop this look" and "find a
similar look"; search by general size, gender and age.

Still open, all in docs/product-direction-social.md:

1. Search by age needs a minors policy first. Coarse ranges, never exact ages;
   whether under-18s can publish at all; whether they are excluded from search
   entirely. Size and gender raise none of this — they are about clothes. Age
   lets adults search a photo feed of people by age, which is a child-safety
   surface, and belongs in the moderation model written before any schema.
2. If viewing is paid, how does anyone know the feed is worth $0.99? Nobody sees
   it before paying. Free trial, a sampler of public looks, or shareable links
   that open outside the app. Decide before building the paywall.
3. What is shareable — one outfit and a whole closet are different consent
   decisions.
4. Backend choice — Supabase approved in principle, gated on no production
   project or real data until Mariam opens it.

New and much smaller, from Wave 6:

5. **Is the wordmark Fraunces or Nunito?** It currently sets in Nunito because
   the serif is confined to display and title. It is the one word that is the
   brand, so there is a real case for the serif. W7-E is one line once decided.
