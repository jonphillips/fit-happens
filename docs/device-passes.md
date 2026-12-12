# Device passes

## Gates

- **interval-walk Dispatch 2:** On iPhone with Watch paired, open Program > Interval walk > Send to Watch. Confirm the preview shows the warm-up, five fast/easy rounds, and cool-down; add and start it on Watch; verify the interval tone and tap, the walk in Activity, and the changed-plan message after applying six rounds and sending again. Say whether Health shows one walking workout and Fitness shows the intervals as segments; that answer decides whether Activity could mark interval-walk days. ([brief](efforts/archive/interval-walk.md))
- **calories-callout:** Check the callout in light and dark mode near both chart ends, then confirm it clears on lift and during page scrolling. ([brief](efforts/archive/calories-callout.md))
- **walking-in-full Dispatch 1:** On a TestFlight build, open Activity. Thursday (the New York day) shows about 12 miles, close to the Fitness app's Walking + Running Distance for that day. A day with a recorded walk still shows the walk icon, and this week's "mi" in the summary matches the days added up. ([brief](efforts/archive/walking-in-full.md))
- **walking-in-full Dispatch 2:** Next Workout shows the interval walk under Complete Workout, with the same plan and minutes as Program. Complete the workout: the next one (A or B) shows the walk too. ([brief](efforts/archive/walking-in-full.md))
- **watch-workout-completes:** On the iPhone with the TestFlight build, end a strength workout on the Watch and open Fit Happens; Next Workout should advance and Last done should show the Watch workout time. In Fix a workout, remove a non-latest completion; the next workout should stay the same and reopening the app should not restore it. ([brief](efforts/archive/watch-workout-completes.md))
- **chat-sees-activity:** On Jon’s iPhone with TestFlight and the helper reinstalled, refresh Chat Access and compare this week’s miles and active calories with Activity. ([brief](efforts/archive/chat-sees-activity.md))
- **weekly-waist:** TestFlight build on Jon’s iPhone: open Fit Happens on Wednesday → Health asks for Waist Circumference; tap Save → the check-in closes and Health shows the waist sample; open Activity → Body shows its value and date; tap Refresh in Chat Access → ChatGPT’s get_activity reports the same waist. ([brief](efforts/archive/weekly-waist.md))
- **scale:** On the mini, after `scale-agent` merges: run `scripts/install-scale-listener.sh` → it retires the hand-made agent, and Login Items lists Fit Happens Scale Listener, allowed; grant Bluetooth if asked; profile.json is already written; step on barefoot → an fhreading file appears in Inbox with scale weight in kg and nonzero bodyFatPercent; restart the mini and step on again → a second file. On Jon's iPhone with TestFlight: grant Weight and Body Fat Percentage, step on barefoot → Health shows Fit Happens weight and body fat; step on again that day → no second sample; Activity shows weight; another person's reading → no Health sample. ([brief](efforts/archive/scale.md))

## Run sheet

The gates above, as four sittings, written 2026-12-09 against `main` at 9e277e8. Each step ends with the gates it
serves, and a gate clears once every step that names it passes. Report a sitting as "all pass", or give the step
numbers that didn't, with a screenshot. The architect then deletes the cleared lines in a plan PR, with a DONE-LOG
note. Steps are written as paragraphs, not a list, so `jon-todo` counts only the gates.

**No new build.** TestFlight build 68 is 9e277e8, which is `main`, so every gate runs on it.

### 1 · The mini (2 minutes)

**1.1** On the mini, in `~/code/fit-happens` on `main`: `install-mcp-helper` → it installs and restarts the
`fithappens` tunnel. The installed helper dates from 2026-11-26, before the export gained miles, calories and the
waist, so ChatGPT can't see them until you do this. *(chat-sees-activity, weekly-waist)*

### 2 · The iPhone and ChatGPT, at home (about 25 minutes, Watch on your wrist)

Best today, Wednesday 2026-12-09. The waist section stays due through Tuesday 12-15 if not.

*The new build and the waist*

