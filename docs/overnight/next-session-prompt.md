# Ready-to-paste prompt for the next session

Copy everything below the line.

---

You are continuing work on Lumii at `/Users/mariamhusain/Desktop/sidequests/lumii`,
branch `mariam/wave4-wardrobe-memory`.

Read these, in this order, and only these:

1. `AGENTS.md`
2. `CLAUDE.md`
3. `docs/overnight/handoff-2026-08-26-1800.md` — current verified state
4. `docs/overnight/queue.md` — the Wave 6 section is the work
5. `docs/product-direction-social.md` — where Lumii is going, and what it collides with
6. `docs/product-decisions.md` — confirmed decisions vs. open questions
7. `docs/ui-direction.md` — lowercase language, the two accent tokens

Load anything else only if the task needs it. `docs/` is now tracked in git, so
everything above is in the repo.

## STATE

**Wave 5 (acceptance) is complete.** All six queue items closed.

- **429 unit tests, 0 failures, 0 skipped**
- **8 UI tests, 1 skipped, 0 failures** (the skip is the screenshot harness, gated)
- **60.37% app line coverage**
- `git diff --check` clean, `project.pbxproj` unmodified
- Everything committed and pushed to personal `origin`; **not merged into `main`**

Wave 5 closed the three debts carried since Wave 1 — dark mode, AX5 Dynamic
Type, VoiceOver — plus Reduce Motion, and found eight real defects doing it.
27 review screenshots are in `docs/overnight/review/wave5/` (not in git; ~13MB
of PNGs, regenerable).

## TASK

Execute **Wave 6**. Write the plan into `docs/overnight/wave6-plan.md` **before
any code**, per `WAVE_WORKFLOW.md` and `AGENTS.md`: verified base commit, user
journeys and acceptance criteria, privacy and out-of-scope boundaries, TDD
milestones with their intended tests, and the commit plan.

Start with **W6-A, image-led navigation for lookbooks and closet.** Mariam asked
for this directly. Two things to get right:

- Captured pieces already carry `images`; the fictional sample closet carries
  none. The placeholder state is therefore half the design, not an afterthought
  — most people's first run is the sample closet.
- It must not become a generic flat-card grid. Read `ui-direction.md` first:
  garments are real objects on paper, with soft shadow and restrained motion.

Then W6-B (editable style system + outfit pre-mortem), W6-C (weather behind a
fixture provider), W6-D (privacy sweep as a standing gate item).

## HARD RULES

- **Never weaken or delete a test assertion to get green.** If one looks flaky,
  find out why — a previous session deleted a correct assertion instead of
  fixing a timing bug and it hid a real problem. *Strengthening* a weak
  assertion is encouraged; Wave 5 did it to the Reduce Motion test, which had
  been comparing two `String(describing:)` values and asserting only that they
  differed.
- **Never report a test as passing unless you ran it and watched it pass.**
  Record the actual numbers.
- **Watch a new regression guard fail before you trust it.** Wave 5 reverted the
  fix, watched the test fail with the real number, and restored. A guard nobody
  has seen fail is not a guard.
- **Do not ship a measurement you do not trust** — but check your own test
  first. Wave 5 wrongly concluded that a SwiftUI trait "does not propagate";
  the real cause was four views capturing the same object by reference and all
  rendering the same state. Read the handoff's "Two corrections" section.
- **Do not write a guess into a handoff as if it were a finding.** Wave 5 did
  that twice and had to correct both.
- Every word Lumii writes on screen is lowercase, **including VoiceOver labels**.
  `CopyStyleTests` and `AccessibilityLabelTests` enforce the checkable part. The
  person's own words and system-formatted dates keep their capitalisation;
  accessibility *identifiers* are test hooks and keep theirs.
- An accent is two tokens: `accentFill` (a surface, 3:1) and `accentInk` (text,
  4.5:1). Do not merge them back.
- **Privacy boundary unchanged:** no network, analytics, accounts, sync,
  calendar, location, retailer, or body/face/pose data. The confirmed social
  direction does **not** license breaking this. Do not resolve its open
  questions by editing the non-negotiables — that is Mariam's decision.
- Never hand-edit `project.pbxproj`. Xcode reformats it on build; revert before
  finishing.

## VALIDATION

```
xcodebuild -project Lumii.xcodeproj -scheme Lumii \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:LumiiTests -parallel-testing-enabled NO test
xcodebuild ... -only-testing:LumiiUITests -parallel-testing-enabled NO test
git diff --check
```

To review screens under a condition — the harness walks all nine and attaches a
screenshot of each:

```
xcrun simctl ui booted appearance dark
xcrun simctl ui booted content_size accessibility-extra-extra-extra-large
TEST_RUNNER_LUMII_REVIEW=1 xcodebuild ... \
  -only-testing:LumiiUITests/AppearanceReviewTests \
  -resultBundlePath /tmp/review.xcresult test
xcrun xcresulttool export attachments --path /tmp/review.xcresult --output-path /tmp/shots
```

The `TEST_RUNNER_` prefix is required — plain env vars do not reach the runner
in the simulator. **Reset `content_size large` and `appearance light`
afterwards**, or the next gate run is measuring a different app. The harness is
excluded from normal runs on purpose: run back to back with the rest of the
suite it timed the test runner out twice.

Coverage, when you want it:
```
xcodebuild ... -enableCodeCoverage YES -resultBundlePath /tmp/cov.xcresult test
xcrun xccov view --report --only-targets /tmp/cov.xcresult
```

## WHEN YOU STOP

Stop at a good boundary — tree compiles, tests pass, work committed — before you
are forced to. Never stop mid-wave with a broken build. Then produce all three:

1. A timestamped handoff at `docs/overnight/handoff-YYYY-MM-DD-HHMM.md` with
   numbers you actually observed, what was decided, what remains, and what is
   parked for Mariam. If it corrects an earlier handoff, say so explicitly at
   the top.
2. An updated `docs/overnight/queue.md`.
3. A ready-to-paste prompt for the session after yours, naming exactly which
   docs to read first, and **carrying this handoff protocol forward**.

## TWO THINGS AWAITING MARIAM

Do not build against a guess on either; ask if it blocks you.

1. **Is the free tier still fully local and account-free?** The strongest
   reading of "free for individual" is that someone who never pays never has an
   account and no data leaves their device.
2. **What does the $0.99 buy — publishing, viewing, or both?** If viewing is
   free and publishing is paid, the feed is supplied by a paying minority; if
   viewing is paid, a million downloads is much harder. This changes the product
   design, not just the price.
