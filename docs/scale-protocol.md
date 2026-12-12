# Renpho ES-CS20M protocol, as tested

Summary: What the mini sees from Jon's scale and what it must send, observed on 2026-12-11 with a
CoreBluetooth test script. It matches ble-scale-sync's `src/scales/es-cs20m.ts` (the "#436" AE00 revision),
which is the reference for anything not seen here. ADR-0005 D1 and D2 rest on it.

## The unit

- Advertises as **`ES-CS20M`**, connectable, **no service UUIDs**, so scan unfiltered and match the name.
  Manufacturer data is constant (company 0x1A10, then the scale's own address): no weight is broadcast.
- Firmware `V09.0`, serial `FB010020 1CBC`, battery 64% on arrival.
- Services: Battery, Device Information, **`1A10`** (notify `2A10`, write-with-response `2A11`), and
  **`AE00`** (`AE01` write-without-response, `AE02` notify). AE00 marks this revision; nothing is
  written to or read from it.
- Connecting and only subscribing gets a power-on frame and nothing else. Weight flows only after the
  handshake below.

## Frames

Every frame is `55 AA <cmd> <length u16 BE> <payload> <sum8>`, where sum8 is the low byte of the sum of
every byte before it. All multi-byte numbers are big-endian. Weights are always kilograms × 100,
whatever unit the display shows.

### From the scale (notify on `2A10`)

| Cmd | Meaning | Layout (byte offsets in the whole frame) |
| --- | --- | --- |
| `11` | Power | `[5]` 01 on, 00 off. `[6]` the display unit: 1 kg, 2 lb (Jon's), 3 st:lb, 4 st. On comes right after subscribing; off about 20 s after the weigh-in. |
| `14` | Live weight | `[5]` status, `[8-9]` kg × 100, `[10-11]` resistance. About 5 a second. On this unit the status was always `00`, so a 14 is never final. |
| `18` | **Result** | `[5]` status (low nibble 1 = final), `[7]` profile slot (9 = the guest we sent), `[8-11]` kg × 100 (u32), `[12-13]` resistance in ohms, `[14-15]` BMI × 10, `[16-17]` body fat % × 10. Arrives about 3 s after the weight holds steady. |
| `15` | A stored earlier weigh-in | Ignore. |
| `10`, `16`, `17` | Replies to `90`, `96`, `97` | Ignore. |

### To the scale (write with response on `2A11`), after each power-on

Sent once per power-on frame, in this order. Nothing is sent at connect.

| Cmd | Payload | Meaning |
| --- | --- | --- |
| `91` | `01` | Acknowledge power-on. |
| `97` | `01`, Unix seconds (u48), sign (1 = behind UTC), whole hours | Set the clock. |
| `96` | `(sex << 4) \| 9`, year (u16), month, day, height cm × 10 (u16), last weight kg × 100 (u32), `AA`, `FF`, `05` | The guest profile: slot 9 with mask `FF` is not stored as a user. Sex 1 male, 2 female. `AA` is the standard body-fat method; `05` runs the resistance pass. The scale computes the result's BMI and body fat from it. Last weight is never 0 (the scale refuses it). |
| `90` | unit, `00`, `00`, `00` | Display unit, echoing the power frame's `[6]`. The third byte is the measuring **mode and must stay 0**: a non-zero mode left a ble-scale-sync user's unit stuck. |

Any frame not of these four exact shapes must not be written (ADR-0005 D2).

When Jon's profile file is missing or unreadable, the listener sends the synthetic guest profile used in
the run below (male, 1980-01-01, 170.0 cm). It is only a valid scale handshake profile; the listener never
attributes body-fat results from this fallback to Jon.

## The 2026-12-11 run

On carpet, in socks, with a made-up guest profile (male, 1980-01-01, 170.0 cm, 70.00 kg):

```
→ 55 aa 91 00 01 01 92
→ 55 aa 97 00 09 01 00 00 6b 1c 28 79 01 05 ce
→ 55 aa 96 00 0e 19 07 bc 01 01 06 a4 00 00 1b 58 aa ff 05 4c
→ 55 aa 90 00 04 02 00 00 00 95
← 55 aa 11 00 0a 01 02 01 00 00 00 00 00 00 00 1e   power on, display lb
← 55 aa 17 00 02 01 01 1a                           replies
← 55 aa 16 00 01 09 1f
← 55 aa 10 00 01 01 11
← 55 aa 14 00 07 00 00 00 0e 33 00 00 5b            36.35 kg, settling (×30 or so)
← 55 aa 18 00 0d 01 01 09 00 00 0e 01 00 00 00 7c 00 00 ba
                                                    result: 35.85 kg, 0 ohm, BMI 12.4, body fat 0
← 55 aa 11 00 0a 00 02 01 00 00 00 00 00 00 00 1d   power off (~21 s later), then disconnect
```

A second step-on reconnected and gave a second result (36.35 kg) the same way. Resistance and body fat were
0 because of socks. A barefoot result with a non-zero body fat hasn't been seen yet; Dispatch 1's
device gate checks it.
