# Effort — The calories chart's callout reads

**Status:** Ready · **Summary:** Touching the Active calories chart shows a solid black bar at its top edge instead of
the day's callout. Keep the callout inside the chart, give it a background that reads in light and dark, and leave the
selection cleared once the finger lifts.

## The defect

Jon, 2026-12-02 (screenshot after scrolling Activity on the TestFlight build of 69ac1a1): a selection rule stays on the
chart at about Nov 19, and a black bar sits across the chart's top edge. That bar is the selection callout from
`ActiveCaloriesSection.selectionMark` in `FitHappens/ActivityScreen.swift`:

- It's annotated at `.top` of a `RuleMark` that spans the whole plot, so it's placed above the plot area and clipped by
  the chart's frame; only its bottom edge shows.
- Its `.regularMaterial` background renders as opaque black inside the chart annotation, so the text on it can't be
  read.
- The selection also survives a scroll: a vertical drag through the chart while scrolling the page selects a day.

## The fix

- Keep the callout inside the chart: `.annotation(position: .top, alignment: .leading, spacing: 0,
  overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart)))`, or whatever placement the iOS 27 SDK offers
  that keeps it whole and inside the plot. A callout over the bars is fine.
- Replace the material with a solid, adaptive fill (`Color(.secondarySystemBackground)` or the like) and keep the
  6 pt rounded rectangle.
- A scroll that passes through the chart must not leave a day selected. If `.chartXSelection(value:)` already clears on
  lift, this is only confirming it; if it doesn't, clear the selection when the gesture ends. Don't add a tap-to-pin
  mode.
- Nothing else on Activity changes: bars, the 7-day line and its label, the axis, and the weekly summary stay as they
  are.

## Verification and done when

`scripts/check-drift.sh`, per `docs/verification.md`. Chart rendering is device-only; name it in the PR as unverified.
Then closeout (ADR-0005 D16), which archives this brief and adds the gate below.

## Device gate (Jon, TestFlight build on the iPhone)

1. Activity → Active calories: touch and hold a bar. A callout shows the date, the day's kcal, and the 7-day average,
   whole and readable, in light mode and in dark mode. Try a bar near each end of the chart.
2. Lift your finger: the callout and the rule go away.
3. Scroll the page with your thumb starting on the chart: no black bar, and no day stays selected.
