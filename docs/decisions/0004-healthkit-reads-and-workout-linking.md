# ADR-0004 — HealthKit: narrow reads, and link the Watch workout instead of starting one

*Status: **proposed** — 2026-11-15, ratified by Jon merging the plan PR that adds it.*

Summary: The app reads walking workouts, strength workouts, their distance, and body mass from Health,
on demand, with no local copy. It doesn't start workouts. Jon keeps starting strength workouts on the
Watch, and the app links the resulting Health workout to the completion, completing the next
workout when one appears (amended 2026-12-08; it used to offer).

## Context

Jon starts a strength workout on the Watch today to record it in Apple's world, and asked whether
the app could start it. As far as we know, no public API lets an app start Apple's Workout app.
The only way is a Watch app of our own (HealthKit can launch it with a workout configuration),
which reverses a non-goal and would be the biggest piece of the app. Jon chose linking (2026-11-15).

## Decision

### D1 — Permissions

- **Read:** workouts, walking + running distance, body mass.
- **Write:** body mass only, for the scale (ADR-0005), requested when the scale arrives, not before.
- Nothing else: no sleep, HRV, VO₂ max, energy, or rings.

*Amended 2026-12-02, recording Jon's 2026-12-01 call ([active-calories](../efforts/archive/active-calories.md)):*
active energy is read too, summed per day for the Activity calendar's tint and chart. It shipped in #52
without this line.

*Amended 2026-12-08, Jon's call ([weekly-waist](../efforts/archive/weekly-waist.md)):* waist circumference is read **and
written**. Jon enters it weekly on Next Workout, and the app saves it to Health rather than to its own database, so
Health stays the one store and the app reads it back like body mass. It's the second write, and the only one before
the scale. Both go in the existing authorization request.

*Amended 2026-12-11, Jon's call ([scale](../efforts/archive/scale.md)):* the scale's writes are body mass **and body fat
percentage**, one each per weigh day (ADR-0005 D4, D5). Body fat is written, not read.

### D2 — Queries

- **Walks:** workouts of activity type `.walking` in the window. Distance comes from each workout's
  own statistics for walking + running distance, not from a separate distance-sample query, so
  nothing is counted twice and incidental daily walking stays out. Whether `.hiking` counts is open.
- **Strength:** workouts of `.traditionalStrengthTraining` and `.functionalStrengthTraining`.
- **Body weight:** the latest body-mass sample, read when the screen appears. No cache.
- All of it behind a `HealthClient` dependency with preview and test values.

*Amended 2026-11-19, Jon's call, with ADR-0006 D3:* one copy is allowed. The chat export carries
walks and body weight from the last 365 days, so a chat can weigh them. It's derived, overwritten on
each write, read only by the chat helper, and never read back by the app, which still reads Health on
demand.

*Amended 2026-12-06, Jon's call ([walking-in-full](../efforts/archive/walking-in-full.md)):* the Activity calendar's
miles, and the weekly summary's, are each day's **total** walking + running distance, summed by a daily
statistics query, which merges the iPhone's and the Watch's samples so nothing is counted twice. Incidental
walking now counts toward miles. A walking *workout* still decides the walk icon, and the chat export's walks
are still workouts with their own distance.

*Amended 2026-12-08, Jon's call ([chat-sees-activity](../efforts/archive/chat-sees-activity.md)):* the chat export also
carries the daily totals: each day's walking + running miles and active calories, as the Activity screen shows them
(ADR-0006 D3, amended the same day). Its walks are still workouts.

### D3 — Linking the Watch workout

When the app comes forward and Health has a strength workout that ended in the last 12 hours,
started after the latest completion, and isn't linked to one, the Next Workout screen offers:
"48-minute strength workout at 7:10 — mark Workout A done?" Accepting completes with completed-at
set to the workout's end and stores its UUID. Declining hides the offer for that workout. Completing
by hand stays available and never requires Health.

The Activity calendar counts a day as a strength day if it has a completion or any Health strength
workout; a day is marked once, however many it has.

*Amended 2026-11-16, while designing M2:* "started after", not "ended after". Tapping Complete by hand
during or just before ending the Watch session would otherwise leave that workout ending after the
completion, and the app would offer to mark the *following* workout done. An unlinked Health
strength workout (a class, a session off-program) now counts as a strength day too. "What have I been
doing" includes it, and the old "not both" only guarded against counting a day twice.

*Amended 2026-11-30, Jon's call ([watch-workout-window](../efforts/archive/watch-workout-window.md)):* no
12-hour limit. A Watch workout done on a day Jon didn't open the app was never offered. A candidate
now started after the latest of: the latest completion, the latest program revision's acceptance,
and 14 days ago. The oldest candidate is offered first, so missed sessions complete in rotation
order with their own dates, and the offer names the day when it wasn't today.

*Amended 2026-12-08, Jon's call ([watch-workout-completes](../efforts/archive/watch-workout-completes.md)):* no offer.
When the app comes forward, every candidate completes the next workout, oldest first, at its end, linked, in
one write. Jon would rather fix the occasional off-program session afterwards than tap after every workout.
The fix is to remove that completion (ADR-0003 D3, amended the same day), and removing a linked completion
dismisses its Health workout so it isn't recorded again. Background delivery isn't used: the rotation only
matters when Jon looks at Next Workout.

### D4 — Unknown access

Health never says whether read access was denied. Every Health-backed element has an empty state
that reads correctly either way ("Nothing from Health yet"), and nothing in M1's core loop depends on
Health.

### D5 — Not doing

Writing strength workouts to Health: the Watch already does that. A Watch app: revisit only if
starting the session on the Watch becomes a nuisance in practice.

### D6 — The interval walk is handed to the Watch, not run by the app

*Added 2026-12-02, Jon's call ([interval-walk](../efforts/archive/interval-walk.md)).* The program's interval walk
(ADR-0002) reaches the Watch through WorkoutKit: the app builds a custom walking workout and presents
WorkoutKit's preview, and Jon adds it to the Workout app. Apple's app times the intervals, sounds the changes,
records the walk in Health, and credits the rings. The app starts nothing, times nothing, and writes nothing to
Health, so D5 stands. The walk comes back as an ordinary walking workout under D2.

Considered and rejected: a Watch app of our own (D5); running the session on the iPhone, which iOS 26
allows, but then the tones come from a phone in a pocket, Watch heart rate and ring credit are uncertain, and
the app becomes a workout timer (PRODUCT.md non-goals); and `WorkoutScheduler`, which ties a workout to a date,
while Jon walks when it suits him.
