# Effort — The Activity calendar shows effort: active calories each day

**Status:** Ready · **Summary:** Activity reads each day's active calories from Health. Calendar days are tinted
by them, light to deep in one color, under the existing workout icons. Below the calendar, a bar chart shows the
four weeks' daily calories with a 7-day average line, and a weekly line compares this week with last. One new
Health read permission. No schema, sync, or chat-export change.

**Why:** Jon, 2026-12-01: the calendar "is pretty boring right now"; he wants "some sign of level of exertion"
that's "fun and rewarding to see", with the ebb and flow visible. He chose active calories over Apple's Effort
score because Effort needs strength sessions rated by hand on the Watch, which is load he doesn't want.
Active calories need nothing from him, and every day has a value, rest days included.

**Later, not here:** strength volume (pounds moved per session, from `CompletionItem`'s loads) and the body-weight
trend on the same timeline. Adding active calories to the chat export is a format change; leave it out.

## Data

1. **Health read** (`FitHappens/HealthKitClient.swift`): add `HKQuantityType(.activeEnergyBurned)` to
   `readTypes`, and a client method returning each local day's sum in kilocalories for a date range, with an
   `HKStatisticsCollectionQuery` (`.cumulativeSum`, daily interval anchored at local midnight from the injected
   `calendar`). A day with no samples has no entry, which is different from 0.
2. **Range:** the calendar's four weeks plus the six days before them, because the first days' 7-day average
   needs them.
3. **Usage text** (`project.yml`, `NSHealthShareUsageDescription`): "Fit Happens reads your workouts, walking
   distance, active calories, and body weight to show recent activity and effort and to link Watch workouts to
   your program."
4. **Permission on existing installs:** adding a type returns the request status to "should request", so the
   existing `HealthAccessSection` flow offers Connect to Health once, and Health's sheet shows only the new type.
   That's intended. Don't add a separate prompt. Health never says whether a read was denied, so denied looks
   like no data: days stay untinted and the chart shows the empty state below.

## Logic (`FitHappensCore`, tested)

Pure functions beside `ActivityProjection`, so the screen only draws:

- **`ActivityDay` gains `activeCalories: Double?`** (nil = no data).
- **Bucket** a day 0–4 from fixed edges in one place: none or no data → 0; under 250 → 1; under 500 → 2; under
  750 → 3; 750 or more → 4. The edges are a guess at Jon's range, kept as named constants so one PR can tune
  them after he sees his data.
- **7-day average**, trailing: the mean of that day and the six before it, over the days that have data. Days
  with no data are skipped, not counted as 0. Not drawn for a day whose window holds fewer than four days of
  data.
- **Weekly summary:** this week so far against **the same days of last week** (Sunday to today versus last Sunday
  to last week's same weekday), so a Tuesday isn't compared with a whole week. Carry: calories, strength
  sessions, walking miles, and the calorie change as a whole percent, or nil when last week has no data.
- **Tests:** bucket edges (249, 250, 750, nil), the average with gaps and the four-day minimum, the summary on a
  Sunday, midweek, and with an empty last week, all with a fixed UTC calendar.

## Look (`FitHappens/ActivityScreen.swift`)

The color rules come from the house data-visualization guidance: one hue, light to dark, for an amount; dark mode
gets its own steps, not an inverted copy; and color is never the only carrier of a value.

### Calendar tint

- Each `CalendarDayCell` gets a rounded-rectangle background (corner radius 8) filled by bucket. Bucket 0 and
  future days stay untinted. The day number, icons and miles stay as they are.
- **One blue ramp**, the reference palette's sequential hue. Assign by color scheme:

  | Bucket | Light fill | Light text | Dark fill | Dark text |
  |---|---|---|---|---|
  | 1 | `#b6d5f8` | primary | `#0f4a96` | white |
  | 2 | `#6aabf1` | primary | `#2370cd` | white |
  | 3 | `#2370cd` | white | `#519ced` | black |
  | 4 | `#1757ac` | white | `#9dc8f7` | black |

  In dark mode a low bucket sits close to the background and a high one is brightest, so "more" always reads as
  more prominent. Icons take the same text color as the numbers in their cell. Every text and fill pair here is
  at least 4.9:1. Keep it at 4.5:1 or better if a step changes.
- **A second key line** under the existing Strength / Walk / Both key: "Less", the four swatches, "More". Each
  swatch gets an accessibility label with its range ("250 to 499 calories").
- **VoiceOver:** each day's label adds its calories ("Tuesday, November 24: walk, 3.1 miles, 512 active
  calories"), so the tint is never the only way to get the number.

### Effort chart

A new section after the calendar, titled **Active calories**, with Swift Charts:

- **One bar per day** for the calendar's days, all one color (light `#2370cd`, dark `#519ced`). Height carries
  the amount, so the bars aren't also tinted by bucket. Bars are thin, with a small gap between them and the top
  corners rounded (about 4 pt), sitting on the baseline. Days with no data get no bar, and future days are left
  empty.
- **Today's bar** is drawn at reduced opacity, since the day isn't over.
- **The 7-day average** is a `LineMark` on the same axis (same unit, so one axis), 2 pt, in the secondary label
  color, with a direct label "7-day avg" at its right end. No legend box: the title names the bars and the label
  names the line.
- **Axes stay quiet:** a few y gridlines in a faint separator color, kcal values on the y-axis, and week starts on
  the x-axis.
- **Tap or drag to inspect** (`chartXSelection`): a callout with the date, that day's calories ("so far" for
  today), and the 7-day average. This replaces hover on a touch screen.
- **VoiceOver:** each bar is labeled with its date and calories.
- **Empty state:** when no day in range has data, say "No active calories in Health for these weeks" in
  secondary text, with no empty chart frame.

### Weekly line

Under the chart, one row: **"This week: 2,140 kcal · 3 strength · 12.4 mi"**, and below it, in secondary text, an
arrow symbol plus words, "Up 12% on the same days last week" (or "Down …", or "Same as …"). The arrow and the words
carry the direction, not a color. With no comparison, only the first line shows.

## Verification

`scripts/check-drift.sh`, per `docs/verification.md`, with the Core tests above. Health data, the permission flow,
and how the tint and chart look are device-only. Name them in the PR as unverified.

## Device gate (Jon, TestFlight build on the iPhone)

1. Open **Activity**. If Fit Happens asks, connect to Health and allow **Active Energy**. That happens once, for the
   new type only.
2. Days are tinted light to deep under their icons, with the Less→More key below. Rest days are pale or untinted.
3. **Active calories** shows a bar per day and a 7-day average line. Tap two or three bars: each day's number
   matches that day's Move calories in the Fitness app.
4. The weekly line reads sensibly against what you did.
5. Switch to dark mode: the tint and chart still read "more = more prominent".
6. Say whether the bucket edges (250 / 500 / 750) feel right for your days, so they can be tuned.

## Done when

The change builds clean through `check-drift.sh` with the new Core tests passing, and closeout runs (ADR-0005
D16) and adds the gate above to `device-passes.md`.
