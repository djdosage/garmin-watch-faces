# Garmin watch faces

Seven Connect IQ watch faces built on one shared engine, plus Ridgeline (its own code) and the Ride data field for the Edge 850:

- **Alpine**: a calm digital face with a battery arc, the date and weather, a big two-weight time, Body Battery and stress bars, one row of stats, and a steps arc.
- **Ridge**: a dense ring-based face. Six goal rings (three above the clock, three below), two readouts on each side of a single-weight clock, and a history band (7-day steps, 4-hour heart rate or 24-hour Body Battery).
- **Summit** (prototype, not released): a very large stacked time in a dial divided by eight lines, with six fields around it and a curved bar each side.
- **Massif**: a very wide time across the full dial, under a week strip, with two rows of data, the date in a tab under the rim and a field in a tab above the bottom one.
- **Meridian**: hour, minute and second hands over three sub-dials, inside a finely ticked ring that carries two gauges.
- **Titan** (fēnix 9 Pro 51mm only, sideload): matched to a fēnix 9 render (`store/fenix/reference.png`). A big square silver-and-white time between two steel bays, ticked gauges that follow the dial then run flat along the bays (steps, floors, Body Battery, stress), a big rain ring round the weather (the next 12 hours clockwise from now at the top, lit blue where rain is likely, white for snow and violet for sleet or a mix), a smaller heart-rate ring that counts the seconds, the date above and battery + notifications below. Its static surfaces are one dithered bitmap from `tools/make_titan_art.py`; its square figures (the time, values, date and bottom line) are drawn from measured geometry by `tools/make_square_digits.py`.
- **Crest** (new, not uploaded yet): a big one-line time between the Bluetooth rune and AM/PM, four arc gauges round it (steps, floors, Body Battery, stress), yesterday / today / tomorrow, active calories and notifications under the time, heart rate between the bottom gauges, and the battery as a filled cell with its %.
- **Ridgeline** (fēnix 9 Pro 51mm, fenix 8 Solar 47 / 51mm): a stock-fēnix-style layout where every data slot is picked on the watch. Built in a cloud session and kept self-contained in `ridgeline/` (its own layout, settings menu and always-on view, not the `FaceBase` engine, which its jungle leaves out with `excludeAnnotations = engine`). Its data, icons and colours are the shared `Metric`, `Icons` and `Palette`, with its own icon fonts from `tools/make_icon_font.py --face ridgeline` (see `ridgeline/README.md`).
- **Ride** (Edge 850 data field): full screen it is the whole ride page. In a half-screen slot, with Garmin's own Map field in the other half, it shows clock, battery and riding time, then speed, 3 s power, heart rate and cadence as large as they fit, then distance and climb.

Massif, Meridian and Crest are built as surfaces on the round dial (shapes run edge to edge and end on its curve) and let you choose a colour for every data element.

All faces:

- run on 69 round-screen Garmin watches with Connect IQ 5 or newer, from 218 px to 466 px, AMOLED and memory-in-pixel;
- are configurable in the Garmin Connect app (accent colour, data-colour theme, every data slot, the gauges, clock colour, battery % or days, always-on style);
- open Garmin's own page when you touch and hold a data area;
- use a dim, moving always-on view on AMOLED.

## Layout

