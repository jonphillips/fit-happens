# Effort — Back Up Now saves into the jon-platform folder

**Status:** Ready · **Summary:** Back Up Now's Save sheet opens in `jon-platform/Fit Happens/Backups`, so a
manual backup lands beside the automatic ones instead of in whatever folder iOS last used. One modifier, no
schema, sync, or backup-format change.

**Implements:** jon-platform [ADR-0013](../../../jon-platform/docs/adr/0013-one-jon-platform-folder-in-icloud-drive.md)
D4 ("the manual export and the restore importer start in the same folder"). The shared-icloud-folder brief
pointed only the importer there, because the `.fileExporter` in `ICloudSection.swift` takes no folder.

## Why

On the gate for [shared-icloud-folder](archive/shared-icloud-folder.md) (2026-12-01), Jon tapped Back Up Now
and saved. iOS opened the Save sheet in the last folder he'd used, the old `Fit Happens/Backups`, which the
same build had just hidden. The file landed there (the architect has since moved it over), and every manual
backup would go to a folder Jon can no longer see in Files.

## The work

1. **`FitHappens/ICloudSection.swift`:** give the `.fileExporter` (around line 58) a starting folder with
   `.fileDialogDefaultDirectory(backupFolder.directoryURL)` (iOS 17+), the folder `BackupFolderModel`
   already resolves for the importer. Make sure the model has resolved before the exporter is presented, as it
   is for Restore.
2. **No change to the importer.** `BackupFileImporter` already starts in `backupFolder.directoryURL`.

**Verification:** `scripts/check-drift.sh`, per `docs/verification.md`. Where the Save sheet opens is
device-only. Name it in the PR as unverified.

## Device gate (Jon, TestFlight build on the iPhone)

1. Settings → iCloud → **Back Up Now**: the Save sheet opens in `jon-platform/Fit Happens/Backups`. Save.
2. **Restore…** opens in the same folder, with the new file in it. Cancel.
3. On the Mac, Finder's iCloud Drive shows **jon-platform**, and **Fit Happens** hasn't come back since Jon
   deleted the empty leftover.

## Done when

The change builds clean through `check-drift.sh`, and closeout runs (ADR-0005 D16) and adds the gate above to
`device-passes.md`.
