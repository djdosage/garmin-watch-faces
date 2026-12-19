# garmin-watch-faces

Connect IQ watch faces and a bike data field.

Everything is in [FenixFace](FenixFace/), built with `FenixFace/tools/build.sh`
(see [its README](FenixFace/README.md)):

| Folder | Devices | What it is |
|---|---|---|
| `crest/`, `massif/`, `ridge/`, `titan/` | fēnix 9 Pro 51mm | The faces in use, on the shared engine |
| `alpine/`, `summit/`, `meridian/` | fēnix 8 / 9 | Earlier faces on the shared engine, no longer developed |
| [`ridgeline/`](FenixFace/ridgeline/) | fenix 8 Solar 47mm / 51mm | Stock-fenix-style layout; every data slot is picked on the watch. Its own code, not the shared engine |
| `ride/`, `ride2/` | Edge 850 | The Ride bike data field |

<img src="FenixFace/ridgeline/docs/preview.png" width="300" alt="Ridgeline layout mock">

## Building any face

1. Install Java 17 and the Connect IQ SDK, and download the devices in the
   SDK Manager ([FenixFace/README.md](FenixFace/README.md) has the steps).
2. From `FenixFace/`, run `tools/build.sh prg <face> <device>`, for example
   `tools/build.sh prg crest fenix9pro51mm`. `tools/build.sh run ...` opens it
   in the simulator instead.
3. Copy the `.prg` into `GARMIN/Apps` on the watch over MTP
   (`FenixFace/tools/dev/README.md`).

## Signing key

Builds are signed with your `developer_key.der`. It is git-ignored on purpose.
Keep a backup outside this repo: if you publish to the store, every update has
to be signed with the same key.