| Path | What it is |
|---|---|
| `shared/source/` | Engine: `FaceBase` (layout building blocks, settings, always-on, touch zones), `Metric` (every data field: reading, formatting, icon, Garmin page), `Icons` (every face's icons, drawn from the shared Material Symbols icon fonts), `Palette`, `FaceDelegate` |
| `kit/source/` | `FaceKit`: what Massif, Meridian and Crest add to the engine (shaded panels, edge-to-edge stripes trimmed to the dial, gradient text, per-element colours, icon + value pairs) |
| `shared/resources/` | Settings labels shared by every face |
| `alpine/`, `ridge/`, `summit/`, `massif/`, `meridian/`, `crest/`, `titan/` | Each face: `manifest.xml`, `monkey.jungle`, its layout (`source/*View.mc`), settings, icon and fonts per screen size |
| `ridgeline/` | Ridgeline, a self-contained project: hand-written manifest, its own resource generator in `ridgeline/tools/` |
| `tools/` | Generators and the build script (below) |
| `store/<face>/` | Store listing text, store icon, screenshots |
| `dist/` | Exported store packages (`.iq`) |
| `developer_key.der` | Signing key. **Back it up.** The store only accepts updates signed with the same key. Git ignores it. |

## One-time setup

1. **Java 17** (Homebrew doesn't put it on your PATH; add the export line to `~/.zshrc`):

   ```bash
   brew install openjdk@17
   ```

   ```bash
   export PATH="/opt/homebrew/opt/openjdk@17/bin:$PATH"
   ```

2. **Connect IQ SDK** from Garmin's SDK Manager, plus the devices you want to build for (SDK Manager → Devices).
3. **Pillow**, only needed to regenerate fonts or icons:

   ```bash
   python3 -m pip install --user Pillow
   ```

## Build

```bash
tools/build.sh run alpine fenix847mm
```

```bash
tools/build.sh prg ridge fenix847mm
```

```bash
tools/build.sh export all
```

`run` builds the face and opens it in the simulator. `prg` makes a release `.prg` for sideloading. `export` makes the store packages in `dist/`, and `beta` makes beta packages (separate beta app ids) in `dist/beta/`. Use a face's name (`alpine`, `ridge`, `summit`, `massif`, `meridian`, `crest`) or `all`.

In the simulator, **Settings → Display Mode → Always-On** shows the AMOLED always-on view. **Settings → Set Phone Notifications** and **Settings → Set Weather** fake data. **File → Edit Persistent Storage** edits the face settings.

## Regenerating things

| After changing… | Run |
|---|---|
| Supported devices (downloaded more in SDK Manager) | `python3 tools/make_manifests.py`, then `make_fonts.py` if there's a new screen size (and add it to every `monkey.jungle` file) |
| Font sizes in `tools/make_fonts.py` | `python3 tools/make_fonts.py path/to/barlow-folder` (the static BarlowSemiCondensed-*.ttf files from [Google Fonts](https://fonts.google.com/specimen/Barlow+Semi+Condensed)) |
| Settings (slots, defaults, labels) in `tools/make_settings.py` | `python3 tools/make_settings.py` |
| Icons in `tools/make_icons.py` | `python3 tools/make_icons.py` |
| The icons (every face; built from Google's Material Symbols in `tools/fonts/material/`) in `tools/make_icon_font.py` | `python3 tools/make_fonts.py path/to/barlow-folder` (builds the icon fonts with the text fonts) |

Metric numbers in `shared/source/Metric.mc` and `tools/make_settings.py` are stored in people's settings, so don't renumber them. Add new ones at the end. App ids in `tools/make_manifests.py` are permanent once published.

Fonts must stay 8-bit **grayscale** PNGs. If the shading is only in the alpha channel, Garmin's compiler silently drops it, and the text looks jagged on the watch.

## Sideload onto your own watch

1. Build the release file:

   ```bash
   tools/build.sh prg alpine fenix847mm
   ```

2. Plug in the watch (USB mode MTP) and quit Garmin Express.
3. Copy the `.prg` into `GARMIN/Apps/` with OpenMTP or Android File Transfer, or from the terminal with `libmtp` (`brew install libmtp`).
4. Unplug, hold **UP**, choose **Watch Face**, and pick the face.

## Publish to the Connect IQ Store

1. Export the store packages:

   ```bash
   tools/build.sh export all
   ```

2. Sign in at the Connect IQ developer site and choose **Submit an App**.
3. Upload `dist/Alpine.iq`. Fill in the form from `store/alpine/listing.md`, and add `store/alpine/icon.png` and the screenshots in `store/alpine/screenshots/`.
4. Repeat for each other face.
5. Garmin reviews submissions, usually within 72 hours. You can install your own app from the store while it waits.

For updates, export again with the **same `developer_key.der`** and upload a new version to the same app.

## Credits

Barlow Semi Condensed by Jeremy Tribby, SIL Open Font License 1.1 (`licenses/BarlowSemiCondensed-OFL.txt`).

Icons: Material Symbols by Google, Apache License 2.0 (`licenses/MaterialSymbols-Apache-2.0.txt`).

**Retired:** Strata was removed from the store on 2026-12-09; its source, store assets and last packages are kept in `_old/strata-retired-2026-12-09/`.
