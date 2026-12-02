# Effort — The program carries an interval walk, and the Watch runs it

**Status:** Ready · **Summary:** The program contract gains an optional interval walk ("Japanese walking": warm-up,
rounds of fast and easy minutes, cool-down). It's applied through the same review as the rest of the program,
shown on the Program tab, and given to the chat. A **Send to Watch** button hands it to the Watch's Workout app
through WorkoutKit, so Apple's app times the intervals, plays the tones, records the walk in Health, and credits
the rings. The app runs no timer and has no Watch app. Two dispatches: the data path, then Send to Watch.

**Why:** Jon, 2026-12-02. He wants to try interval walking training (Shinshu University: 3 minutes fast at
"somewhat hard", 3 minutes easy, five rounds, about four days a week). He wants **the app to own the plan**, so it
knows what the walk is, and the plan can grow with the rest of the program. A custom workout set up by hand on the
Watch would work, but the app wouldn't know about it, and neither would a chat.

**How it grows:** the same way as a working weight (ADR-0002, ADR-0006). A chat reads the plan and Jon's recent
walks, proposes a new program with, say, six rounds or 4-minute fast intervals, and Jon applies it. The app
computes no progression, and it doesn't nudge. PRODUCT.md's non-goals (goals, reminders, notifications,
automated progression advice) stand.

**Decisions:** ADR-0002 D1/D2/D3 (amended 2026-12-02), ADR-0004 D6 (new), ADR-0006 D3 (amended 2026-12-02),
PRODUCT.md (Program tab, non-goals).

## Dispatch 1 — The walk is part of the program

### Contract (`ProgramContract.swift`, `ProgramContractRules.swift`)

`ProgramContract` gains an optional top-level `intervalWalk`:

```json
"intervalWalk": {
  "name": "Interval walk",
  "warmupMinutes": 5,
  "fastMinutes": 3,
  "easyMinutes": 3,
  "rounds": 5,
  "cooldownMinutes": 5,
  "notes": "Fast = somewhat hard: talking is an effort."
}
```

- `name`, `fastMinutes`, `easyMinutes`, and `rounds` are required. `warmupMinutes`, `cooldownMinutes`, and `notes`
  are optional, and an absent warm-up or cool-down means none.
- Minutes are finite and greater than 0 (fractions allowed: 1.5 is 90 seconds). `rounds` is a whole number from 1
  to 20. A name that's empty once trimmed is an error. Each rule gets its own `ProgramContractError` case naming
  the field, so a chat's error message says what to fix.
- `workouts` stays required and non-empty. The walk sits beside the rotation, not in it: it's never "next",
  never completed by tap, and never advances anything.
- **The contract is the whole program.** A proposal without `intervalWalk` removes the walk. That's why
  `get_program` must carry it (below), so a chat that echoes the program back keeps it.
- The field is additive, so the marker stays `FH-PROGRAM: v1`, and every stored contract still means what it
  meant (it had no walk).
- `ProgramContractRules` documents the field and its rules in the paste instructions and in the MCP
  `instructions`. Keep `chatServerInstructions`' first 512 characters standing alone (ADR-0006 D6). The walk's
  paragraph goes after them.

### Storage (`Records.swift`, `Database.swift`, `cloudkit-expected-fields.txt`)

A new synced table, `intervalWalks`, a current-program table like `workouts`: id, name, warmupMinutes,
fastMinutes, easyMinutes, rounds, cooldownMinutes, notes. Apply keeps **at most one row**. A contract with a walk
updates the existing row in place, or inserts one if there's none. A contract without one deletes it. If sync ever
leaves two rows (two devices applying at once), readers take the one with the smallest `id` and the next Apply
deletes the rest, per `persistence-and-sync.md`.

It's a new table, so the CloudKit schema needs it before Production sees it (`persistence-and-sync.md`, the
schema-deploy steps). Add the fields to `cloudkit-expected-fields.txt` so `CloudKitExpectedFieldsTests` covers
them.

### Review and apply (`ProgramApplication.swift`, `ProgramImportScreen.swift`)

- The change set gains a walk change: **added**, **removed**, or **changed** with each changed field shown old
  → new ("Rounds 5 → 6", "Fast 3 → 4 min", "Notes changed"). An identical walk is no change.
- The review shows it as its own **Interval walk** section, after Workouts, only when there's a change. "No
  changes" anywhere in the review must account for the walk too.
- Apply writes the walk in the same transaction as everything else (ADR-0002 D3). Re-applying a stored revision
  restores its walk, or its absence, like any other part of the program.

### Program tab (`ProgramImportScreen.swift`, or wherever the program overview is drawn)

After the rotation's workouts, an **Interval walk** section when there is one: its name, and the plan written out
by one Core resolver, e.g. **"5 min easy · 5 × (3 min fast, 3 min easy) · 5 min easy"**, then **"40 min"** total
on its own line, then the notes in secondary text. With no warm-up or cool-down, that part is left out. Minutes
show as "1.5 min" when they're fractional. VoiceOver reads the same text. Nothing on Next Workout changes.

