# Effort — Verify in tiers: `scripts/verify`, and the Mac listener compiles every run

**Status:** Ready · **Summary:** A new `scripts/verify` lets the architect's review read the run record and puts Fit
Happens in jon-platform's nightly run on the mini. `check-drift.sh` also builds `FitHappensScaleListener`, the one
target nothing compiles today. No app code changes.

**Implements:** jon-platform [`docs/efforts/archive/verify-in-tiers.md`](https://github.com/jonphillips/jon-platform/blob/main/docs/efforts/archive/verify-in-tiers.md)
D1, and jon-platform `docs/ios/drift-control.md` § An app's `scripts/verify`. Branch `effort/verify-in-tiers`. One PR.
**Model:** Bright Lights' `scripts/verify` and `scripts/tests/verify.sh`. Fit Happens' is the simplest case: it has no
app test target, so both tiers run the same gate.

## Why

The architect's review now reads `ran --required` instead of rerunning (jon-platform #369), and the night on the mini
runs every opted-in app's `scripts/verify --full` on `main`. Both need a `scripts/verify`. The drift-control contract
says a slice compiles every target on both platforms, and the macOS `FitHappensScaleListener` isn't built by
anything in the gate.

## Decisions pinned in this plan

1. **`check-drift.sh` builds the listener.** After the iOS Simulator build, a `quiet-run` macOS build of the
   `FitHappensScaleListener` scheme, with the same derived-data and package flags.
2. **`scripts/verify` follows the drift-control contract.** `--list [<base>]` prints one command per line, exactly
   as `quiet-run` records it; it accepts a base (merge base with `origin/main` by default) even though the list
   doesn't depend on it yet. Without `--list`, it runs the list through `quiet-run` and stops at the first failure.
   The list is `scripts/check-drift.sh`, for any diff, and for `--full [--list]`.
3. **`docs/verification.md`:** § The gate names `scripts/verify` as the entry point before ready, `ran --required`
   as the record closeout checks, and `scripts/verify --full` as the nightly run's. Add the listener build to the
   numbered list.

## Tests

`scripts/tests/verify.sh`, bash 3.2-safe. In a fixture git repo with an `origin/main`, `scripts/verify --list` prints
only `scripts/check-drift.sh` for a docs-only change and for a `FitHappens/` change, and `--full --list` prints the
same. An unknown option exits nonzero.

## Done when

`scripts/tests/verify.sh` passes under both bashes, `scripts/verify` passes, and `ran --required` lists its command as
passed. No device gate.

**After merge (architect):** add `fit-happens` to jon-platform's `machine/nightly-verify.conf`.