**2.1** Install build 68 from TestFlight and open it → one Health sheet, with Waist Circumference to read and to
write; allow both. If you'd already opened 68, say whether a sheet came and whether it asked once.
*(weekly-waist)*

**2.2** Next Workout → **Waist this week** sits above the workout. Measure, set it with − and + or by tapping the
number, **Save** → the section goes. Health app → Browse → Body Measurements → Waist Circumference → today's sample,
from Fit Happens. If the section isn't there, a waist is already in Health from today: say so. *(weekly-waist)*

**2.3** Still on Next Workout: the **Interval walk** section sits below Complete Workout, with the same plan line and
minutes as Program's. Note which workout is next. *(walking-in-full Dispatch 2)*

*Activity*

**2.4** Activity → **Body** → the waist from 2.2, with today's date. In **Last four weeks**, Thursday 12-03 (New York)
shows about 12 miles; the Fitness app's Walking + Running Distance for 12-03 is close. A day with a recorded walk
still has the walk icon. The **This week** line's mi equals this week's days added up. *(weekly-waist,
walking-in-full Dispatch 1)*

**2.5** Active calories → touch and hold a bar near the left end, then near the right end → each callout shows the
date, the day's kcal and the 7-day average, whole and readable. Lift → the callout and rule go. Start a scroll with
your thumb on the chart → no black bar, and no day stays selected. Switch to dark mode in Control Center and repeat
both ends. *(calories-callout)*

*Chat*

**2.6** Settings → **Chat Access** on → **Refresh**. In a ChatGPT chat with Fit Happens: "What are this week's miles
and active calories, and my latest waist?" → it calls `get_activity`; miles and kcal match Activity's This week line
(give or take what you've done since Refresh), and the waist matches 2.2. *(chat-sees-activity, weekly-waist)*

*The interval walk to the Watch*

**2.7** Program → Interval walk → **Send to Watch** → the preview shows the warm-up, your rounds of fast/easy (six,
if the program is as the 12-02 pass left it), and the cool-down, with the right minutes. **Add**. Program shows no
"Changed" line. *(interval-walk Dispatch 2)*

**2.8** In the same chat, ask for one round more or fewer. Program → From Chat → the review shows only the rounds
change → **Apply** → Program says "Changed since you last sent it". **Send to Watch** → **Add** → the line goes.
The Watch now has both copies; delete the older one in its Workout app if you like. *(interval-walk Dispatch 2)*

### 3 · The interval walk (your next walk, about 45 minutes)

**3.1** Watch → Workout → the newer interval walk → start. At the first change between fast and easy → a tone and
a tap. Finish the walk or end it. *(interval-walk Dispatch 2)*

**3.2** Fit Happens → Activity → today has the walk icon and its miles. *(interval-walk Dispatch 2)*

**3.3** Tell the architect two things: does the Health app show the walk as one walking workout, and does the
Fitness app show the intervals as segments? That decides whether Activity could mark interval-walk days.
*(interval-walk Dispatch 2)*

### 4 · Your next strength workout (Watch, about 5 minutes beyond the workout)

Don't apply a program change between ending a Watch workout and opening Fit Happens: workouts from before the
latest program are skipped.

**4.1** Do the workout Next Workout names, recorded on the Watch as Traditional Strength Training, and end it on the
Watch. Don't open Fit Happens yet. Then start another Traditional Strength Training on the Watch and end it after a
minute, a stand-in for a class recorded by mistake. *(watch-workout-completes)*

**4.2** Open Fit Happens, with no tap → Activity → **Fix a workout** lists both, the real one under the workout you
did and the stand-in under the one after it. Next Workout has moved on two, **Last done** shows today (it shows the
date, not the time), and the interval walk is still below Complete Workout. *(watch-workout-completes,
walking-in-full Dispatch 2)*

**4.3** Fix a workout → the stand-in → **Change date** → yesterday → Next Workout now names the workout after the
real one. Then **Remove** the stand-in, which is no longer the latest → Next Workout doesn't change. Force-quit Fit
Happens and reopen → the stand-in stays gone and Next Workout is the same. *(watch-workout-completes)*
