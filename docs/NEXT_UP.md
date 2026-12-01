# Next Up — Backups move under iCloud Drive's `jon-platform` folder · Dispatch 1

**Slices:** shared-icloud-folder Dispatch 1 (S1 in jon-platform, then S2 here)
**Briefs:** docs/efforts/shared-icloud-folder.md
**Done when:** per the brief. S1: a jon-platform PR gives `CloudSyncKit` an optional shared backup location and the one-time move, with kit tests, and lists `CloudSyncKit`'s tests and a Yes Chef build passing. S2, here: Fit Happens writes backups to `jon-platform/Fit Happens/Backups/` and stops publishing its own container, clean through `scripts/check-drift.sh`. Closeout (ADR-0005 D16) adds the device gate and leaves `NEXT_UP.md` empty.
**Owed:** see [device-passes.md](device-passes.md)
**Notes:** Starts after jon-platform #224 (ADR-0013) merges. S1 is shared code: the architect merges it after rerunning its verification. The device gate holds the rest of ADR-0013's rollout (Yes Chef, then the Mac tools).
