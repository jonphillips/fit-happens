# Effort — A Watch workout completes the next workout, and Fix a workout can remove any entry

Status: Ready
Summary: A Watch strength workout completes the next workout automatically when the app
opens, with no offer to accept, and Fix a workout can remove any completion, not just the latest.

**Why:** Jon, 2026-12-08: "Why do I have to 'end' it in the app? Can't I just end it on my watch, you see I did a
workout, assume it was the next one up, and if I need to go back and correct later, no biggie." The offer (ADR-0004
D3) was there in case a strength workout wasn't the program, such as a class. That costs a tap after every workout
to guard against something that rarely happens. Jon would rather fix the rare case afterwards. Fixing it means
removing an entry that may not be the latest one (a class recorded as A, then a real B on top of it), so he asked for
Fix a workout to delete any entry.

**Decisions:** ADR-0004 D3 and ADR-0003 D3 (both amended 2026-12-08), PRODUCT.md § Next Workout and § Activity
(amended in this plan PR).

## Dispatch 1 — Build

### Auto-completion (`FitHappensCore`, `WorkoutScreenModel.swift`)

- **The rule is unchanged except for the tap.** The candidates are the ones `StrengthWorkoutCandidate` already picks:
  started after the floor (latest completion, latest program revision's `acceptedAt`, now − 14 days), ended by now,
  not linked, not dismissed. Oldest first.
- **Complete them all in one write.** After `refreshHealthWorkouts` loads the workouts, complete every candidate in
  order in a single `database.write`: pick the oldest, complete the next workout at its end with its
  `healthWorkoutID`, then pick again against the new latest completion, until none are left. Put the loop in Core
  (for example `WorkoutHistoryOperations.completeFromHealth(_ workouts:…)` built on `StrengthWorkoutCandidate.pick`),
  so it's one rule with one set of tests. Each completion snapshots the prescription that applies when it's written,
  as accepting the offer did.
- **No program, no completion.** As today, nothing happens without a current program.
- **The offer goes.** Remove `HealthWorkoutOffer`, `acceptHealthWorkoutButtonTapped`, and
  `declineHealthWorkoutButtonTapped`. Nothing new appears on Next Workout: the **Last done** line updating is the
  signal, and it's where an undo already lives.
- **The declined list becomes the dismissed list.** It stays in app storage, keeps its pruning, and now only gets
  entries from removals (below). Move its key into a shared `SharedKey` (like `.lastSentIntervalWalkFingerprint`) so
  `CompletionCorrectionsModel` can write to it. Keep reading the existing `fitHappensDeclinedHealthWorkouts` value
  so earlier declines still hold.

### Removing any completion (`CompletionCorrectionScreens.swift`, `CompletionCorrectionsModel.swift`)

- **Every row in Fix a workout can be removed,** not only the latest. Same destructive button and confirmation as
  today's undo, on every row. Call it "Remove" in the list, since "undo" only fits the latest one. The **Last done**
  screen keeps "Undo Workout A".
- **Removing a Watch-linked completion dismisses its Health workout.** Otherwise the next time the app opens, the
  workout is unlinked again and gets recorded again. When the removed completion has a `healthWorkoutID`, add it to
  the dismissed list with the workout's end date. That's the Health workout's end, which a completion that hasn't
  had its date changed already holds as `completedAt`. If the date was changed, use `completedAt` anyway: it only
  decides when the entry gets pruned. Do this in the same handler as the delete, both on Last done and in the list.
- **The rotation follows the latest remaining completion,** as it already does (`WorkoutOverview.make`). Removing
  an older entry doesn't change which workout is next. Removing the latest moves it back, as undo does today.
- `WorkoutHistoryOperations.undo` already deletes any completion by ID, items included. Rename it `remove` if that
  reads better. No schema change.

### Tests (Core)

- Two candidates after an A completion: one write records B at the first's end and A at the second's, both linked.
- A workout that started before the latest completion isn't recorded (a hand tap during the session, then the
  Watch ends it).
- A workout from before the latest program revision isn't recorded.
- A dismissed workout isn't recorded.
- Running it twice records nothing the second time.
- Removing a middle completion leaves the next workout unchanged; removing the latest moves it back.
- Model level, if the existing model tests reach that far: removing a linked completion, then loading the same
  workouts again, records nothing.

**Done when:**
- `scripts/check-drift.sh` passes, and the tests above exist.
- Closeout (ADR-0005 D16). The device gate, on Jon's iPhone with the TestFlight build: end a strength workout on the
  Watch, open the app, and Next Workout has already moved on, with **Last done** showing the Watch workout's time.
  Then in Fix a workout, remove an entry that isn't the latest. It's gone, the next workout doesn't change, and
  reopening the app doesn't bring it back.

**Notes.** Reads only; no change to Health permissions. Recording still happens only when the app comes forward:
HealthKit background delivery would record it with the app closed, but the rotation only matters when Jon looks at
Next Workout, so it's not worth the extra entitlement and code. A hand **Complete Workout** stays available and never
needs Health.
