# Product — Fit Happens

*Status: **Live** · written 2026-11-15 from a ChatGPT brief, reworked against the jon-platform house stack
in conversation with Jon. Decisions: [decisions/](decisions/).*

Summary: A persistent workout prescription with one-tap completion, plus a glanceable view of what
Jon has been doing physically. Success is about one interaction per workout, plus the occasional
weight change, and an app that is essentially finished once built.

## Who and why

One user (Jon), one iPhone, following a fixed strength program that alternates Workout A and
Workout B, usually every other day. He doesn't want to log sets or reps, or touch the phone during
a workout. Strong and Hevy are logging products; this is not.

## The three tabs

*Reshaped 2026-11-20 (Jon): the toolbar buttons on Next Workout held too much, History became an
error-fixing tool inside Activity, and the Program button became a tab that also shows the whole
program.*

### 1. Next Workout (the launch screen)

- Which workout is next (A, B, …) and when the previous one was done.
- The exercises in order: name, prescription as written ("3 × 5–8") or as a ramp
  ("10 @ 155 · 8 @ 165 · 6 @ 175", ADR-0002 D1), and the working weight.
- Weight changes by stepper, in each exercise's own increment. Bodyweight exercises show no weight.
  This is the only place a weight changes by hand.
- A prominent **Complete Workout**. It records a snapshot and advances the rotation.
- The "Last done" line names the most recent workout and its date ("Last done: Workout B, Dec 13"),
  since it sits under the next workout's title. It's the quick correction: tap it to change that
  workout's date ("I did it yesterday") or undo it (ADR-0003 D3).
- When Apple Health has a strength workout since the last completion that isn't linked yet, the app
  marks the next workout done with that workout's time when it opens, with no tap (ADR-0004; *amended
  2026-12-08*, it used to offer). Ending the Watch session Jon already starts is the usual path to completion,
  and an off-program session is removed afterwards in **Fix a workout**.
- When the program has an interval walk, it shows below **Complete Workout**, view-only, whichever
  workout is next (*added 2026-12-06*). Completing the workout doesn't complete the walk.
- From Wednesday until it's done, a **Waist this week** section above the workout: last week's value
  with − and +, **Save**, or **Not this week** (*added 2026-12-08*). Saving writes it to Apple Health
  (ADR-0004 D1). It's a row in the app, not a notification.
- No toolbar.

### 2. Activity (read-only, plus one way to fix a mistake)

"What have I been doing physically over the last few weeks?" with no extra logging:

- A four-week calendar: strength days, recorded-walk days, both, neither, and each day's miles
  from all walking, recorded or not (*amended 2026-12-06*).
- The latest body weight and waist (*waist added 2026-12-08*). Tapping waist enters one off-schedule.
- One strength progression line (e.g. bench today vs. 90 days ago).
- A **Fix a workout** row that opens the list of completed workouts, for changing a date or removing
  any entry (*amended 2026-12-08*, it used to undo only the latest). It's there for errors, not for browsing; the calendar answers "what did I do".

No streaks, goals, badges, or exhortations. Totals beyond what the calendar shows are deliberately
left out until they're missed.

### 3. Program

- The whole current program, every workout in rotation order with the next one marked: each
  exercise's name, prescription, and working weight. View-only.
- The interval walk, when the program has one (*added 2026-12-02*): warm-up, rounds of fast and easy
  minutes, and cool-down, with **Send to Watch**. The Watch's Workout app runs it; Fit Happens only
  hands it over (ADR-0004 D6). It grows the way weights do, through a chat's proposal.
- Below it, the ways the program changes: proposals from chat, paste, Chat Access, the instructions
  for ChatGPT, and accepted revisions. Waiting proposals badge the tab.

## How the program changes

Jon discusses the program with ChatGPT. The result comes back as a **program contract** (ADR-0002):
pasted into the app, or staged by ChatGPT through the chat-access MCP tunnel. The app shows what
changes (added, removed, renamed, new prescriptions, which weights carry over), and one tap applies
it. The first program arrives the same way: ChatGPT converts the existing Markdown program into the
contract. After that the app, not the Markdown, is the source of truth.

## The scale

A Bluetooth scale in the house is read by a headless listener on the always-on Mac mini. Readings
reach the iPhone app, which writes Jon's into Apple Health as body mass and body fat % (ADR-0005). Other
people use the scale too, so readings are matched to Jon by weight band, and borderline ones ask. Only the
first of each day counts. The scale is a Renpho ES-CS20M (*chosen 2026-12-11*); Renpho's app isn't used.
Body fat goes to Health only, to judge after a few weeks.

## Phases

1. **M1 — Core loop.** Program as data (paste import), Next Workout, completion, corrections, sync.
   Useful on its own, without Health.
2. **Health.** The Activity view and Watch-workout linking (ADR-0004).
3. **Chat access.** Read tools and `propose_program` over the MCP tunnel (ADR-0002, jon-platform ADR-0007).
4. **Scale.** The Mac listener and body-mass writes (ADR-0005), as the [scale](efforts/archive/scale.md) effort.

Health comes before chat access (Jon, 2026-11-16): it pays off every day.

## Non-goals

Don't build: set-by-set logging; an in-app program designer; an exercise database, videos, or
search; timers or rest periods (the interval walk's timing is the Watch Workout app's); a Watch app (revisit only if starting the workout on the Watch
becomes a nuisance, see ADR-0004); social or gamification; AI inside the app or automated progression
advice; goals, reminders, or notifications; an analytics engine; any server or proxy; a custom store
of Health data; writing strength workouts to Health.

A feature gets in only if its use clearly exceeds its interface and maintenance cost.