### Chat (`ChatExport.swift`, `FitHappensMCPServer.swift`)

- `get_program` gives `intervalWalk` in exactly the contract's shape, or leaves it out when there's none.
- Each walk in the export gains `minutes` (rounded to a whole minute, from the workout's start and end), so a
  chat can tell a 40-minute interval walk from a 15-minute stroll. Both fields are additive, so the export stays
  version 1.

### Tests (Core, fixed UTC calendar where dates matter)

Decode with a full walk, a minimal walk, and none. Each validation error, including rounds 0 and 21, minutes 0,
negative, and non-finite. Round-trip encoding leaves absent optionals out. The change set: added, removed, each
field changed, and unchanged. Apply inserts, updates in place, deletes, and collapses two rows to one. The
resolver's text with and without warm-up and cool-down, and with a fractional minute. The export includes the walk
and walk minutes. An MCP test that `get_program` echoes back as a contract that keeps the walk.

### Verification and done when

`scripts/check-drift.sh`, per `docs/verification.md`, with the tests above. Clean through it, then closeout
(ADR-0005 D16), which adds the gate below and advances `NEXT_UP.md` to Dispatch 2. Name in the PR that the
CloudKit schema deploy for `intervalWalks` is owed before a TestFlight build that writes it.

### Device gate (Jon, TestFlight build on the iPhone)

1. In a chat with Fit Happens access, ask for an interval walk to be added to the program (5 × 3 min fast /
   3 min easy, 5-minute warm-up and cool-down). The proposal reaches **Program → From Chat**.
2. The review shows an **Interval walk** section marked added, with its fields. Apply.
3. Program shows the walk written out, with "40 min".
4. Ask the chat for 6 rounds. The review shows only "Rounds 5 → 6". Apply.

## Dispatch 2 — Send to Watch

### What it does

On the Program tab's Interval walk section, a **Send to Watch** button. It builds a WorkoutKit custom workout
from the plan and presents WorkoutKit's preview sheet, where Jon adds it to the Workout app on his Watch. From
then on he starts it on the Watch like any other workout, and Apple's app does the rest: a tone and a tap at each
change between fast and easy, the walk in Health, and credit on the rings. Fit Happens sees it afterwards as an
ordinary walk (ADR-0004 D2).

### Building the workout (app target; WorkoutKit stays out of Core, which also builds for the Mac helper)

- `CustomWorkout`, activity `.walking`, location `.outdoor`, `displayName` the plan's name.
- Warm-up and cool-down as timed `WorkoutStep`s, when present.
- One `IntervalBlock` with two steps: `.work` for the fast minutes and `.recovery` for the easy minutes, each with
  a `.time(_, .minutes)` goal, iterated `rounds` times.
- No pace or heart-rate alerts. The tones at each interval are what Jon asked for.
- Wrap it in a `WorkoutPlan(.custom(…))` and present it with WorkoutKit's SwiftUI `workoutPreview` modifier.
  Confirm the API names against the iOS 27 SDK; the shape above is from WorkoutKit as of iOS 17. If the preview
  needs a paired Watch and none is there, the button explains that instead of failing quietly.
- Put the mapping from the Core plan to the values WorkoutKit needs (step durations in seconds, rounds) in one
  pure function, tested, so the WorkoutKit code only assembles them.

### Knowing when the Watch is out of date

The preview can't tell the app whether Jon tapped Add, so tapping **Send to Watch** records the plan's fingerprint
(the stored fields, hashed) in device-local storage (`@Shared(.appStorage)`), not the synced database. When the
current plan's fingerprint differs from the recorded one, the section says **"Changed since you last sent it"**
above the button. With no record, it says nothing. That's the whole reminder: no badge, no notification.

The preview adds a new copy and doesn't replace the earlier one, so an old version stays in the Workout app until
Jon deletes it there. That's accepted. If the SDK turns out to offer a way to replace it, raise it in the PR rather
than building it.

### Verification and done when

`scripts/check-drift.sh` with the mapping tests. The preview and everything on the Watch is device-only; name it
in the PR as unverified. Then closeout (ADR-0005 D16), which adds the gate below and advances `NEXT_UP.md` to the next brief in the queue.

### Device gate (Jon, TestFlight build on the iPhone, Watch on)

1. Program → Interval walk → **Send to Watch**. The preview shows warm-up, 5 × fast/easy, and cool-down with
   the right minutes. Add it.
2. On the Watch, the Workout app lists it. Start it, and let at least one fast/easy change happen: you hear a tone
   and feel a tap. End it, or finish the walk.
3. Back in Fit Happens, Activity shows the day as a walk with its miles.
4. Change the plan through a chat (6 rounds) and apply. Program says "Changed since you last sent it". Send
   again, and the message goes away.
5. Say whether the walk shows up in Health as one walking workout, and whether the intervals show as segments in
   the Fitness app. That decides whether Activity could later mark interval-walk days (open-questions).
