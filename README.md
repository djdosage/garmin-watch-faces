# garmin-watch-faces

Connect IQ watch faces and a bike data field.

| Folder | Devices | What it is |
|---|---|---|
| [Ridgeline](ridgeline/) | fenix 8 Solar 47mm / 51mm | Stock-fenix-style layout; every data slot is picked on the watch. A self-contained project |
| [FenixFace](FenixFace/) | fēnix 9 Pro 51mm (also builds for the fēnix 8 AMOLED) | Crest, Massif, Ridge and Titan (in active use) plus Alpine, Summit and Meridian, on a shared engine, and the Ride data field for the Edge 850. Built with `FenixFace/tools/build.sh`; see [its README](FenixFace/README.md) |

<img src="ridgeline/docs/preview.png" width="300" alt="Ridgeline layout mock">

## Building any face

1. Install the Connect IQ SDK and the Monkey C extension for VS Code, and
   download the fenix 8 devices in the SDK Manager.
2. Open the face's folder in VS Code and run **Monkey C: Build for Device**.
3. Copy the `.prg` into `GARMIN/APPS` on the watch. The fenix 8 connects as an
   MTP device: on a Mac use OpenMTP, and quit Garmin Express first.

Each face's README has the details.

## Signing key

Builds are signed with your `developer_key.der`. It is git-ignored on purpose.
Keep a backup outside this repo: if you publish to the store, every update has
to be signed with the same key.
