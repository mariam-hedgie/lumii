# Ready-to-paste prompt for the next session

Copy everything below the line.

---

You are continuing work on Lumii at `/Users/mariamhusain/Desktop/sidequests/lumii`,
branch `mariam/wave4-wardrobe-memory`.

Read these, in this order, and only these:

1. `AGENTS.md`
2. `CLAUDE.md`
3. `docs/overnight/handoff-2026-08-26-1700.md` — current verified state
4. `docs/overnight/queue.md` — the Wave 6 section is the work
5. `docs/product-direction-social.md` — where Lumii is going, and what it collides with
6. `docs/product-decisions.md` — confirmed decisions vs. open questions
7. `docs/ui-direction.md` — lowercase language, the two accent tokens

Load anything else only if the task needs it.

## STATE

Wave 5 (acceptance) is complete. **426 unit tests, 0 failures, 0 skipped** and
the UI suite green on iPhone 17 Pro. `git diff --check` clean.
`Lumii.xcodeproj/project.pbxproj` unmodified. Everything is committed; the
branch is on personal `origin` and **not** merged into `main`.

Wave 5 closed the three debts carried since Wave 1 — dark mode, AX5 Dynamic
Type, VoiceOver — plus Reduce Motion. Screenshots for all three conditions are
in `docs/overnight/review/wave5/`.

## TASK

Execute **Wave 6**. Write the plan into `docs/overnight/wave6-plan.md` **before**
any code, per `WAVE_WORKFLOW.md` and `AGENTS.md`: verified base commit, user
journeys and acceptance criteria, privacy and out-of-scope boundaries, TDD
milestones with their intended tests, and the commit plan.

The queue lists five items. Suggested order:

- **W6-C** first — small, and it is a visible dark-mode defect: the closet's
  search field is a stock `.roundedBorder` `TextField` and renders pure black
  against the warm charcoal ground. Likely the same on Search. Needs a
  Lumii-token search field component.
- **W6-B** — close the AX5 dock coverage gap. Read the "Known gap" section of
  the 17:00 handoff first: a first attempt was written and **removed** because
  the content-size trait does not propagate to a hosted dock and every state
  returned identical numbers at `.large` and AX5. Do not re-add that test
  without a measurement that demonstrably responds to type size.
- **W6-A** — image-led navigation for lookbooks and closet, requested by
  Mariam. Real captured pieces already carry `images`; the fictional sample
  closet carries none, so the placeholder state is half the design. Must not
  become a generic flat-card grid — see `ui-direction.md`.
- **W6-D** privacy/security sweep, **W6-E** refresh the two stale docs.

## HARD RULES

- **Never weaken or delete a test assertion to get green.** If an assertion
  looks flaky, find out why — a previous session deleted a correct assertion
  instead of fixing a timing bug and it hid a real problem. Strengthening a weak
  assertion is encouraged; Wave 5 did it to the Reduce Motion test.
- **Never report a test as passing unless you ran it and watched it pass.**
  Record the actual numbers.
- **Do not ship a test whose numbers you do not trust.** Wave 5 removed one
  rather than leave a measurement that did not measure. Say so when you do.
- Every word Lumii writes on screen is lowercase — including VoiceOver labels.
  `LumiiTests/CopyStyleTests.swift` and `LumiiTests/AccessibilityLabelTests.swift`
  enforce the checkable part. The person's own words and system-formatted dates
  keep their capitalisation; accessibility *identifiers* are test hooks and keep
  theirs.
- An accent is two tokens: `accentFill` (a surface, 3:1) and `accentInk` (text,
  4.5:1). Do not merge them back.
- **Privacy boundary unchanged for this wave:** no network, analytics, accounts,
  sync, calendar, location, retailer, or body/face/pose data. The confirmed
  social direction does **not** license breaking this — see
  `docs/product-direction-social.md`, and do not resolve its open questions by
  editing the non-negotiables. That is Mariam's decision.
- Never hand-edit `project.pbxproj`. Xcode reformats it on build — revert it
  before finishing.

## VALIDATION

```
xcodebuild -project Lumii.xcodeproj -scheme Lumii \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:LumiiTests -parallel-testing-enabled NO test
xcodebuild ... -only-testing:LumiiUITests -parallel-testing-enabled NO test
git diff --check
```

To review a screen under a condition, `LumiiUITests/AppearanceReviewTests`
walks all nine screens and attaches a screenshot of each:

```
xcrun simctl ui booted appearance dark
xcrun simctl ui booted content_size accessibility-extra-extra-extra-large
xcodebuild ... -only-testing:LumiiUITests/AppearanceReviewTests \
  -resultBundlePath /tmp/review.xcresult test
xcrun xcresulttool export attachments --path /tmp/review.xcresult --output-path /tmp/shots
```

Reset with `content_size large` and `appearance light` afterwards, or the next
full UI run is measuring a different app.

## WHEN YOU STOP

Stop at a good boundary — tree compiles, tests pass, work committed — before you
are forced to. Never stop mid-wave with a broken build. Then produce all three:

1. A timestamped handoff at `docs/overnight/handoff-YYYY-MM-DD-HHMM.md` with
   numbers you actually observed, what was decided, what remains, and what is
   parked for Mariam.
2. An updated `docs/overnight/queue.md`.
3. A ready-to-paste prompt for the session after yours, naming exactly which
   docs to read first, and **carrying this handoff protocol forward** so the
   next session does the same.

## ONE THING TO RAISE WITH MARIAM EARLY

`docs/` is in `.gitignore`. Only two doc files are tracked. The charter,
`product-decisions.md`, `ui-direction.md`, `queue.md`, the new
`product-direction-social.md`, and **every handoff** exist only on that disk,
not in version control. The handoff protocol assumes they survive. Ask whether
to start tracking `docs/` before writing more of them.
