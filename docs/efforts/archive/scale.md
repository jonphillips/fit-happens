# Effort — The scale feeds Health through the mini

Status: Ready
Summary: A headless listener on the mini connects to the Renpho ES-CS20M whenever someone steps on, and
drops each weigh-in into the iCloud Drive inbox. The iPhone app decides whether it's Jon's and writes the
first one of each weigh day into Health as body mass and body fat %.

**Why:** Jon, 2026-12-11: the scale arrived; read it from the mini "without going through their proprietary
app". Also: "I tend to weigh myself a lot and my weight goes up about 4lbs a day … I think a lot of noise", and
on body fat: "Let's do body fat% into Health and see what we think of the data."

**Calls made here (Jon ratifies by merging the plan PR):**

- **Body fat % goes to Health only.** No screen in Fit Happens, no field in the chat export (ADR-0005 D5).
- **Jon's profile lives in a file on the mini**, not in the repo and not synced: the scale needs height,
  birth date, and sex to compute body fat. Without the file, readings carry weight only.
- **"Is this you?" sits on Next Workout**, above the workout like the waist check-in: Jon opens that screen
  every day.
- **The weigh day starts at 4 am** (ADR-0005 D4).

**Decisions:** ADR-0005 (amended 2026-12-11 in this plan PR). Protocol: [scale-protocol.md](../../scale-protocol.md).
Seam: jon-platform `SEAM-LEDGER.md` § Headless Mac listener; this is its second consumer, so note the evidence
there at closeout, nothing more.

## Dispatch 1 — The listener on the mini

### Protocol (Core, `ScaleProtocol`, pure)

- **Frames:** build the four outgoing frames of [scale-protocol.md](../../scale-protocol.md) and parse the
  incoming ones (`11`, `14`, `18`; everything else is ignored). One `allowedWrite(_:)` check that refuses any
  frame not in exactly those four shapes, including a non-zero mode byte in `90` (ADR-0005 D2).
- **A session value** fed one incoming frame at a time, returning the frames to send and, at most once per
  power-on, a finished `ScaleWeighIn`. On a power-on frame it sends the four frames once (re-armed by the
  power-off). It finishes on a `18` result with a final status and slot 9. It doesn't use `14` frames: they
  never flag final on this unit. A power-off with no result logs and finishes nothing.
- **The guest profile** comes from `ScaleProfile` (height cm, birth date, sex) when there is one, else the
  fallback in the protocol doc. Last weight: the previous result this process saw, else 70.00 kg.

### The reading file (Core, `ScaleReading`)

JSON, `Codable`: `version` 1, `id` (fresh UUID), `takenAt` (ISO 8601 with offset, when the result arrived),
`kilograms` (as sent, two decimals), `resistanceOhms`, and `bodyFatPercent` only when the profile was Jon's
and both resistance and body fat are above 0. Staged with
`HandoffInbox(root: folder.inboxURL, fileExtension: "fhreading").stage(json, slug: "reading", now:)`, the
folder from `ChatAccessHelperFolder.existing(...)` as the MCP helper finds it.

### The app (`FitHappensScaleListener`, macOS)

