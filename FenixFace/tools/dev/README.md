# Dev helpers (used while building the faces)

- `demo_patch.py <copy-root>`: patches a *copy* of shared/ + ridge/ so Metric returns fixed sample values (for store screenshots). Never run on the real tree. The copy also needs kit/ for Massif, Meridian and Crest; fix their clock by replacing `var hour = info.hour;`, `var min = info.min;` and `var sec = System.getClockTime().sec;` in the copy's `*View.mc`.
- `shot_run.sh <face> [Key=Value ...]`: builds the screenshot copy in $SCRATCH/shots with those property overrides and loads it in the simulator (clears the sim's saved settings first). Capture with simulator File > Save Screen Capture.
- `smoke.sh <project-root> [face ...]`: builds each face (all six by default) for one device per screen size and runs it in the simulator, reporting any crash output.
- `sendprg.c`: tiny libmtp helper to copy a .prg into the watch's GARMIN/Apps (folder id 16777229 on the fēnix 8). Build: `clang -I/opt/homebrew/include -L/opt/homebrew/lib -lmtp -o sendprg sendprg.c`.
- Fonts: `../fonts/barlow/` holds the Barlow Semi Condensed TTFs for `tools/make_fonts.py`.

## Copying a face to the watch over USB (macOS)

The fēnix 8 is an MTP device, and libmtp's own `mtp-sendfile` fails on it ("could not get storage id from parent id"). `mtp_send.c` opens the watch uncached and sends files into `GARMIN/Apps` itself:

    cc tools/dev/mtp_send.c -o /tmp/mtp_send -I/opt/homebrew/include -L/opt/homebrew/lib -lmtp
    /tmp/mtp_send                                   # list GARMIN/Apps
    /tmp/mtp_send crest/bin/release/Crest-fenix847mm.prg Crest.prg

The watch must be in USB mode MTP; it shows up in Garmin's sync mode for about 25 seconds after plugging in before it switches. Quit Android File Transfer first (it holds the device).
