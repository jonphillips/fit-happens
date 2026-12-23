# Done Log — completed work

History, newest first. The PR that completes a dispatch adds its entry naming its branch
(jon-platform ADR-0005 D5). No dispatch reads this file.

## 2026-12-22 — Owed device passes become tests where no device is needed (`effort/gates-to-tests`)

- **Result:** Device gates: walking-in-full Dispatch 1 keeps only the 12-mile comparison (walk icon and week total: ActivityProjectionTests walkWithoutDailyDistanceShowsWalkMarkWithoutMiles, weeklySummaryComparesTheSameDaysAndHandlesSundayAndMissingPriorWeek, weeklyMilesEqualThisWeeksCalendarDaysAddedUp). walking-in-full Dispatch 2 is gone (WorkoutOverviewTests nextWorkoutShowsTheSameIntervalWalkPlanAndMinutesAsProgram, completingAWorkoutShowsTheIntervalWalkOnTheNextOneToo; its position under Complete Workout is not asserted). watch-workout-completes keeps only the Watch round trip (HealthWorkoutCompletionTests aHealthWorkoutAfterTheLastCompletionAdvancesAndDatesLastDone, removingMiddleCompletionLeavesRotationOnLatestCompletion, aRemovedCompletionStaysRemovedWhenTheDatabaseIsReopened). The interval-walk, weekly-waist and scale lines stay whole: some claims are in the app target, which has no tests. No app code changed.
- **Verification:** Ran against eca27c7 (pushed to origin/effort/gates-to-tests). Passed: scripts/verify; scripts/check-drift.sh; xcodebuild -project FitHappens.xcodeproj -scheme FitHappensScaleListener -destination generic/platform=macOS -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. 124 Core, 10 MCP and 6 InboxKit tests; iOS and Mac listener builds.

## 2026-12-21 — Adopt ChatAccessKit's export refresh (`effort/chat-access-export-refresh-adoption`)

- **Result:** Delegated chat export lifecycle and background cancellation to ChatAccessKit while retaining the existing export builder, Health reads, and Settings messages. The architect accepted the earlier Health cutoff supplied by the kit.
- **Verification:** Ran against dceed95 (pushed to origin/effort/chat-access-export-refresh-adoption). Passed: scripts/check-drift.sh; xcodebuild -project FitHappens.xcodeproj -scheme FitHappensScaleListener -destination generic/platform=macOS -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. 119 Core tests, 9 MCP tests, and 5 InboxKit tests passed; iOS and Mac builds passed. HealthKit and background execution were not exercised on a device; the shared lifecycle is covered by the Yes Chef device gate.

## 2026-12-21 — Verify in tiers (`effort/verify-in-tiers`)

- **Result:** Added scripts/verify and included the macOS scale listener in the drift gate.
- **Verification:** Ran against 1d51f05 (pushed to origin/effort/verify-in-tiers). Passed: scripts/check-drift.sh; xcodebuild -project FitHappens.xcodeproj -scheme FitHappensScaleListener -destination generic/platform=macOS -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. Bash 3.2 and Homebrew Bash fixture tests passed; SwiftPM refreshed the Core resolution during verification and the generated change was restored.

## 2026-12-13 — The scale listener registers its own agent (`effort/scale-agent`)

- **Result:** The listener registers and unregisters its embedded LaunchAgent through SMAppService; the installer retires the hand-made plist and verifies the registered agent is running. Expected scale disconnects log at notice. Recorded the fired headless-listener seam in jon-platform SEAM-LEDGER.md.
- **Verification:** scripts/check-drift.sh and the FitHappensScaleListener Release build passed.

## 2026-12-12 — Device-pass triage applied (`plan/device-pass-triage`)

