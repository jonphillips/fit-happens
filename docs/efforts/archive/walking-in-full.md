# Effort — Every mile walked counts, and the interval walk shows on Next Workout

**Status:** Ready · **Summary:** Activity's calendar shows each day's miles from all walking in Health, not just
walks recorded as workouts. Next Workout also shows the program's interval walk, so it appears beside A and B.
Two small dispatches: the miles, then Next Workout.

**Why:** Jon, 2026-12-06. (1) "On the calendar it only gives me credit for the miles from the longest walk of the
day. I was in New York City on Thursday and walked like 12 miles. I would like to see the full mileage that I walked
on a day." The calendar wasn't picking the longest walk. It added up only the walks he'd started as workouts on the
Watch, which was ADR-0004 D2's rule ("incidental daily walking stays out"). Most of the city walking was never a
workout, so it didn't count. The calorie chart counts everything, which is why that day looked right there.
Jon wants the whole day counted, so D2 changes for distance (amended below). (2) "For programs A and B, it was
recommended that I do some interval walking on the same day. It would be fun to see that on workout A and B." The
data is already there: `WorkoutOverview` carries `intervalWalk`. Only Next Workout doesn't draw it. The interval-walk
brief said "Nothing on Next Workout changes", and this reverses that.

**Decisions:** ADR-0004 D2 (amended 2026-12-06, below), PRODUCT.md § Next Workout and § Activity (amended in this
plan PR).

## Dispatch 1 — The calendar counts every mile

### Reading the distance (`HealthClient.swift`, `HealthKitClient.swift`)

- `HealthClient` gains `walkingDistance: (Date, Date, Calendar) async throws -> [HealthDailyDistance]`
  (`date`, `meters`). Build it the same way as `activeCalories`: an `HKStatisticsCollectionQueryDescriptor` over
  `.distanceWalkingRunning`, `.cumulativeSum`, anchored at the calendar's start of day, one-day intervals. Health's
  statistics merge the iPhone's and the Watch's samples, so a mile both counted isn't counted twice. Don't sum raw
  samples yourself.
- No new permission: `distanceWalkingRunning` is already in `readTypes` (ADR-0004 D1).
- Preview and test values as for `activeCalories`.

### The projection (`ActivityProjection.swift`, `ActivityScreenModel.swift`)

- `calendarDays` takes the daily distances, and `ActivityDay.walkingMiles` becomes that day's total walking
  distance in miles. A day with no distance sample, or a future day, stays `nil`. A day with only a few hundred
  feet still shows its miles, rounded to one decimal place as now. A day that rounds to "0.0 mi" shows no miles.
- **The walk icon doesn't change meaning.** `training` still comes from walking *workouts*, so the icon still
  says "a walk you recorded", and the number says how far you walked all day. A day with 12 miles and no
  recorded walk shows "12.0 mi" with no walk icon.
- `weeklySummary`'s miles become the sum of the daily totals over the same window, so the summary agrees with the
  cells. The walking workouts' own distances stop feeding the calendar and the summary.
- `ActivityScreenModel` loads the distances beside the calories, over the calendar's window, and clears them with
  everything else when access goes away.
- The chat export is unchanged: its walks are still workouts with their own miles and minutes (ADR-0006 D3).

### The screen (`ActivityScreen.swift`)

- The cell's layout doesn't change. More days now show a number, which is what Jon asked for.
- The cell's VoiceOver text says "X miles walked" for the number, so it's not read as the recorded walk's distance.
- Nothing else on Activity changes.

### Tests (Core, fixed UTC calendar)

The day's miles come from the daily distance, not from workouts. A day with distance and no walking workout shows
miles and `training == .neither` (or `.strength`). A day with a walking workout and no distance sample shows the walk
icon and no miles. A day under 0.05 mi shows none. Future days have none. The weekly summary's miles sum the daily
totals in the window and ignore days outside it. Update any existing test that fed miles through workouts.

### Verification and done when

`scripts/check-drift.sh`, per `docs/verification.md`, with the tests above. The HealthKit query is device-only; name
it in the PR as unverified. Then closeout (ADR-0005 D16), which adds the gate below and advances `NEXT_UP.md` to
Dispatch 2.

### Device gate (Jon, TestFlight build on the iPhone)

Open Activity. Thursday (the New York day) shows about 12 miles, close to the Fitness app's "Walking + Running
Distance" for that day. A day with a recorded walk still shows the walk icon. This week's "mi" in the summary
matches the days added up.

## Dispatch 2 — The interval walk shows on Next Workout

### What it shows (`WorkoutScreen.swift`, `ProgramImportScreen.swift`)

- When the program has an interval walk, Next Workout shows an **Interval walk** section **below Complete Workout**,
  so it's clear that completing the workout doesn't complete the walk. It has the walk's name, the plan text, the
  total minutes, and the notes, the same lines as on Program. It shows whichever workout is next, since the walk
  belongs to the program, not to one workout.
- Draw those lines with one shared view used by both screens, so the two can't drift. **Send to Watch** stays on
  Program only; Next Workout's section is read-only. A footer, "Send it to your Watch from Program", appears only
  when the walk has never been sent (`lastSentIntervalWalkFingerprint` is nil). Otherwise there's no footer.
- With no walk in the program, nothing changes.
- The walk isn't part of the completion: no snapshot, no rotation change, no check-off (ADR-0003 stands). No
  "walked today" mark either: whether Health can tell an interval walk from any other walk is still owed by the
  interval-walk gate's step 5.

### Tests

The model or overview test that Next Workout's overview carries the walk when the program has one and nil when it
doesn't, if one doesn't already exist. The shared view is SwiftUI only.

### Verification and done when

`scripts/check-drift.sh`. Then closeout (ADR-0005 D16), which adds the gate below and advances `NEXT_UP.md` to the
next brief in the queue.

### Device gate (Jon, TestFlight build on the iPhone)

Next Workout shows the interval walk under Complete Workout, with the same plan and minutes as Program. Complete the
workout: the next one (A or B) shows the walk too.
