# Next Up — The program carries an interval walk · Dispatch 1

**Slices:** interval-walk Dispatch 1
**Briefs:** docs/efforts/interval-walk.md
**Done when:** per the brief. The contract decodes, reviews, and applies `intervalWalk` into the new `intervalWalks` table; Program shows it written out; `get_program` and the export carry it and walk minutes; clean through `scripts/check-drift.sh`. Closeout (ADR-0005 D16) adds the device gate and advances `NEXT_UP.md` to Dispatch 2.
**Owed:** see [device-passes.md](device-passes.md)
**Notes:** A new synced table: the CloudKit schema deploy for `intervalWalks` is Jon's, after merge and before a TestFlight build that writes it. Decisions: ADR-0002 (amended 2026-12-02), ADR-0004 D6, ADR-0006 D3 (amended 2026-12-02).
