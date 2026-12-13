# Effort — The scale listener registers its own agent

Status: Ready
Summary: The scale listener's bundled LaunchAgent can't be loaded the way `install-scale-listener.sh` says. The
listener registers the agent itself through `SMAppService`, as Vinyl Fever's poller does, and the script runs
that registration. A disconnect after the scale powers off stops logging as an error.

## Why

Jon, 2026-12-12, on the mini after #70 merged: `launchctl bootstrap "gui/$(id -u)" "…/Contents/Library/
LaunchAgents/FitHappensScaleListener.plist"` → `Bootstrap failed: 5: Input/output error`. The plist names its
program with `BundleProgram`, which only `SMAppService` resolves; `launchctl bootstrap` on a path needs an absolute
`Program`. Vinyl Fever's poller ships the same kind of plist but registers it with `SMAppService.agent(plistName:)`
from its own window. The scale listener has no window, so nothing registers it. The `scale` brief asked for the
script to say "how to register the agent" and didn't say how; that gap is the architect's.

To unblock the device gate the same day, the architect loaded a hand-written
`~/Library/LaunchAgents/com.jonphillips.fithappens.scalelistener.agent.plist` (an absolute `Program`, the bundle's
label, `RunAtLoad` and `KeepAlive`). That isn't the platform shape (jon-platform `always-on-mac.md`: a headless
helper runs from "a LaunchAgent inside the helper's bundle"), and it holds the label the bundled agent needs. Two
weigh-ins (58.8 kg and 85.9 kg, 11:47 and 11:52) then came through from the bathroom one floor down, so Bluetooth
reach is settled.

Every power-off also logs `Disconnected: The specified device has disconnected from us.` as an error, twice in
those two weigh-ins. That is the scale's normal end of a session, and it buries real failures.

## Dispatch 1 — Register through `SMAppService`

### The listener (`FitHappensScaleListener`)

- **Two ways to launch.** With `--listen`, it listens exactly as today. With no arguments (a Finder double-click,
  `open`, or the script), it registers and quits: `SMAppService.agent(plistName: "FitHappensScaleListener.plist")`,
  `register()` unless the status is already `.enabled`. It then logs the resulting status at `.notice` and prints it
  to stdout; on `.requiresApproval` it also calls `SMAppService.openSystemSettingsLoginItems()`; a thrown error
  logs, prints, and exits non-zero. A plain launch never starts a second listener.
- **`--unregister`** calls `unregister()`, reports the same way, and quits.
- **The agent plist** keeps `BundleProgram` and gains `ProgramArguments`
  `["Fit Happens Scale Listener", "--listen"]`, as Vinyl Fever's carries `--poll`. `RunAtLoad` and `KeepAlive` stay.
- **Disconnects:** `didDisconnectPeripheral` with `CBError.peripheralDisconnected` (or no error) logs
  `Scale disconnected` at `.notice`. Any other error stays `.error`.

### `scripts/install-scale-listener.sh`

In order:

1. Build Release as today.
2. **Retire the hand-made agent:** if `~/Library/LaunchAgents/com.jonphillips.fithappens.scalelistener.agent.plist`
   exists, `launchctl bootout "gui/$(id -u)/com.jonphillips.fithappens.scalelistener.agent"` (ignore "not loaded")
   and delete that file. Say so in one line.
3. Copy the app into `/Applications` as today.
4. Run the installed app with no arguments, wait for it to quit, and stop with its message if it failed.
5. `launchctl kickstart -k "gui/$(id -u)/com.jonphillips.fithappens.scalelistener.agent"` so the new build is the
   one running; then `launchctl print` that service and exit non-zero unless it's running. On
   `requiresApproval`, print: allow "Fit Happens Scale Listener" in System Settings → General → Login Items, then
   run the script again.
6. Print what's left: grant Bluetooth if asked, and the optional `profile.json` (as today). Drop the
   `launchctl bootstrap` and `bootout` instructions; uninstall is the app with `--unregister`.

Running the script twice in a row is harmless and leaves one listener running.

### Tests

Nothing new in Core: the change is launch plumbing. `check-drift.sh` and the listener's Release build cover the
compile. The device gate covers the behavior.

**Done when:**
- `scripts/check-drift.sh` passes, and the listener Release build passes.
- Closeout (ADR-0005 D16). No new gate line: the setup line "Before scale's gate" and the `scale` gate's mini
  half in `device-passes.md` are this dispatch's gate.

**Notes.** No schema, CloudKit, or iPhone change, so no new TestFlight build is owed for this dispatch. Seam
(jon-platform `SEAM-LEDGER.md` § Headless Mac listener): the registration now matches Vinyl Fever's, which is the
seam's trigger; the closeout notes that in the ledger and stops there.
