# Effort — Owed device passes become tests where no device is needed

Status: Ready
Summary: Six of the eight owed lines include steps that pass or fail on one device with local data: plan composition, week sums, next-workout logic, sample dedupe, the chat export's numbers. Each such step gets a test that asserts it, or cites one that already does. Once all of a line's listed steps are covered, the line shrinks to what only the Watch, Health, the scale or a real model proves. walking-in-full Dispatch 2 goes entirely. No app code changes.

Implements: jon-platform `docs/agent-collaboration.md` § Device gates, "A step a test can prove leaves the gate"
(jon-platform #381). Model: yes-chef's `gates-to-tests` brief (23 lines to 18). Branch per `start-dispatch`.
Origin: Jon, 2026-12-21: "I don't want us to artificially prune device passes that need doing … let's see how many
passes we can eliminate with tests." Fit Happens was missed in the first round (status sweep, 2026-12-22).

## Decisions pinned in this plan

1. **The test layer that fits.** Logic goes in `FitHappensCore/Tests/FitHappensCoreTests/`, the chat export and
   `get_activity` in `FitHappensMCP/Tests/` or `FitHappensInboxKit/Tests/`, whichever holds the code. HealthKit and
   WorkoutKit stay behind their existing dependency clients; a test drives the client's test value, never the store.
2. **Cite or write, claim by claim.** For each lettered claim below, cite an existing test whose assertion is that
   claim (`file:line`), or write one. A test that covers the area but doesn't assert the claim doesn't count. Every
   fixture is invented: no real weights, distances or dates from Jon's Health data.
3. **A failing test is a bug, not a fix.** If a new test fails against `main`, leave app code alone, leave that test
   out, keep the line whole, and record it with `closeout --bug` (until jon-platform's `bugs-have-a-home` lands,
   write it in `docs/bugs.md` under `## Open` by hand, in that brief's D1 shape).
4. **A line changes only when all its claims are covered,** to its **Remaining** text exactly; a line with no
   Remaining text is deleted. The run sheet's matching steps follow: a step whose every check is covered goes, a
   step with some left keeps only those, and the other steps keep their numbers. One `DONE-LOG.md` entry lists each
   changed line and the tests that cover it.

## The lines

- **interval-walk Dispatch 2.** (a) The plan sent to the Watch is warm-up, five fast/easy rounds, cool-down, as the
  preview shows it (assert the built `WorkoutPlan`'s blocks). (b) After changing to six rounds, sending again shows
  the changed-plan message.
  **Remaining:** `- **interval-walk Dispatch 2:** On iPhone with Watch paired, open Program > Interval walk > Send to Watch → add and start it on Watch → the interval tone and tap come at each change, and the walk shows in Activity. Say whether Health shows one walking workout and Fitness shows the intervals as segments; that answer decides whether Activity could mark interval-walk days. ([brief](efforts/archive/interval-walk.md))`
- **walking-in-full Dispatch 1.** (a) A day with a recorded walk shows the walk icon. (b) The week summary's "mi"
  equals the days' distances added up.
  **Remaining:** `- **walking-in-full Dispatch 1:** On a TestFlight build, open Activity → Thursday (the New York day) shows about 12 miles, close to the Fitness app's Walking + Running Distance for that day. ([brief](efforts/archive/walking-in-full.md))`
- **walking-in-full Dispatch 2.** (a) Next Workout shows the interval walk under Complete Workout with the same plan
  and minutes as Program. (b) Completing the workout advances to the next (A or B), which shows the walk too.
  **Remaining:** none; the line goes.
- **watch-workout-completes.** (a) A Health strength workout that ends after the last completion advances Next
  Workout, and Last done shows its end time. (b) In Fix a workout, removing a non-latest completion leaves the next
  workout unchanged. (c) The removal survives a reload from the database.
  **Remaining:** `- **watch-workout-completes:** On the iPhone with the TestFlight build, end a strength workout on the Watch and open Fit Happens → Next Workout advances and Last done shows the Watch workout's time. ([brief](efforts/archive/watch-workout-completes.md))`
- **weekly-waist.** (a) The check-in is due from Wednesday until a waist is saved or the week is skipped. (b) Activity
  → Body shows the latest waist sample's value and date. (c) `get_activity` reports the same waist from the export.
  **Remaining:** `- **weekly-waist:** TestFlight build on Jon’s iPhone: open Fit Happens on Wednesday → Health asks for Waist Circumference; tap Save → the check-in closes and Health shows the waist sample; tap Refresh in Chat Access → ChatGPT’s get_activity reports it. ([brief](efforts/archive/weekly-waist.md))`
- **scale.** (a) A second reading the same day writes no second Health sample. (b) Another person's reading writes
  none. (c) Activity shows the weight from a Fit Happens sample.
  **Remaining:** `- **scale:** At home, with the mini's listener installed (setup, below). Step on barefoot; restart the mini and step on barefoot again; tell the architect, who reads the two `fhreading` files in the Inbox (scale weight in kg, nonzero bodyFatPercent). Then on Jon's iPhone with a TestFlight build of `ba4436b` or later: grant Weight and Body Fat Percentage, step on barefoot, open Fit Happens → Health shows Fit Happens weight and body fat. ([brief](efforts/archive/scale.md))`

**chat-sees-activity** and **CloudSyncKit SQLiteData upgrade** stay as they are: a real model round trip and sync.

## Done when

- The PR body has one row per lettered claim: the line, the claim, the test (`file:line`), **existing** or **new**.
  Uncovered claims and bugs follow it.
- `docs/device-passes.md` and its run sheet reflect D4 exactly; `DONE-LOG.md` has the entry.
- `scripts/verify` passed, and `ran --required` passes (closeout runs it).
- No file under `FitHappens/`, `FitHappensCore/Sources/`, `FitHappensMCP/Sources/`, `FitHappensInboxKit/Sources/` or
  `FitHappensScaleListener/` changed.

## Out of scope

- Fixing anything a failing test exposes. It goes in `docs/bugs.md` and gets its own brief.
- New dependency seams over HealthKit or WorkoutKit. A claim that needs one stays uncovered, and the PR says so.

## Dispatch ledger

- [x] Dispatch 1 — every line above
