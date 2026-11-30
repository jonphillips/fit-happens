# Effort — Offer a Watch workout until it's linked

Status: Ready
Summary: Next Workout offers an unlinked Watch strength workout from any time since the last completion (up to 14 days back), oldest first, instead of only one that ended in the last 12 hours.

## Why

On 2026-11-27 Jon did a strength workout on the Watch and didn't open the app that day. The offer
only looks back 12 hours (ADR-0004 D3), so the workout was never offered and the rotation didn't
advance. Jon (2026-11-30): he shouldn't have to remember to open the app right after a workout.
ADR-0004 D3 is amended to match (2026-11-30).

## Dispatch 1 — Build

- **The window.** A strength workout is a candidate if it started after the *floor*, ended by now,
  and isn't linked or declined. The floor is the latest of these three:
  - the latest completion,
  - the latest program revision's `acceptedAt`, so a workout done under the old program isn't
    completed with the new program's prescription,
  - now − 14 days, which keeps the Health query bounded and stops a long gap from turning into a
    pile of offers.

  Replace the fixed 12 hours in `StrengthWorkoutCandidate.pick` and in
  `WorkoutScreenModel.refreshHealthWorkouts` with this floor. Compute it in Core (`pick` takes the
  revision date, or the floor itself) so the model and the tests share one rule.
- **Oldest first.** When there's more than one candidate, offer the earliest. Accepting it completes
  the next workout at that workout's end. The next candidate then started after the new latest
  completion, so it's offered for the following workout. Several missed sessions step through the
  rotation in order, with their real dates. This replaces "most recent wins", which only made sense
  inside 12 hours.
- **The offer names the day** when the workout wasn't today: "Thursday's 48-minute strength workout
  at 7:10 — mark Workout A done?" Yesterday reads "Yesterday's". Workouts more than six days old show
  the date ("Nov 20's"), or whatever reads naturally. Today's offer keeps its current text.
- **Declined IDs** are pruned once the workout ended before the floor, since they can never be
  offered again.
- **Tests (Core).**
  - A workout that ended three days ago, after the latest completion, is a candidate.
  - A workout that started before the latest completion isn't.
  - A workout that started before the latest program revision's `acceptedAt` isn't.
  - A workout older than 14 days isn't (boundary included, as the 12-hour test does today).
  - With two candidates, the earlier is picked; after completing at its end, the later one is.
  - Linked and declined workouts stay excluded.

**Done when:**
- `scripts/check-drift.sh` passes, and the tests above exist.
- Closeout (ADR-0005 D16). The device gate, on Jon's iPhone with the TestFlight build: after a Watch
  strength workout, open the app the next day or later. Next Workout offers it with the day named,
  and Mark done records it with the workout's end time.

**Notes.** Reads only; no change to the Health permissions or the Activity calendar, which already
counts any Health strength workout. A hand completion stays available and never needs Health.
