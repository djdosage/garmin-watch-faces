# Ridgeline

A watch face for the **fenix 8 Solar (47mm and 51mm, MIP)**, laid out like the
stock fenix face, with every data slot changeable on the watch.

<img src="docs/preview.png" width="300" alt="Ridgeline layout mock">

The image is a mock rendered by `tools/preview.py` from the same layout
numbers, with stand-in fonts. It is not a simulator screenshot.

```
      ╭──── gauge ────╮ ╭──── gauge ────╮
         [Top left]   |   [Top right]
   [Upper left ...........]   [Upper right]
   11 19 ⁵⁹                  ( Ring )
   Sat 19        [Center]
       ▂▅▃▇  [Graph L]   [Graph R] ▅▇▃▆
                 [Bottom]
```

## Build

You need the Connect IQ SDK and a developer key (you already have both if
you've built a face before).

**VS Code:** open this folder, then Command Palette, **Monkey C: Build for
Device**, and pick `fenix8solar51mm` or `fenix8solar47mm`.

**Command line:** Ridgeline lives in the FenixFace project, so from `FenixFace/`:

```sh
tools/build.sh run ridgeline fenix8solar51mm   # build and open in the simulator
tools/build.sh prg ridgeline fenix8solar51mm   # release .prg in ridgeline/bin/release/
```

Or by hand, from this folder:

```sh
monkeyc -d fenix8solar51mm -f monkey.jungle -o bin/Ridgeline.prg -y ../developer_key.der -w
```

To try it in the simulator first: `monkeydo bin/Ridgeline.prg fenix8solar51mm`.

If the build stops on type errors, set **Monkey C: Type Check Level** to
`Gradual` in VS Code settings (or add `-l 1` on the command line) and send me
the error text.

## Install on the watch

1. Plug the watch in over USB. Quit Garmin Express first; it holds the USB connection.
2. The fenix 8 shows up as an MTP device, not a drive. Windows opens it in
   File Explorer. On a Mac use **OpenMTP** (free), because Finder can't see it.
3. Copy `bin/Ridgeline.prg` into `GARMIN/APPS`.
4. Unplug. On the watch: hold **UP**, then **Watch Face**, scroll to **Ridgeline**, and **Apply**.

## Choose your data fields

On the watch: hold **UP**, then **Watch Face**, then **Ridgeline**, then **Customize**. Each
slot opens a list; pick a field and it saves immediately.

| Slot | Default | Can show |
|---|---|---|
| Top left / Top right (gauges) | Intensity min / Steps | any field; the arc fills toward its goal |
| Upper left / Upper right | Sunrise/sunset / Weather | any field |
| Ring | Battery days | any field; the ring fills with its progress |
| Center | Body Battery | any field |
| Graph left / Graph right | Heart rate (4h) / Steps (7 days) | Heart rate, Body Battery (12h), Stress, Steps, Altitude |
| Bottom | Heart rate | any field |

Fields: heart rate, Body Battery, steps, intensity minutes, calories, stress,
floors, distance, battery %, battery days, weather, sunrise/sunset, altitude,
notifications, solar intensity, or off. Also: accent colour, and seconds on/off.

The phone apps can't change these settings for a sideloaded or beta copy.
Use the watch menu instead.

## Tuning the look

Every position and size is a constant at the top of
`source/RidgelineView.mc`, written as a fraction of screen width so one set
works on both sizes. Change, rebuild, check in the simulator.

## Regenerating resources and the preview

The settings XML, strings and launcher icon come from `tools/gen_resources.py`;
its field and slot lists must match `source/Fields.mc` and `source/Cfg.mc`.
It needs Python with Pillow.

```sh
python3 tools/gen_resources.py .          # rewrites resources/
python3 tools/preview.py docs/preview.png  # layout mock
```

## Next: fenix 9 Pro 51mm (AMOLED)

The owner's watch is a **fenix 9 Pro 51mm AMOLED**, which this face doesn't
target yet. To support it:

1. **Device id.** Third-party projects list `fenix9pro51mm` (466x466
   AMOLED). Confirm it in the SDK Manager, then add it to `manifest.xml`.
   The layout is in screen fractions, so it scales without changes.
2. **Always-on mode.** In `onEnterSleep`, when
   `System.getDeviceSettings().requiresBurnInProtection` is true, draw a
   minimal face: time (plus the date, if it fits). Keep it under about 10% of
   pixels lit, and shift it a few pixels each minute so no pixel stays on too
   long.
3. **Seconds.** AMOLED watches skip `onPartialUpdate` in low-power mode, so
   show seconds only while the watch is awake.
4. Check the low-power view in the simulator's burn-in / heat-map view before
   installing.

## Known limits

- **AMOLED fenix 8 models aren't supported.** They need a separate burn-in-safe
  always-on mode.
- **Training Readiness, HRV Status, Recovery time** aren't wired in. Third-party
  faces get limited access to these, if any.
- **Sunrise/sunset** needs a recent location. If it shows `--`, do a short GPS
  activity or sync weather once.
- **Seconds** keep ticking in low-power mode. If the watch decides that costs too much
  power, they hide until the face is reloaded.
- If you ever publish this, remove anything that copies Garmin's branding. The
  layout is inspired by the stock face; the name and code are yours.
