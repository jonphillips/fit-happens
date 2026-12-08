# Effort — Wednesday's waist goes into Health from Next Workout

Status: Ready, after [chat-sees-activity](archive/chat-sees-activity.md)
Summary: From Wednesday until it's done, Next Workout asks for this week's waist. Saving writes a waist
circumference sample to Apple Health, Activity shows the latest one, and the chat export carries them, so a
chat can weigh waist beside body weight.

**Why:** Jon, 2026-12-08: "Every Wednesday morning I would like to enter my waist measurement … in the Fit
Happens app, not in the Apple Health app, just because I'll actually remember to do it and the UI will be less
confusing … I want ChatGPT to be able to pull the activity, including my waist measurement, and use that to
evaluate how I'm doing on the program."

**Calls made here (Jon ratifies by merging the plan PR):**

- **The measurement lives in Health, not in the app's database.** Health has a waist circumference type. Writing
  there keeps "Health is read, never mirrored": the app reads waist back the way it reads body mass, and the scale
  will write body mass the same way (ADR-0005). A synced table of our own would be a custom store of Health data
  (a PRODUCT.md non-goal), and the Health app would never see it. It's a second write, so ADR-0004 D1 is amended.
- **It shows in the app, not as a notification.** Jon opens Fit Happens anyway; that's why he'll remember. The
  row appears on Next Workout from Wednesday until it's saved or skipped. "Goals, reminders, or notifications"
  stays a non-goal. If he finds he misses it, a Wednesday notification is a later, separate call.
- **Units are inches.** Pounds stay pounds; waist is the one length.

**Decisions:** ADR-0004 D1 and ADR-0006 D3 (both amended 2026-12-08 in this plan PR).

## Dispatch 1 — Build

Builds on [chat-sees-activity](archive/chat-sees-activity.md)'s export and `readHealth`; start after it merges.

### When it's due (Core, `WaistCheckIn`)

- **The week starts Wednesday at 00:00 local.** `WaistCheckIn.weekStart(containing: now, calendar:)` is the most
  recent Wednesday's start, today's if today is Wednesday.
- **Due** when the latest waist sample is earlier than that week start (or there is none), and the week hasn't
  been skipped. Monday and Tuesday still belong to the previous Wednesday's week, so a week skipped entirely asks
  again the next Wednesday, never twice.
- **Skipped** is device-local: `@Shared(.appStorage("waistSkippedWeek"))` holds the skipped week's `yyyy-MM-dd`.
  It isn't synced; it only hides the row on this phone.
- Pure functions with an injected calendar, tested in Core.

### Reading and writing Health (`HealthClient`, `HealthKitClient.swift`)

- **New on `HealthClient`:** `latestWaist() -> HealthWaist?`, `waistSamples(start, end) -> [HealthWaist]`, and
  `saveWaist(inches, date) throws`. `HealthWaist` holds `inches` and `date`. Preview and test values as the others.
- **Permissions:** add `HKQuantityType(.waistCircumference)` to the read types, and to a new share set that holds
  only it. Both go in the existing request, so the coordinator asks once more because the set changed: one Health
  sheet, read and write together. Body mass stays read-only until the scale (ADR-0005).
- **The sample:** `HKQuantitySample` of `.waistCircumference` in `.inch()`, start and end at the save time, with
  `HKMetadataKeySyncIdentifier` set to a fresh UUID, `HKMetadataKeySyncVersion` 1 (ADR-0005 D5's pattern), and
  `HKMetadataKeyWasUserEntered` true.
- **`NSHealthUpdateUsageDescription`** in `project.yml` becomes: "Fit Happens saves the waist measurement you enter
  to Health. It writes nothing else."
- **A failed save** shows its error under the row and keeps the value. If writing is denied, the text says:
  "Fit Happens can't write to Health. Turn on Waist Circumference in Settings → Health → Data Access & Devices →
  Fit Happens."

### Next Workout (`WorkoutScreen`, `WorkoutScreenModel`)

- **When due, a "Waist this week" section sits above the workout.** The value starts at the latest waist (or
  36.0 in with none), shown large with − and + in 0.25 in steps, like the weight steppers. Tapping the number lets
  him type it (decimal pad). **Save** writes it; **Not this week** records the skip. Either way the section goes.
- **Accept 20–60 in.** Outside that, Save is disabled.
- The model reads `latestWaist()` when the screen appears, beside its other Health reads. A failed read means not
  due: never ask on a read error.
- Saving doesn't touch the rotation or the database.

### Activity (`ActivityScreen`, `ActivityScreenModel`)

- **The Body weight section becomes "Body"**: the latest body weight row, then a latest waist row ("37.25 in",
  its date) read when the screen appears, with the same "Nothing from Health yet." treatment.
- **The waist row opens the same entry** (a sheet with the stepper and Save), for a week he skipped or a second
  try. A wrong entry is deleted in the Health app; the app doesn't delete samples.

### The export and the tool

- **`waist: [ChatWaist]?`** on the export, optional so older exports decode; the export stays version 1. Each row
  has `day` (`yyyy-MM-dd`, the builder's calendar, as `dailyActivity` does) and `inches` (two decimals). Every
  sample in the 365 days, oldest first; two on one day are both kept, since the later one is usually a correction.
- **`readHealth`** reads `waistSamples` over the same window, failing on its own like the others.
- **`get_activity`** returns `waist` (in the window) and `latestWaist`. The description gains: "Waist circumference
  in inches, entered weekly on Wednesdays." "Nothing from Health yet." shows only when every list is empty.

### Tests (Core)

- `weekStart`: on a Wednesday it's that day's midnight; Tuesday gives the previous Wednesday; a Wednesday 00:30
  sample counts for that week.
- Due: no sample → due; a sample since this Wednesday → not due; on a Monday, a sample from the Wednesday before →
  not due; the skipped week matches → not due; the next Wednesday, the skip no longer applies.
- The export builder's `waist` rows: day from the builder's calendar west of UTC, rounding, order.
- An export without `waist` decodes, and `activity(_:days:)` gives an empty `waist` and no `latestWaist`.
- The projection keeps only rows inside the window.

**Done when:**
- `scripts/check-drift.sh` passes, and the tests above exist.
- Closeout (ADR-0005 D16). The device gate, on Jon's iPhone with the TestFlight build, on a Wednesday: the Health
  sheet asks once for Waist Circumference; the section is on Next Workout; Save makes it go and the Health app shows
  the sample from Fit Happens; Activity's Body section shows it; after **Refresh** under Chat Access (helper
  reinstalled), ChatGPT reports the same waist.

**Notes.** No schema change, no CloudKit change. Body mass from the scale is a separate write under ADR-0005 and
isn't built here. A waist entered in the Health app counts the same as one entered here, so until this ships,
Wednesday's measurement can go into Health and the app will pick it up.
