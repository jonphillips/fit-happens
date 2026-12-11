# ADR-0005 — Scale readings: a Mac listener, the iCloud Drive inbox, and Jon's weight band

*Status: **proposed** — 2026-11-15, ratified by Jon merging the plan PR that adds it; amended 2026-12-11
(the scale is chosen, one reading a day, body fat %).
Seam: jon-platform `SEAM-LEDGER.md` § Headless Mac listener on the always-on host (Vinyl Fever's listening
poller).*

Summary: A small headless Mac app on the always-on mini connects to the Renpho ES-CS20M whenever someone
steps on it and drops one file per weigh-in into the app's iCloud Drive container. The iPhone app picks
them up, decides by weight band whether each is Jon's, and writes the first one of each day into Health as
body mass and body fat %. Nothing is stored in the app's database.

## Context

Jon wanted a Bluetooth scale whose readings the M6 mini receives automatically. Other people use the
scale (2026-11-15). As far as we know, a Mac can't write into the iPhone's Health store, so readings have
to pass through the phone. The scale arrived 2026-12-11 and was read from the mini that day
([scale-protocol.md](../scale-protocol.md)).

## Decision

### D1 — The scale: Renpho ES-CS20M, by connection (amended 2026-12-11)

*Was: buy a scale that implements the standard Weight Scale Service or broadcasts readings unencrypted,
so the mini can listen without pairing and without blocking the vendor's app.*

The scale is a Renpho ES-CS20M, firmware V09.0 (the revision with the AE00 service). It advertises
only its name and address; no weight is broadcast. The listener connects and sends the four frames the
Renpho app sends after each power-on; the scale then streams weight and a final result frame. No pairing
or bonding is involved. The bytes are in [scale-protocol.md](../scale-protocol.md), tested on Jon's unit
2026-12-11 and matching ble-scale-sync's ES-CS20M adapter.

While the mini is connected, the Renpho app can't be. Nobody in the house uses it (Jon, 2026-12-11), and
we'd rather depend on our own listener than on Renpho's app and cloud.

### D2 — The listener

A separate headless macOS app bundle in this repo, built from the Core package, with
`NSBluetoothAlwaysUsageDescription`. It starts from a LaunchAgent embedded in its bundle (Vinyl
Fever's `VinylFeverListeningPoller` pattern) and stays running (`KeepAlive`), not on an interval,
since readings come whenever someone steps on. It holds the Bluetooth grant, which is why it's an app
bundle and not a bare helper.

It writes only the four frames of D1, each checked against an allow-list before it goes out, so no
setting the scale stores can change by accident (ble-scale-sync found a mode byte that left a unit stuck).

### D3 — Transport

One small file per weigh-in, written into the app's iCloud Drive container through ChatAccessKit's
helper-side folder and `HandoffInbox`, as its own item kind (`.fhreading`). It holds a fresh UUID, the
time, the weight in kilograms as the scale sent it, and body fat % when the scale computed one from Jon's
profile (D5). The listener runs no sync engine. The iPhone app processes reading files automatically,
whether or not Chat Access is on: readings are facts, not proposals, so they skip review. Processed files
move to `Processed/` and follow the kit's retention. Readings reach Health the next time the app runs;
each keeps its own timestamp, so history is still right.

### D4 — Whose reading, and which one counts (amended 2026-12-11)

Attribution uses a band around Jon's **latest body-mass sample in Health**, so it moves with him:

- Inside the inner band: Jon's. Written to Health automatically.
- Between the inner and outer band: listed under "Is this you?" in the app. Yes writes it; No
  discards it.
- Outside the outer band: not Jon's. Never written, never shown.
- No body mass in Health yet: every reading asks.

The band widths are open (a starting point: ±3 lb inner, ±8 lb outer). Other people's weights are
never written to Health and are kept only as the raw file until retention removes it.

**One reading a day** (added 2026-12-11). Jon weighs often and swings about 4 lb a day, so only the first
reading attributed to him in a **weigh day** counts. A weigh day runs from 4 am to 4 am local, so a
midnight weigh-in doesn't count as the next morning's. A day that already has a body-mass sample written by
Fit Happens takes no more; later readings that day are discarded without asking, even borderline ones.
First of the day beats lowest of the day: it's the same conditions every morning, it's final when it
arrives, and the lowest is biased by post-workout sweat. Readings are decided oldest first, and while one
waits on "Is this you?", later readings of that weigh day wait behind it.

### D5 — Writing to Health (amended 2026-12-11)

Each sample is written with Health's sync identifier derived from the reading's UUID (version 1), so a
retry or a second device can't duplicate it. The Activity view then reads body mass from Health like
any other source (ADR-0004).

**Body fat %** (added 2026-12-11) goes to Health with the same reading, same timestamp, and the same
one-a-day rule. The scale computes it from its foot-to-foot resistance and the profile the listener sends
(Jon's height, birth date, and sex, from a file on the mini), with Renpho's formula. It's noisy (hydration
moves it a point or two) and only a slow trend means anything, so it goes to Health and nowhere else: no
screen in Fit Happens and no field in the chat export. Jon judges it from the Health app after a few weeks
(Jon, 2026-12-11: "see what we think of the data"). A reading taken in socks carries no resistance, and then
no body fat is written.

## Open

- Whether macOS 27 can write to the user's Health store. If it can, the phone hop could go, but D3
  still works either way.
- Whether body fat % earns its place (D5), after a few weeks of data.
