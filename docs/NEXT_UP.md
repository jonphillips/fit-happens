# Next Up — The program carries an interval walk · Dispatch 2

**Slices:** interval-walk Dispatch 2
**Briefs:** docs/efforts/interval-walk.md
**Done when:** per the brief. Program's Interval walk section has **Send to Watch**, which builds a WorkoutKit walking workout and presents its preview. The mapped warm-up, fast/easy rounds, and cool-down durations are covered in Core tests; the preview and Watch behavior remain Jon's device gate. Clean through `scripts/check-drift.sh`.
**Owed:** see [device-passes.md](device-passes.md)
**Notes:** WorkoutKit stays in the app target, out of Core (it also builds for the Mac helper). Decisions: ADR-0004 D6.