- **Result:** Fit Happens' section of jon-platform's
  [device-pass triage](https://github.com/jonphillips/jon-platform/blob/main/docs/reviews/2026-12-12-device-pass-triage.md),
  on Jon's go-ahead. **calories-callout** is retired as lapsed (feel, from 2026-12-06): daily use covers it, and Jon
  reports what looks wrong. Run sheet step 2.5 went with it, and 2.6–2.8 are now 2.5–2.7. **scale** is split by
  `agent-collaboration.md` § Device gates: the listener install moves under a new *Setup steps held for Jon*
  heading, the gate keeps the step-ons and the iPhone, and the architect reads the `fhreading` files. Owed: 8 → 7.
- **Verification:** the scale's mini half is partly in already. On 2026-12-12 the listener (on the architect's
  stand-in agent, before `scale-agent`) staged two readings from the bathroom one floor down: 58.8 kg at 11:47
  (someone else, left in the Inbox for the gate's last step) and Jon's 85.9 kg at 11:52 (in socks, so no body fat;
  deleted at Jon's word). Bluetooth reach is settled; body fat and the restart are still owed.

## 2026-12-11 — The scale feeds Health through the mini (`effort/scale`)

- **Result:** Added the Renpho listener, protocol and inbox handling, phone attribution, Health writes, and the “Is this you?” prompt.
- **Verification:** Ran against ad6c470 (pushed to origin/effort/scale). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappensScaleListener -configuration Release -derivedDataPath .build/scale-listener-release build; xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. The pushed head passed check-drift.sh: SwiftLint, 119 Core tests, 9 inbox tests, 1 MCP helper test, and the iPhone build. The listener Release build also passed.
- **Owed:** scale's device gate, in [device-passes.md](device-passes.md).

## 2026-12-09 — Device passes as a run sheet (`plan/device-pass-run-sheet`)

- **Result:** `device-passes.md` gains a run sheet: the seven gates as four sittings (the mini, the iPhone with
  ChatGPT, the interval walk, the next strength workout), each step naming the gates it serves. The gates are
  unchanged. The strength sitting adds a one-minute stand-in Watch workout, moved a day back, so Jon removes a
  non-latest Watch-linked entry without losing real history or shifting the rotation.
- **Verification:** TestFlight build 68 is tagged at 9e277e8, `main`, so no build is owed. The installed
  `fithappens-mcp` dates from 2026-11-26, so the sheet starts with `install-mcp-helper`. UI names are checked
  against the source at 9e277e8.

## 2026-12-08 — Wednesday waist to Health (`effort/weekly-waist`)

- **Result:** Added the Wednesday waist check-in on Next Workout, Apple Health reading and writing, Activity display and correction entry, and waist samples in the chat activity export.
- **Verification:** Ran against ac3f6f4 (pushed to origin/effort/weekly-waist). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. The Core suite passed 111 tests; FitHappensMCP passed 9 tests; FitHappensInboxKit passed 1 test; SwiftLint and the iOS Simulator build passed.
- **Owed:** weekly-waist's device gate, in [device-passes.md](device-passes.md).

## 2026-12-08 — A chat sees the Activity screen’s miles and calories (`effort/chat-sees-activity`)

- **Result:** Added optional daily miles and active calorie totals to the v1 chat export, with phone-local day keys and partial-day marking. get_activity now returns the same daily totals, alongside the existing walks and body-weight data; older exports still decode.
- **Verification:** Ran against a3cd5a8 (pushed to origin/effort/chat-sees-activity). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. The full repository drift gate passed, including strict SwiftLint, all package suites, and the pinned simulator build.
- **Owed:** chat-sees-activity's device gate, in [device-passes.md](device-passes.md).

## 2026-12-08 — Watch workouts complete automatically (`effort/watch-workout-completes`)

- **Result:** Eligible Health strength workouts now complete the next workout in chronological order when the app opens. Fix a workout can remove any completion and dismiss its linked Health workout.
- **Verification:** Ran against a461cdf (pushed to origin/effort/watch-workout-completes). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. Core, MCP, and InboxKit tests passed; strict SwiftLint and the iOS Simulator build passed.
- **Owed:** watch-workout-completes's device gate, in [device-passes.md](device-passes.md).

## 2026-12-06 — The interval walk shows on Next Workout (`effort/walking-in-full-dispatch-2`)

- **Result:** Next Workout now shows the program interval walk below Complete Workout, using the same details view as Program and a first-send hint until a walk has been sent to Watch. The walk remains separate from workout completion and rotation.
- **Verification:** Ran against 924a1c1 (pushed to origin/effort/walking-in-full-dispatch-2). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. SwiftLint passed; Core 99 tests, FitHappensMCP 9 tests, and FitHappensInboxKit 1 test passed; simulator build succeeded.
- **Owed:** walking-in-full Dispatch 2's device gate, in [device-passes.md](device-passes.md).

## 2026-12-06 — Daily miles count all walking (`effort/walking-in-full`)

- **Result:** Activity reads daily HealthKit distance for calendar miles and the weekly sum; recorded walking workouts still determine the walk icon.
- **Verification:** Ran against 3085908 (pushed to origin/effort/walking-in-full). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. The HealthKit statistics query is device-only and remains unverified.
- **Owed:** walking-in-full's device gate, in [device-passes.md](device-passes.md).

## 2026-12-06 — Calories chart callout (`effort/calories-callout`)

- **Result:** Kept the selected-day callout inside the chart with an adaptive solid background; selection clears when the long-press gesture ends or is cancelled.
- **Verification:** Ran against 0476289 (pushed to origin/effort/calories-callout). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none.
- **Owed:** calories-callout's device gate, in [device-passes.md](device-passes.md).

## 2026-12-02 — Send the interval walk to Apple Watch (`effort/the-program-carries-an-interval-dispatch-2`)

- **Result:** The Program tab now maps the interval walk to a timed WorkoutKit plan and opens its system preview. A device-local fingerprint flags edits after the last preview.
- **Verification:** Ran against c5196e6 (pushed to origin/effort/the-program-carries-an-interval-dispatch-2). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. WorkoutKit preview and Watch behavior remain for Jon’s device gate.
- **Owed:** interval-walk Dispatch 2's device gate, in [device-passes.md](device-passes.md).

## 2026-12-02 — Device passes: settings-tab, active-calories, interval-walk Dispatch 1 (`plan/device-passes-2026-12-02`)

- **Result:** Jon passed all three owed gates, on the TestFlight build of 69ac1a1 (#54). The intervalWalks
  schema is in CloudKit Production, and Jon added an interval walk to the program through chat. The
  active-calories bucket edges (250/500/750) stand.
- **Verification:** Jon's checks on the iPhone, per each gate in [device-passes.md](device-passes.md) as it
  stood at 69ac1a1.

## 2026-12-02 — The program carries an interval walk · Dispatch 1 (`effort/the-program-carries-an-interval`)

- **Result:** Added interval walks to the program contract, review and apply flow, synced storage, Program overview, and chat export.
- **Verification:** Ran against 303aa61 (pushed to origin/effort/the-program-carries-an-interval). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. `scripts/check-drift.sh` passed: strict SwiftLint, 95 Core tests, 9 MCP tests, 1 inbox test, package resolution, and the iOS Simulator build.
- **Owed:** interval-walk Dispatch 1's device gate, in [device-passes.md](device-passes.md).

## 2026-12-01 — Active calories in Activity (`effort/active-calories`)

- **Result:** Activity now reads daily active calories from Health, tints the four-week calendar, plots daily totals with a seven-day average, and compares this week with the same days last week.
- **Verification:** Ran against 0f9f23b (NOT pushed: origin/effort/active-calories is at dd21ab8). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. Health authorization, Move calorie values, and light and dark appearance remain for Jon to verify on device.
- **Owed:** active-calories's device gate, in [device-passes.md](device-passes.md).

## 2026-12-01 — Device passes: testflight-renewal, health-access, health-access-pending, watch-workout-window, backup-export-folder Dispatch 1 (`plan/device-passes-2026-12-01`)

- **Result:** Jon passed all five owed gates, on the TestFlight build of bb3a209 (#49). Back Up Now's Save
  sheet now opens in `jon-platform/Fit Happens/Backups`, and the saved file shows up in Restore… there.
- **Verification:** Jon's checks on the iPhone and the Mac, per each gate in
  [device-passes.md](device-passes.md) as it stood at bb3a209.

## 2026-12-01 — A Settings tab (`effort/settings-tab`)

- **Result:** Moved Chat Access and iCloud controls into a new Settings tab after Program; removed those controls from Program and updated the restore guidance.
- **Verification:** Ran against b458bc4 (NOT pushed: no upstream branch). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none.
- **Owed:** settings-tab's device gate, in [device-passes.md](device-passes.md).

## 2026-12-01 — Back Up Now saves into the jon-platform folder (`effort/back-up-now-saves-into-the-jon-p`)

- **Result:** Back Up Now resolves the backup folder before presenting the Save sheet, which opens in jon-platform/Fit Happens/Backups.
- **Verification:** Ran against 1647b61 (NOT pushed: no upstream branch). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none.
- **Owed:** backup-export-folder Dispatch 1's device gate, in [device-passes.md](device-passes.md).

## 2026-12-01 — Device pass: shared-icloud-folder Dispatch 1 (`plan/backup-export-folder`)

- **Result:** Jon passed the gate on the TestFlight build of a48fa36. The top-level *Fit Happens* folder left
  iCloud Drive on the iPhone. The architect checked from the mini: `jon-platform/Fit Happens/Backups` holds
  the launch's automatic snapshot and the four older ones, moved from the old folder, and all five pass
  `PRAGMA integrity_check` with their 8 tables.
- **Found:** Back Up Now's Save sheet opens in the last folder used, so Jon's manual backup
  (`FitHappens-Backup-2026-12-01.sqlite`) was saved into the old folder, now hidden. Nothing was lost: the
  architect moved it into the new folder from the mini, where moving a file iCloud hasn't downloaded between
  containers is a rename with no download, and it then read back intact. The fix is dispatched as
  [backup-export-folder.md](efforts/archive/backup-export-folder.md), and its gate carries the two checks this pass
  didn't cover. Jon then confirmed Restore works from the new folder. On his Mac, Finder still shows
  *Fit Happens*, holding only an empty `Backups` folder; ADR-0013 expects an empty leftover at worst, and he
  can delete it.
- **Verification:** Jon's check on the iPhone; the architect's file and integrity checks on the mini.

## 2026-12-01 — Backups move under iCloud Drive's jon-platform folder (`effort/backups-move-under-icloud-drive`)

- **Result:** Fit Happens now stores backups in jon-platform/Fit Happens/Backups, migrates old backups when absent at the destination, and unpublishes its per-app iCloud Drive folder while retaining its private CloudKit container for sync and MCP.
- **Verification:** Ran against 592f3e4 (pushed to origin/effort/backups-move-under-icloud-drive). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. CloudKit and Files placement, migration on device, and unpublishing remain for the device gate.
- **Owed:** shared-icloud-folder Dispatch 1 (S1 in jon-platform, then S2 here)'s device gate, in [device-passes.md](device-passes.md).

## 2026-11-30 — Offer a Watch workout until it's linked (`effort/watch-workout-window`)

- **Result:** Watch workout offers now cover the 14-day window after the latest completion and program revision, step through eligible workouts oldest first, and name their day. Declined IDs are pruned after workouts leave the window.
- **Verification:** Ran against aa45556 (pushed to origin/effort/watch-workout-window). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. scripts/check-drift.sh passed: strict SwiftLint, Core tests (83), MCP tests (9), inbox tests (1), package resolution, iOS Simulator build, and strict handoff check.
- **Owed:** watch-workout-window's device gate, in [device-passes.md](device-passes.md).

## 2026-11-30 — Health authorization can wait (`effort/health-access-pending`)

- **Result:** Activity remains usable while Health authorization is pending. A Connect tap starts a fresh request, screen activations share pending requests, and stale answers are ignored.
- **Verification:** Ran against 53b798d (pushed to origin/effort/health-access-pending). Passed: xcodebuild -project FitHappens.xcodeproj -scheme FitHappens -destination generic/platform=iOS Simulator -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -derivedDataPath .build/DerivedData -clonedSourcePackagesDirPath .build/SourcePackages build; xcodebuild -resolvePackageDependencies -project FitHappens.xcodeproj -scheme FitHappens; swift test --package-path FitHappensInboxKit; swift test --package-path FitHappensMCP; swift test --package-path FitHappensCore; swiftlint lint --strict --quiet. Failed: none. All package test suites passed; SwiftLint passed; the iOS Simulator build passed.
- **Owed:** health-access-pending's device gate, in [device-passes.md](device-passes.md).

## 2026-11-24 — Ask for Health access on every device (`effort/health-access`)

- **Result:** Health access is checked on each activation from Next Workout and Activity. In-flight requests survive scene changes and are shared safely. Both screens can retry when HealthKit still needs an answer, show request or read failures, and explain where to check when access is ready but data is empty.
- **Verification:** scripts/check-drift.sh passed strict SwiftLint, 78 Core tests, 9 FitHappensMCP tests, 1 FitHappensInboxKit test, package resolution, the pinned iOS Simulator build, and the handoff check.
- **Owed:** health-access's device gate, in [device-passes.md](device-passes.md).

## 2026-11-22 — TestFlight renewal on the mini — records closeout (`effort/testflight-renew-records`)

- **Result:** Recorded the companion app slice after jon-platform PR #165 merged at bd69a05: S1 from branch effort/testflight-renew. This S2 records the shared script; the mini installation and device gate remain owed to Jon.
- **Verification:** jon-platform PR #165 at head 58d02b0 lists both shell test runs, both syntax checks, scripts/check-index, git diff --check, and a real App Store Connect dry run as passed; it reports no hosted CI. `check-handoff --strict` passed during closeout.
- **Owed:** testflight-renewal's device gate, in [device-passes.md](device-passes.md).

## 2026-11-21 — TestFlight preflight fixes (`effort/testflight-script-fixes`; jon-platform #163 `effort/testflight-empty-upload-slots`)

- **Result:** `testflight`'s preflight now deletes this version and build's empty App Store Connect
  upload slots (`AWAITING_UPLOAD`) before it compares build numbers, and a dry run lists them
  without deleting. With `XCODEGEN=1`, it also regenerates the project and stops if that changes a
  tracked file. This PR records S2 and archives the brief.
- **Verification:** jon-platform #163 lists `scripts/test-testflight` and `bash -n scripts/testflight`
  passing; the architect reran both on jon-platform `main` (10f0420), under `/bin/bash` and Homebrew
  bash. `check-handoff --strict` passes. Jon's next Fit Happens release is the live check.

## 2026-11-21 — TestFlight and Production: cutover steps 9–10; the effort is done (`plan/testflight-renewal`)

- **Result:** Jon installed build 32 from TestFlight on the iPad and turned on sync, and the iPad
  received the program and history from Production. From now on, Jon's devices run only TestFlight
  builds. That finishes the cutover, and the brief moves to the archive. The mini's own setup stays
  in jon-platform `always-on-mac.md` Phase 2. The 90-day expiry is dispatched as
  [TestFlight renewal on the mini](efforts/archive/testflight-renewal.md) (jon-platform ADR-0010, Jon's
  call: release on its own 14 days ahead, and report by iMessage).
- **Verification:** Jon's check on the iPad.

## 2026-11-21 — Device pass: TestFlight and Production Dispatch 1; cutover steps 1–8 (`plan/testflight-script-fixes`)

- **Result:** Jon passed Dispatch 1's gate on a development build: Back Up Now and a restore on
  the same phone, the automatic backup, and the sync switch. The cutover then ran from Jon's MBP,
  which already had the `asc` key and the `cktool` token, rather than the mini:
  - **Step 1:** the App Store Connect app record exists. The mini's `testflight` setup and its
    Remote Control server are deferred; they aren't needed for the cutover.
  - **Step 2:** Development held exactly the six tables and the system `Users` type, with all 72
    expected fields. `exercises.increment` was missing until a revision set one exercise's
    increment to 5, because every exercise had synced it as null.
  - **Step 3:** Jon deployed the schema to Production.
  - **Step 4:** `testflight --no-upload` exported and verified the app with Production
    entitlements. The brief had it before the deploy, but the script runs the schema gate before
    it archives, so the brief now orders it after.
  - **Steps 5–8:** Jon backed up the development build, and `testflight` uploaded 1.0.0 (32),
    which processed as valid and is tagged `testflight/1.0.0-32`. He installed it over the
    development build, restored the backup, and turned on iCloud Sync. The records are in
    CloudKit Production.
  - Two app fixes landed for upload: all interface orientations (#30) and
    `NSHealthUpdateUsageDescription` (#31). Two `testflight` defects are dispatched as
    [testflight-script-fixes](efforts/archive/testflight-script-fixes.md).
- **Verification:** Jon's device check; the architect's Development schema exports against
  `cloudkit-expected-fields.txt`; the `--no-upload` run's bundle check; App Store Connect's
  processing of build 32; Jon's check of Production in the CloudKit console.

## 2026-11-20 — TestFlight and Production Dispatch 2: build fixture path (`effort/build-sh-fixture-path`)

- **Result:** Recorded the companion app slice after S1 merged from jon-platform branch effort/build-fixture-path in PR #156. The effort remains live for Jon’s cutover.
- **Verification:** jon-platform PR #156 is merged; its description lists all three fixture runs, each printing build checks passed.

## 2026-11-20 — TestFlight and Production Dispatch 1: App work (`effort/testflight-production-s2`; jon-platform #155 `effort/testflight-app-group-optional`)

- **Result:** Added the TestFlight release configuration and schema field contract, disabled sync by default with status reporting, and wired CloudSyncKit backup, restore, undo, and foreground automatic backup in the Program tab.
- **Verification:** scripts/check-drift.sh passed: strict SwiftLint, 72 Core tests, 9 FitHappensMCP tests, 1 FitHappensInboxKit test, package resolution, iOS Simulator build, and check-handoff --strict. testflight --dry-run was not run because it requires the Team key.
- **Owed:** TestFlight and Production Dispatch 1 (S1 in jon-platform, then S2 here)'s device gate, in [device-passes.md](device-passes.md).

## 2026-11-20 — Device passes: M1 S3, M3 S3, Tabs and ramps, and the bundle ID (`plan/record-device-passes`)

- **Result:** Jon passed these gates on device:
  - **M1 S3:** the program and history sync between his iPad and iPhone.
  - **M3 S3:** `propose_program` staged a proposal through the `fithappens` tunnel, and it was
    reviewed and applied in the app. No JSON was copied.
  - **Tabs and ramps Dispatch 1:** the three tabs and corrections.
  - **Tabs and ramps Dispatch 2:** the ramp shows as `10 @ 155 · 8 @ 165 · 6 @ 175` on Next Workout
    at 175 lb, on iPad and, after the new build, on iPhone. An earlier iPhone screenshot showed no
    ramp because the phone was still on a pre-tabs build, which syncs the ramp item but can't show it.
  - **Bundle ID and the review flash:** the iPhone runs the `com.jonphillips.fithappens` build with
    the program and history synced. Jon had changed the ID by hand earlier, so the lowercase app was
    likely already installed beside the old one. Apply no longer flashes "Review unavailable".

  Also removes the "M3 S1, M3 S2" gate line. That gate passed on 2026-11-19 (#17), and a later merge
  brought the line back.
- **Verification:** Jon's device check, with screenshots from iPad and iPhone.

## 2026-11-20 — Bundle ID and the review flash (`effort/bundle-id-and-review-flash`)

- **Result:** Pinned the app bundle ID to com.jonphillips.fithappens and kept the reviewed program visible while the review route pops.
- **Verification:** scripts/check-drift.sh passed; simulator CFBundleIdentifier: com.jonphillips.fithappens.
- **Owed:** Bundle ID and the review flash Dispatch 1's device gate, in [device-passes.md](device-passes.md).

## 2026-11-20 — Tabs and ramps Dispatch 2: Ramped sets (`effort/ramped-sets`)

- **Result:** Added ramp contracts, additive workout item storage, one resolver across workout and program displays, completion snapshots, and chat export; added MCP ramp read and proposal support.
- **Verification:** scripts/check-drift.sh passed: strict SwiftLint, 69 Core tests, 9 FitHappensMCP tests, 1 FitHappensInboxKit test, package resolution, pinned iOS Simulator build, and check-handoff --strict.
- **Owed:** Tabs and ramps Dispatch 2's device gate, in [device-passes.md](device-passes.md).

## 2026-11-20 — Three tabs (`effort/three-tabs`)

- **Result:** Added the Next Workout, Activity, and Program tabs; moved corrections into a shared model; projected the full program; and moved Chat Access export ownership to the app root.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, Core and helper tests, package resolution, and iOS Simulator build.
- **Owed:** Tabs and ramps Dispatch 1's device gate, in [device-passes.md](device-passes.md).

## 2026-11-19 — M3 Dispatch 2: Stage proposals in the review (`m3/s3-stage-proposals`)

- **Result:** Added propose_program validation and staging, plus the app inbox review, apply and discard claim flows, watcher lifecycle, and ready-count badge.
- **Verification:** scripts/check-drift.sh passed: strict SwiftLint, 58 Core tests, 8 FitHappensMCP tests, 1 FitHappensInboxKit test, pinned iOS Simulator build, and check-handoff --strict.
- **Owed:** M3 S3's device gate, in [device-passes.md](device-passes.md).

## 2026-11-19 — M3 · S1 + S2 device pass (`records/m3-d1-device-pass`)

- **Result:** Passed on Jon's iPhone. With Chat Access on and refreshed, the helper's `get_program`,
  `get_history`, and `get_activity` matched Next Workout (next workout A, every working weight), History
  (the last 90 days of completions), and Activity (the week's walks and the latest body weight) — called over
  stdio on the Mac, since the `fithappens` tunnel isn't set up yet. Also adds `DEVELOPMENT_TEAM` to
  `project.yml`: without it, every `xcodegen generate` dropped the signing team and device builds failed
  to register the bundle ID.
- **Verification:** Jon compared the three reads against the phone. After `xcodegen generate`, the project keeps
  `DEVELOPMENT_TEAM`, and Jon's device build signed with it.

## 2026-11-19 — M3 Dispatch 1: Review fidelity and read tools (`m3/s1-review-fidelity-read-tools`)

- **Result:** Added deliberate working-weight proposals, a complete exercise review, Core-owned contract errors, and the v1 iCloud export with three read tools.
- **Verification:** Strict SwiftLint; 54 Core tests; 6 FitHappensMCP tests; pinned iOS Simulator build; strict handoff check.
- **Owed:** M3 S1, M3 S2's device gate, in [device-passes.md](device-passes.md).

## 2026-11-19 — M1 · S2 + S4 and M2 · S1–S3 device passes

- **Result:** Passed on Jon's iPhone. **M2 S1 + S2:** Health read access granted; the app offered a
  finished Watch strength workout and recorded it at the workout's end; a declined offer stayed hidden.
  **M2 S3:** the Activity tab's calendar, walk distances, latest body weight, and progression line
  matched Health. **M1 S2 + S4:** weight steps, completion and rotation, undo confirmation, and date
  correction work, including the list-row buttons effort that folded into this gate. M2's done-when
  is met. M1 S3 (program paste, revisions, and second-device sync) is still owed.

## 2026-11-19 — M2 Dispatch 2: Activity (`m2/s3-activity`)

- **Result:** Added the Activity tab with a four-week strength and walking calendar, daily walk distances, latest body weight, and selectable progression from completion snapshots.
- **Verification:** scripts/check-drift.sh passed: strict SwiftLint, all 43 Core tests, package resolution, iOS Simulator build, and strict handoff check.
- **Owed:** M2 S3's device gate, in [device-passes.md](device-passes.md).

## 2026-11-19 — List-row buttons (`effort/list-row-buttons`)

- **Result:** Weight controls now have independent 44-point targets; History actions use borderless buttons; `project.yml` declares the shared app scheme.
- **Verification:** `scripts/check-drift.sh` passed unchanged, including SwiftLint, all 35 Core tests, the iOS app build, and `check-handoff --strict`.

## 2026-11-16 — Health access and Watch workout linking (`m2/s1-health-workout-linking`)

- **Result:** Added HealthKit read access, an injectable HealthClient, recent Watch workout matching, and the offer to link an eligible workout to a completion.
- **Verification:** scripts/check-drift.sh passed: 29 Core tests, strict SwiftLint, and the iOS Simulator build.
- **Owed:** M2 S1, M2 S2's device gate, in [device-passes.md](device-passes.md).

## 2026-11-16 — M1 S3 — Program import and review (`m1/s3-program-import-review`)

- **Result:** Added paste import, a review of proposed program changes, ChatGPT instructions copying, and review-based reapplication of accepted revisions.
- **Verification:** scripts/check-drift.sh passed strict SwiftLint, all 29 Core tests, package resolution, the iOS Simulator build, and strict handoff closeout.
- **Owed:** M1 S3's device gate, in [device-passes.md](device-passes.md).

## 2026-11-16 — M1 S2 + S4 — Next Workout and history (`m1/s2-next-workout`)

- **Result:** Added the Next Workout surface, transactional completion and weight stepping, rotation, short editable history, date correction, and undo confirmation. Unified canonical program projection so history snapshots retain the prescribed values.
- **Verification:** scripts/check-drift.sh passed strict SwiftLint, all 29 Core tests, package resolution, the iOS Simulator build, and the handoff hygiene check.
- **Owed:** M1 S2, M1 S4's device gate, in [device-passes.md](device-passes.md).

## 2026-11-15 — M1 Dispatch 1: scaffold and Core program application (`m1/s0-scaffold`)

- **Result:** Added the iOS scaffold, synced schema, versioned program decoder and change set, atomic program reconciliation with revision history, deterministic duplicate convergence, and reusable CI caller.
- **Verification:** scripts/check-drift.sh passed strict SwiftLint, 24 Core tests, package resolution, the iOS Simulator build, and strict handoff closeout.
- **Owed:** none. Second-device sync is checked in M1's done-when, once S3 can accept a program.
