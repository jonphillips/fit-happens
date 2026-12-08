# Effort — A chat sees the Activity screen's miles and calories

Status: Ready
Summary: The chat export and `get_activity` gain each day's total miles and active calories, as the Activity
screen shows them. ChatGPT still reads only what the app chooses to export, never Health directly.

**Why:** Jon, 2026-12-08: "Does ChatGPT have access to all the health data that the app has access to? … does that
get caloric burn and other things that are represented in the Fit Happens mobile app?" It doesn't. The export was
set in ADR-0006 D3, before the calories chart (#52) and before walking-in-full (#59) made the Activity screen count
every mile walked. So a chat sees no calories at all, and it sees fewer miles than the app for the same week, because
it adds up walking workouts only. Jon asked whether a chat should read Health itself or see only what the app shows.
The answer: **the app stays the filter.** The helper runs on the Mac, Health lives on the phone, and the rule that has
held is that a chat sees what the app shows Jon. This closes the gap without changing that rule.

**Decisions:** ADR-0006 D3 and ADR-0004 D2 (both amended 2026-12-08 in this plan PR).

## Dispatch 1 — Build

### The export (`FitHappensCore/ChatExport.swift`)

- **A new field, `dailyActivity: [ChatDailyActivity]?`.** Each row has `day`, `miles`, `activeCalories`, and
  `partial`. It's optional so the helper still decodes an export written by an older app build, as
  `intervalWalk` did. The export stays version 1.
  - **`day`** is the phone's calendar day as a `yyyy-MM-dd` string, not a `Date`. A local midnight encoded as an
    ISO-8601 instant reads as the day before to anything west of UTC, and a chat has no way to tell (jon-platform
    `semantic-fidelity.md`).
  - **`miles`** is that day's total walking + running distance, from the same daily statistics the Activity calendar
    uses (ADR-0004 D2, amended 2026-12-06), rounded to two decimals. `nil` when Health has none.
  - **`activeCalories`** is that day's active energy, as the chart sums it, rounded to whole kcal. `nil` when Health
    has none.
  - **`partial`** is `true` only on the day the export was written, because that day isn't over. Leave it out of the
    JSON otherwise (omit `false`).
  - Leave out days with neither miles nor calories. Oldest first, from the export's 365-day cutoff through
    `generatedAt`.
- **`walks` doesn't change.** Workouts still carry `minutes`, which is how a chat tells an interval walk from a
  stroll. The daily miles are a separate total, so a walk's miles are inside its day's total, not on top of it.
- **`FitHappensChatExportBuilder.make`** takes `[HealthDailyDistance]` and `[HealthActiveCalories]` and builds the
  rows with its `calendar`, so it's tested in Core like the rest.

### Reading Health (`ChatAccessExportModel.swift`)

- **`readHealth` reads four things,** not two: walking workouts and body mass as today, plus `walkingDistance` and
  `activeCalories` over the same 365 days, with `Calendar.current`. These clients already exist; nothing new is
  added to `HealthKitClient` and no new permission is asked for.
- **Each read fails on its own.** Today one failure empties both reads. Make each one fall back to empty by itself,
  so a calories failure doesn't hide body weight. The program part is still written whatever Health does.

### The tool (`FitHappensMCP/…/FitHappensMCPServer.swift`, `FitHappensChatProjection`)

- **`get_activity`** returns a `days` array of the window's rows, alongside `walks`, `bodyMass`, and
  `latestBodyMass`. Filter by `day` against the window. No row cap is needed: the window is at most 365 days.
- **The description** becomes: "Read daily miles and active calories, walks, and body weight from Apple Health, as
  Fit Happens shows them. Miles count all walking and running in a day; walks are the walking workouts within it.
  The newest day may be partial."
- **"Nothing from Health yet."** shows only when all three lists are empty.
- An export without `dailyActivity` returns an empty `days` array, not an error.

### Tests (Core)

- The builder merges distance and calories by day; a day with only one of them has `nil` for the other; a day
  with neither is left out.
- Rounding: 2.346 mi reads 2.35; 412.6 kcal reads 413.
- The row for `generatedAt`'s day has `partial: true`; the encoded JSON of an earlier row has no `partial` key.
- `day` uses the builder's calendar: a sample at 23:30 local, in a calendar west of UTC, lands on its local day.
- A version-1 export without `dailyActivity` decodes, and `activity(_:days:)` gives an empty `days`.
- The projection keeps only rows inside the window.

**Done when:**
- `scripts/check-drift.sh` passes, and the tests above exist.
- Closeout (ADR-0005 D16). The device gate, on Jon's iPhone with the TestFlight build and the helper reinstalled
  (`install-mcp-helper`): tap **Refresh** under Chat Access, then ask ChatGPT for this week's active calories and
  miles. Both match the "This week" line on Activity, give or take what was added since the refresh.

**Notes.** Reads only; no new Health permission and no schema change. Strength workouts from Health stay out of
the export: since [watch-workout-completes](archive/watch-workout-completes.md) landed, a Watch workout becomes a completion,
so `get_history` already has it. [chat-access-export-refresh-adoption](chat-access-export-refresh-adoption.md) keeps
`readHealth` as it finds it, so whichever lands second rebases onto the other without a design change.