- A headless app target (`LSUIElement`), `NSBluetoothAlwaysUsageDescription` ("Fit Happens listens for the
  bathroom scale and sends its readings to your iPhone."), with a LaunchAgent plist copied into
  `Contents/Library/LaunchAgents` by `project.yml` as Vinyl Fever's poller does, but `RunAtLoad` and
  `KeepAlive` true and no `StartInterval`.
- CoreBluetooth: scan unfiltered, connect to the peripheral named `ES-CS20M`, discover `1A10`, subscribe to
  `2A10`, write `2A11` with response, in the session's order. On disconnect, scan again. Nothing else.
- The profile: `~/Library/Application Support/FitHappensScaleListener/profile.json`
  (`{"heightCentimeters": 180.3, "birthDate": "1970-05-01", "sex": "male"}`), read at each power-on. Missing
  or unreadable is logged and falls back.
- `os.Logger` lines for: connected, result (kg only), staged, and every refusal or failure.
- A `scripts/install-scale-listener.sh` that builds Release and installs it into `/Applications`, and how to
  register the agent, modeled on Vinyl Fever's `build-listening-poller`.

### Tests (Core)

- The 2026-12-11 bytes from the protocol doc: the session sends exactly the four frames (with the clock from
  an injected date) after the power-on, ignores the replies and `14`s, and finishes once on the `18` with
  35.85 kg; a second power-on sends them again.
- `allowedWrite` refuses a `90` with mode 1, a `96` outside slot 9, a bad checksum, and an unknown command.
- A `18` with body fat and resistance becomes `bodyFatPercent`; with either 0, or the fallback profile, it's
  absent. A `18` with slot 0 or a non-final status finishes nothing.
- `ScaleReading` round-trips; `takenAt` keeps its offset.

**Done when:**
- `scripts/check-drift.sh` passes, and the tests above exist.
- Closeout (ADR-0005 D16). The device gate, on the mini: install, grant Bluetooth once, write `profile.json`,
  step on barefoot. A `.fhreading` file appears in the container's inbox with the scale's weight (kg) and a
  non-zero `bodyFatPercent`; after a restart of the mini, a second step-on makes a second file.

## Dispatch 2 — The phone writes Jon's into Health

Builds on Dispatch 1's `ScaleReading`.

### Deciding (Core, `ScaleAttribution`, pure)

- `weighDay(of: Date, calendar:)`: the 4 am-to-4 am day the reading belongs to.
- `decide(reading, latestBodyMass: pounds?, dayHasSample: Bool, dayHasPendingAsk: Bool) -> .write / .ask /
  .discard / .wait`. In order: the day already has a Fit Happens sample → discard; an earlier reading of that
  day awaits an answer → wait; no body mass → ask; within ±3 lb → write; within ±8 lb → ask; else discard.
  Band widths are constants in one place (open-questions).
- Readings are decided oldest first by `takenAt`.

### Processing (`ScaleReadingsModel`, beside `ChatInboxModel`)

- Watches the inbox for `.fhreading` whenever the app is active, **whether or not Chat Access is on**, with
  `ChatInboxItemKind(fileExtension: "fhreading", expiresUnclaimed: true, datesProcessedByClaim: true)`.
- **write:** save to Health, then claim. **discard:** claim. **ask:** keep the file unclaimed and list it.
  **wait:** leave it. A failed save leaves the file for next time and logs.
- `latestBodyMass` and `dayHasSample` come from Health: `bodyMassSamples` over the weigh day, filtered to
  this app's source.

### Health (`HealthClient`)

- **New:** `saveScaleReading(ScaleReading) throws` and a source filter on body mass samples (or a
  `fitHappensBodyMassSamples(start, end)`). Body mass in kilograms as sent; body fat % as `.percent()`
  (21.4 → 0.214) when present. Both at `takenAt`, `HKMetadataKeySyncIdentifier` `"<id>.mass"` and
  `"<id>.fat"`, version 1, `HKMetadataKeyWasUserEntered` false.
- **Permissions:** add `.bodyMass` and `.bodyFatPercentage` to the share set (and body fat to nothing read).
  One sheet, in the existing request.
- **`NSHealthUpdateUsageDescription`:** "Fit Happens saves the waist measurement you enter and your weight
  and body fat from the bathroom scale to Health. It writes nothing else."

### Next Workout: "Is this you?"

- Each reading waiting on an answer is a row above the workout: "Is this you? 183.4 lb · Tue 6:42 am",
  **Yes** and **No**. Yes writes it (re-deciding first, so a day that gained a sample meanwhile discards it);
  No claims it. Either way the row goes and the readings waiting behind it are decided.
- Pounds on screen, one decimal; nothing about body fat.

### Tests (Core)

- `weighDay`: 3:59 am belongs to the day before, 4:00 am to that day, across a DST change.
- `decide`: each branch, including exactly ±3 and ±8 lb, and a day with a sample discarding a borderline
  reading without asking.
- Oldest first: a 6:40 ask holds a 7:10 reading of the same weigh day; after Yes the 7:10 is discarded,
  after No it is decided on its own.
- kg → lb and percent conversions.

**Done when:**
- `scripts/check-drift.sh` passes, and the tests above exist.
- Closeout (ADR-0005 D16). The device gate, on Jon's iPhone with the TestFlight build: Health asks once for
  Weight and Body Fat Percentage; Jon steps on barefoot, opens Fit Happens, and the Health app shows weight
  and body fat from Fit Happens at that time; a second weigh-in that day writes nothing; Activity's Body
  section shows the new weight; someone else's weigh-in shows nothing.

**Notes.** No schema change, no CloudKit change. The chat export already carries body weight from Health
(ADR-0006 D3), so a chat sees the scale's weight with no change, and no body fat.
