# Ridgeline

A watch face for the **fēnix 9 Pro 51mm (AMOLED)** and the **fenix 8 Solar
(47mm and 51mm, MIP)**, laid out like the stock fenix face, with every data
slot changeable on the watch. Its icons are the shared Material Symbols set the
other FenixFace faces use.

<img src="../docs/previews/ridgeline.png" width="300" alt="Ridgeline on the fēnix 9 Pro 51mm">

A simulator capture on the fēnix 9 Pro 51mm with sample data. `docs/preview.png`
is the original layout mock (rendered by `tools/preview.py` with stand-in fonts).
The slots:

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
| Top left / Top right (gauges) | Steps / Floors | any field; the arc fills toward its goal |
| Upper left / Upper right | Sunrise/sunset / Weather | any field |
| Ring | Battery days | any field; the ring fills with its progress |
| Center | Notifications | any field |
| Graph left / Graph right | Body Battery (12h) / Stress (4h) | Body Battery, Stress, Heart rate (4h), Steps (7 days), Altitude |
| Bottom | Heart rate | any field |

Fields come from the shared `Metric` module (`shared/source/Metric.mc`), the
same code and numbers as the other faces: heart rate, Body Battery, stress,
steps, floors, intensity minutes, active calories, total calories, distance,
notifications, battery %, weather, sunrise/sunset (the next one), UV index,
altitude, this week's run and bike distance, next calendar event, training
status, recovery time, or off. Ridgeline adds battery in days and solar
intensity. Also: accent colour (the shared palette, Glacier by default), which
marks the newest bar of a heart-rate, steps or altitude graph.

Colours follow the other faces: a coral heart, a gold sun with a light grey
cloud, a yellow sunrise, an orange flame, a grey bell (`Metric.iconColor`).
Steps, floors and intensity minutes are grey, icon and gauge, until the day's
goal is met, then green (as on Crest and Titan). The battery icon is green,
amber at 30 % and coral at 15 %; its ring is plain white. The time is
coloured like Titan's: hours and colon in a silver gradient, minutes white.

Each icon is sized to the numbers beside it: its longer side about as long as
the figures are tall (the heart a little more), from Ridgeline's own sizes of
the shared icon fonts (24, 32 and 39 px boxes on a 454 px screen,
`make_icon_font.py` OWN_BOXES). `Fields.glyphInk` holds how much of its box
each glyph fills, so the gap to the number is the same for every icon. The
sunrise/sunset time uses the smallest system font. The lines' bends are
rounded.

Body Battery and stress graphs are levels: each bar is on a fixed 0-100 scale
in Garmin's colour for that level (the shared `Metric.levelInk`).

Settings store the shared Metric ids, so a copy installed before 2026-12-19
(with Ridgeline's old numbering) needs its slots picked again.

The phone apps can't change these settings for a sideloaded or beta copy.
Use the watch menu instead.

## Tuning the look

Every position and size is a constant at the top of
`source/RidgelineView.mc`, written as a fraction of screen width so one set
works on both sizes. Change, rebuild, check in the simulator.

## Regenerating resources and the preview

The settings XML, strings and launcher icon come from `tools/gen_resources.py`;
its field and slot lists must match `source/Fields.mc` and `source/Cfg.mc`
(run it without `-I`, so Python finds Pillow; then restore
`resources/drawables/launcher_icon.png` with git if only its bytes changed).
It needs Python with Pillow.

```sh
python3 tools/gen_resources.py .          # rewrites resources/
python3 tools/preview.py docs/preview.png  # layout mock
```

## fēnix 9 Pro 51mm (AMOLED)

- **Always-on.** When the watch is lowered on an AMOLED screen
  (`requiresBurnInProtection`), the face draws only the time and date,
  dimmed, in their usual places, and moves them up to 2 px each way to a new
  spot every minute. About 3% of the screen is lit (Garmin's limit is 10%).
  The MIP fenix 8 Solar keeps the full face.
- **Time** is H:MM with AM or PM beside it on a 12-hour clock, HH:MM on a
  24-hour clock. There are no seconds.

## Icons

The icons are glyphs from the shared icon fonts that `tools/make_icon_font.py`
builds from Google's Material Symbols, one set per screen size in
`resources-round-<size>/fonts/`. After changing the icon set, regenerate them
from `FenixFace/`:

```sh
python3 tools/make_icon_font.py --face ridgeline
```

## Known limits

- **AMOLED fēnix 8 models aren't in the device list yet.** The always-on view
  would work on them; they'd only need adding to `manifest.xml` and a font set
  for their screen size.
- **Training Readiness, HRV Status, Recovery time** aren't wired in. Third-party
  faces get limited access to these, if any.
- **Sunrise/sunset** needs a recent location. If it shows `--`, do a short GPS
  activity or sync weather once.
- If you ever publish this, remove anything that copies Garmin's branding. The
  layout is inspired by the stock face; the name and code are yours.
