# Effort — Backups move under iCloud Drive's `jon-platform` folder

**Status:** Ready · **Summary:** `CloudSyncKit` learns to put automatic backups in the shared
`iCloud.com.jonphillips.platform` container, under `jon-platform/<App>/Backups/`, and to move an app's old
backups there once. Fit Happens adopts it first and stops publishing its own container, so the *Fit Happens*
folder leaves the top of iCloud Drive. No schema, sync, or sharing change.

**Implements:** jon-platform [ADR-0013](../../../../jon-platform/docs/adr/0013-one-jon-platform-folder-in-icloud-drive.md)
Rollout step 1 (D1, D2, D3, D4), which amends ADR-0008 D3. Read the ADR first; this brief doesn't restate it.
Starts after jon-platform #224 (the ADR) merges.

Fit Happens goes first because it's the smaller of the two apps on the backup kit. Its gate answers the ADR's
first open question, and the rest of the rollout (Yes Chef, then the Mac tools) waits on that gate.

## S1 — `CloudSyncKit` (jon-platform PR, shared code)

Title it `shared-icloud-folder · S1 — Backups in the jon-platform folder` and link this brief.

1. **Where backups go.** The backup configuration takes an optional shared location: the container identifier
   and the app's folder name (`"Fit Happens"`). With it, the folder is
   `<shared container>/Documents/<folder>/Backups/`. Without it, it's today's
   `<CloudKit container>/Documents/Backups/`, so **Yes Chef builds and behaves unchanged**. The shared
   container's identifier is defined once in the kit (ADR-0013 D6).
2. **One resolved folder.** Every place in `AutomaticBackup.swift` that appends `"Documents/Backups"`
   (`run`, `dismissShrinkWarning`) uses the one resolved folder. The kit exposes it, so an app's manual
   export and restore importer stop building the path themselves.
3. **Listing.** `discoverUbiquitousBackups` matches the resolved folder's `/<folder>/Backups/` path, not
   `/Backups/` (ADR-0013 D4: every app with the entitlement sees the whole shared container).
4. **The one-time move** (ADR-0013 D4). With a shared location set, before the first automatic run of each
   launch, the kit moves files from the old `<CloudKit container>/Documents/Backups/` into the new folder:
   - each file that has no same-named file at the destination, with a coordinated move;
   - `manifest.json` only if the destination has none;
   - **never a delete** of anything not moved. A failed move leaves the source and doesn't fail the backup
     run; it's retried next launch. A file iCloud won't move until it's downloaded waits for a later launch.
   - It's a no-op when the old folder is missing or empty.
   Do it through the injectable client, adding the operations it needs, so it's testable without iCloud.
5. **Tests** (kit, injected client): the shared location resolves to the right folder; without it, today's
   folder; the listing filter ignores another app's `Backups/`; the move moves only absent files, keeps the
   destination manifest when there is one, leaves the source after a failed move, and does nothing on an
   empty old folder.

**Verification:** `swift test` for `CloudSyncKit` through `quiet-run`, and a build of Yes Chef with the
package change (nothing in it adopts the change yet, so it must still build and its backup tests pass). List
both in the PR body, per jon-platform `docs/verification.md`.

## S2 — Fit Happens adopts it (this repo)

Opens after S1 merges.

1. **Entitlements** (`FitHappens/FitHappens.entitlements`): add `iCloud.com.jonphillips.platform` to both
   `com.apple.developer.icloud-container-identifiers` and `com.apple.developer.ubiquity-container-identifiers`.
   Keep `iCloud.com.jonphillips.fithappens` in both: CloudKit sync and chat access's `MCP/` still use it.
2. **`project.yml` → `NSUbiquitousContainers`:** add the shared container exactly as ADR-0013 D1 gives it
   (`jon-platform`, public, `Any`). Set `iCloud.com.jonphillips.fithappens`'s
   `NSUbiquitousContainerIsDocumentScopePublic` to `false`. Regenerate; `Info.plist` follows.
3. **Backup configuration:** pass the shared location with the folder `"Fit Happens"`.
4. **`ICloudSection.swift`:** the export folder (around line 286) comes from the kit's resolved folder, not
   `containerIdentifier` + `"Documents/Backups"`.
5. **Signing:** the release exports with the App Store Connect key and `-allowProvisioningUpdates`
   (`testflight`). If the export fails naming the new container, it isn't registered yet. Stop and ask with
   `question-for-architect`: registering it in the Developer portal is Jon's one-time step.

**Verification:** `scripts/check-drift.sh`, per `docs/verification.md`. Moving files in iCloud, what Files
shows, and unpublishing are device-only. Name them in the PR as unverified.

## Device gate (Jon, TestFlight build on the iPhone)

1. Open Fit Happens. In Settings → iCloud, tap **Back Up Now**.
2. In Files → iCloud Drive there's a **jon-platform** folder holding **Fit Happens/Backups**, with today's
   snapshot *and* the older ones (they were moved).
3. The top-level **Fit Happens** folder is gone, on the iPhone and in Finder's iCloud Drive on the Mac. If it
   lingers, note whether it's empty. That's the ADR's open question, and the answer goes in the PR.
4. The restore importer opens in `jon-platform/Fit Happens/Backups`.

## Done when

S1 merged with its verification listed; S2 builds clean through `check-drift.sh`; closeout runs (ADR-0005
D16) and adds the gate above to `device-passes.md`. The architect records the gate's answer in ADR-0013 and
queues Yes Chef.
