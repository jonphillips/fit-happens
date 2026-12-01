# Effort — A Settings tab

**Status:** Ready · **Summary:** Chat Access and iCloud (sync, backups, restore) move off the bottom of the
Program tab into a fourth tab, **Settings**, last in the bar, as Yes Chef has it. Program keeps only the program.
No schema, sync, or behavior change.

**Why:** Jon, 2026-12-01: the settings are "buried below the program on the Program tab", and a Settings tab
"echoes the structure of the other apps". Yes Chef puts Settings last in its tab bar (`AppMainLayout.swift`,
`settingsTab`).

## The work

1. **`AppTab.settings`**, and a fourth `Tab("Settings", systemImage: "gear", value: AppTab.settings)` after
   Program in `FitHappensScene` (`FitHappensApp.swift`).
2. **`SettingsScreen`** (new file): a `NavigationStack` titled "Settings" holding a `Form` with, in this order:
   - **Chat Access**: `chatAccessSection`, moved from `ProgramImportScreen` unchanged, footer included.
   - **iCloud**: `ICloudSection(syncModel:automaticBackupModel:)`, moved unchanged, with its exporter, importer,
     alerts and restore flow.
   It takes the models `ProgramImportScreen` takes for these today (`exportModel`, `iCloudSyncModel`,
   `automaticBackupModel`) and the `ChatInboxModel` from the environment, since switching Chat Access off also
   tells the inbox.
3. **`ProgramImportScreen`** keeps From Chat, Program, Paste a program, the ChatGPT instructions, and Accepted
   revisions, and drops the two moved sections and the parameters only they used.
4. **The Program tab keeps its badge** (`chatInbox.readyCount`): staged programs still arrive there.
5. **Anything that jumps to these settings** (a link, a button, a test that finds a row on the Program tab)
   follows them to the Settings tab.

**Verification:** `scripts/check-drift.sh`, per `docs/verification.md`.

## Device gate (Jon, TestFlight build on the iPhone)

The tab bar reads Next Workout, Activity, Program, Settings. Settings shows Chat Access and iCloud, and Program
no longer does. Switching Chat Access off and on, Back Up Now, and Restore… still work from Settings.

## Done when

The change builds clean through `check-drift.sh`, and closeout runs (ADR-0005 D16) and adds the gate above to
`device-passes.md`.
